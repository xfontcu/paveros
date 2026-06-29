/* ============================================================================
   MODULO: commercial  —  archivo canonico (enjambre mitocondrial: 1 .sql por modulo)
   Generado FIELMENTE desde [PaverBD_STAGING] (la BD es la fuente de verdad) via SMO + RLS.
   Idempotente: tablas/vistas/funcs/triggers IF NOT EXISTS; procs CREATE OR ALTER;
   RLS IF NOT EXISTS + EXEC. APLICAR: sqlcmd -S localhost -E -d [PaverBD_STAGING] -I -f 65001 -b -i <archivo>
   Tras re-aplicar: re-baselinear dome_sentry de los procs cambiados.
   Inventario: 25 tablas, 14 vistas, 0 funcs, 4 procs, 24 RLS.
   Dependencias cruzadas (otros modulos) NO se crean aqui. Histórico = migration_history.
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO
-- ##### TABLAS (25) — IF NOT EXISTS + DRI/indices/triggers #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[activity_log]') AND type in (N'U'))
BEGIN
CREATE TABLE [commercial].[activity_log](
	[id] [uniqueidentifier] NOT NULL,
	[entity_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[entity_id] [uniqueidentifier] NOT NULL,
	[activity_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[activity_date] [datetime2](3) NOT NULL,
	[performed_by] [uniqueidentifier] NOT NULL,
	[customer_contact_id] [uniqueidentifier] NULL,
	[next_action] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NULL,
	[next_action_date] [date] NULL,
	[created_at] [datetime2](3) NOT NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_activity_log] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[activity_log]') AND name = N'IX_activity_log_company_id')
CREATE NONCLUSTERED INDEX [IX_activity_log_company_id] ON [commercial].[activity_log]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[activity_log]') AND name = N'IX_activity_log_customer_contact_id')
CREATE NONCLUSTERED INDEX [IX_activity_log_customer_contact_id] ON [commercial].[activity_log]
(
	[customer_contact_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[activity_log]') AND name = N'IX_activity_log_performed_by')
CREATE NONCLUSTERED INDEX [IX_activity_log_performed_by] ON [commercial].[activity_log]
(
	[performed_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[activity_log]') AND name = N'ix_al_date')
CREATE NONCLUSTERED INDEX [ix_al_date] ON [commercial].[activity_log]
(
	[activity_date] DESC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[activity_log]') AND name = N'ix_al_entity')
CREATE NONCLUSTERED INDEX [ix_al_entity] ON [commercial].[activity_log]
(
	[entity_type] ASC,
	[entity_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__activity_log__id__1D3C345A]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[activity_log] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__activity___activ__1E305893]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[activity_log] ADD  DEFAULT (sysdatetime()) FOR [activity_date]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__activity___creat__1F247CCC]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[activity_log] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__activity___is_ac__2018A105]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[activity_log] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__activity___creat__494735CF]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[activity_log] ADD  DEFAULT (suser_sname()) FOR [created_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__activity___modif__1FA6CD15]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[activity_log] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__activity___modif__4B2F7E41]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[activity_log] ADD  DEFAULT (suser_sname()) FOR [modified_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__activity___is_de__03563DD8]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[activity_log] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_al_contact]') AND parent_object_id = OBJECT_ID(N'[commercial].[activity_log]'))
ALTER TABLE [commercial].[activity_log]  WITH CHECK ADD  CONSTRAINT [fk_al_contact] FOREIGN KEY([customer_contact_id])
REFERENCES [commercial].[customer_contacts] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_al_contact]') AND parent_object_id = OBJECT_ID(N'[commercial].[activity_log]'))
ALTER TABLE [commercial].[activity_log] CHECK CONSTRAINT [fk_al_contact]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_al_performed]') AND parent_object_id = OBJECT_ID(N'[commercial].[activity_log]'))
ALTER TABLE [commercial].[activity_log]  WITH CHECK ADD  CONSTRAINT [fk_al_performed] FOREIGN KEY([performed_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_al_performed]') AND parent_object_id = OBJECT_ID(N'[commercial].[activity_log]'))
ALTER TABLE [commercial].[activity_log] CHECK CONSTRAINT [fk_al_performed]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_commercial_activity_log_company]') AND parent_object_id = OBJECT_ID(N'[commercial].[activity_log]'))
ALTER TABLE [commercial].[activity_log]  WITH CHECK ADD  CONSTRAINT [FK_commercial_activity_log_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_commercial_activity_log_company]') AND parent_object_id = OBJECT_ID(N'[commercial].[activity_log]'))
ALTER TABLE [commercial].[activity_log] CHECK CONSTRAINT [FK_commercial_activity_log_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_activity_log_entity_id_uuid_or_null]') AND parent_object_id = OBJECT_ID(N'[commercial].[activity_log]'))
ALTER TABLE [commercial].[activity_log]  WITH CHECK ADD  CONSTRAINT [CK_activity_log_entity_id_uuid_or_null] CHECK  (([entity_id] IS NULL OR [entity_id]<>'00000000-0000-0000-0000-000000000000'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_activity_log_entity_id_uuid_or_null]') AND parent_object_id = OBJECT_ID(N'[commercial].[activity_log]'))
ALTER TABLE [commercial].[activity_log] CHECK CONSTRAINT [CK_activity_log_entity_id_uuid_or_null]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[ck_al_activity]') AND parent_object_id = OBJECT_ID(N'[commercial].[activity_log]'))
ALTER TABLE [commercial].[activity_log]  WITH CHECK ADD  CONSTRAINT [ck_al_activity] CHECK  (([activity_type]='otro' OR [activity_type]='feedback' OR [activity_type]='reclamacion' OR [activity_type]='seguimiento' OR [activity_type]='negociacion' OR [activity_type]='envio_oferta' OR [activity_type]='visita' OR [activity_type]='reunion' OR [activity_type]='email' OR [activity_type]='llamada'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[ck_al_activity]') AND parent_object_id = OBJECT_ID(N'[commercial].[activity_log]'))
ALTER TABLE [commercial].[activity_log] CHECK CONSTRAINT [ck_al_activity]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[ck_al_entity]') AND parent_object_id = OBJECT_ID(N'[commercial].[activity_log]'))
ALTER TABLE [commercial].[activity_log]  WITH CHECK ADD  CONSTRAINT [ck_al_entity] CHECK  (([entity_type]='customer' OR [entity_type]='order' OR [entity_type]='quotation'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[ck_al_entity]') AND parent_object_id = OBJECT_ID(N'[commercial].[activity_log]'))
ALTER TABLE [commercial].[activity_log] CHECK CONSTRAINT [ck_al_entity]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[tr_activity_log_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[tr_activity_log_audit] ON [commercial].[activity_log] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''activity_log'', @op, SYSTEM_USER, ''commercial'';
END' 
GO
ALTER TABLE [commercial].[activity_log] ENABLE TRIGGER [tr_activity_log_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[TR_activity_log_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[TR_activity_log_modified_at] ON [commercial].[activity_log] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [commercial].[activity_log] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [commercial].[activity_log] ENABLE TRIGGER [TR_activity_log_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[trg_audit_commercial_activity_log]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_commercial_activity_log] ON [commercial].[activity_log]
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
                ''commercial.activity_log'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [commercial].[activity_log] ENABLE TRIGGER [trg_audit_commercial_activity_log]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[ai_quote_drafts]') AND type in (N'U'))
BEGIN
CREATE TABLE [commercial].[ai_quote_drafts](
	[id] [uniqueidentifier] NOT NULL,
	[source_drawing_ocr_id] [uniqueidentifier] NULL,
	[customer_request_ref] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[ai_model] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[ai_confidence_pct] [decimal](5, 2) NULL,
	[proposed_quote_json] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[estimated_cost_eur] [decimal](18, 2) NULL,
	[estimated_margin_pct] [decimal](5, 2) NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[status] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[approved_at] [datetime2](7) NULL,
	[approved_by] [uniqueidentifier] NULL,
	[related_quote_id] [uniqueidentifier] NULL,
 CONSTRAINT [PK_ai_quote_drafts] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[ai_quote_drafts]') AND name = N'IX_ai_quote_drafts_approved_by_fk')
CREATE NONCLUSTERED INDEX [IX_ai_quote_drafts_approved_by_fk] ON [commercial].[ai_quote_drafts]
(
	[approved_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[ai_quote_drafts]') AND name = N'IX_ai_quote_drafts_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_ai_quote_drafts_company_id_fk] ON [commercial].[ai_quote_drafts]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[ai_quote_drafts]') AND name = N'IX_ai_quote_drafts_related_quote_id_fk')
CREATE NONCLUSTERED INDEX [IX_ai_quote_drafts_related_quote_id_fk] ON [commercial].[ai_quote_drafts]
(
	[related_quote_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[ai_quote_drafts]') AND name = N'IX_ai_quote_drafts_source_drawing_ocr_id_fk')
CREATE NONCLUSTERED INDEX [IX_ai_quote_drafts_source_drawing_ocr_id_fk] ON [commercial].[ai_quote_drafts]
(
	[source_drawing_ocr_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF_aqd_id]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[ai_quote_drafts] ADD  CONSTRAINT [DF_aqd_id]  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF_aqd_status]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[ai_quote_drafts] ADD  CONSTRAINT [DF_aqd_status]  DEFAULT ('draft') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF_aqd_at]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[ai_quote_drafts] ADD  CONSTRAINT [DF_aqd_at]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_ai_quote_drafts_approved_by]') AND parent_object_id = OBJECT_ID(N'[commercial].[ai_quote_drafts]'))
ALTER TABLE [commercial].[ai_quote_drafts]  WITH CHECK ADD  CONSTRAINT [FK_ai_quote_drafts_approved_by] FOREIGN KEY([approved_by])
REFERENCES [dome_iam].[users] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_ai_quote_drafts_approved_by]') AND parent_object_id = OBJECT_ID(N'[commercial].[ai_quote_drafts]'))
ALTER TABLE [commercial].[ai_quote_drafts] CHECK CONSTRAINT [FK_ai_quote_drafts_approved_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_ai_quote_drafts_related_quote_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[ai_quote_drafts]'))
ALTER TABLE [commercial].[ai_quote_drafts]  WITH CHECK ADD  CONSTRAINT [FK_ai_quote_drafts_related_quote_id] FOREIGN KEY([related_quote_id])
REFERENCES [commercial].[quotations] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_ai_quote_drafts_related_quote_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[ai_quote_drafts]'))
ALTER TABLE [commercial].[ai_quote_drafts] CHECK CONSTRAINT [FK_ai_quote_drafts_related_quote_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_aqd_company]') AND parent_object_id = OBJECT_ID(N'[commercial].[ai_quote_drafts]'))
ALTER TABLE [commercial].[ai_quote_drafts]  WITH CHECK ADD  CONSTRAINT [FK_aqd_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_aqd_company]') AND parent_object_id = OBJECT_ID(N'[commercial].[ai_quote_drafts]'))
ALTER TABLE [commercial].[ai_quote_drafts] CHECK CONSTRAINT [FK_aqd_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_aqd_ocr]') AND parent_object_id = OBJECT_ID(N'[commercial].[ai_quote_drafts]'))
ALTER TABLE [commercial].[ai_quote_drafts]  WITH CHECK ADD  CONSTRAINT [FK_aqd_ocr] FOREIGN KEY([source_drawing_ocr_id])
REFERENCES [engineering].[drawing_ocr_results] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_aqd_ocr]') AND parent_object_id = OBJECT_ID(N'[commercial].[ai_quote_drafts]'))
ALTER TABLE [commercial].[ai_quote_drafts] CHECK CONSTRAINT [FK_aqd_ocr]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_ai_quote_drafts_ai_confidence_pct_pct]') AND parent_object_id = OBJECT_ID(N'[commercial].[ai_quote_drafts]'))
ALTER TABLE [commercial].[ai_quote_drafts]  WITH CHECK ADD  CONSTRAINT [CK_ai_quote_drafts_ai_confidence_pct_pct] CHECK  (([ai_confidence_pct] IS NULL OR [ai_confidence_pct]>=(0) AND [ai_confidence_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_ai_quote_drafts_ai_confidence_pct_pct]') AND parent_object_id = OBJECT_ID(N'[commercial].[ai_quote_drafts]'))
ALTER TABLE [commercial].[ai_quote_drafts] CHECK CONSTRAINT [CK_ai_quote_drafts_ai_confidence_pct_pct]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_ai_quote_drafts_estimated_cost_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[ai_quote_drafts]'))
ALTER TABLE [commercial].[ai_quote_drafts]  WITH CHECK ADD  CONSTRAINT [CK_ai_quote_drafts_estimated_cost_eur_nonneg] CHECK  (([estimated_cost_eur] IS NULL OR [estimated_cost_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_ai_quote_drafts_estimated_cost_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[ai_quote_drafts]'))
ALTER TABLE [commercial].[ai_quote_drafts] CHECK CONSTRAINT [CK_ai_quote_drafts_estimated_cost_eur_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_ai_quote_drafts_estimated_margin_pct_pct]') AND parent_object_id = OBJECT_ID(N'[commercial].[ai_quote_drafts]'))
ALTER TABLE [commercial].[ai_quote_drafts]  WITH CHECK ADD  CONSTRAINT [CK_ai_quote_drafts_estimated_margin_pct_pct] CHECK  (([estimated_margin_pct] IS NULL OR [estimated_margin_pct]>=(0) AND [estimated_margin_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_ai_quote_drafts_estimated_margin_pct_pct]') AND parent_object_id = OBJECT_ID(N'[commercial].[ai_quote_drafts]'))
ALTER TABLE [commercial].[ai_quote_drafts] CHECK CONSTRAINT [CK_ai_quote_drafts_estimated_margin_pct_pct]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_aqd_quote_json]') AND parent_object_id = OBJECT_ID(N'[commercial].[ai_quote_drafts]'))
ALTER TABLE [commercial].[ai_quote_drafts]  WITH CHECK ADD  CONSTRAINT [CK_aqd_quote_json] CHECK  ((isjson([proposed_quote_json])=(1)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_aqd_quote_json]') AND parent_object_id = OBJECT_ID(N'[commercial].[ai_quote_drafts]'))
ALTER TABLE [commercial].[ai_quote_drafts] CHECK CONSTRAINT [CK_aqd_quote_json]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_aqd_status]') AND parent_object_id = OBJECT_ID(N'[commercial].[ai_quote_drafts]'))
ALTER TABLE [commercial].[ai_quote_drafts]  WITH CHECK ADD  CONSTRAINT [CK_aqd_status] CHECK  (([status]='declined' OR [status]='accepted' OR [status]='sent' OR [status]='rejected' OR [status]='approved' OR [status]='reviewed' OR [status]='draft'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_aqd_status]') AND parent_object_id = OBJECT_ID(N'[commercial].[ai_quote_drafts]'))
ALTER TABLE [commercial].[ai_quote_drafts] CHECK CONSTRAINT [CK_aqd_status]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[trg_audit_commercial_ai_quote_drafts]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[trg_audit_commercial_ai_quote_drafts] ON [commercial].[ai_quote_drafts]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''commercial.ai_quote_drafts'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [commercial].[ai_quote_drafts] ENABLE TRIGGER [trg_audit_commercial_ai_quote_drafts]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[client_claims]') AND type in (N'U'))
BEGIN
CREATE TABLE [commercial].[client_claims](
	[id] [uniqueidentifier] NOT NULL,
	[claim_code] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[customer_id] [uniqueidentifier] NOT NULL,
	[order_id] [uniqueidentifier] NULL,
	[delivery_note_id] [uniqueidentifier] NULL,
	[of_id] [uniqueidentifier] NULL,
	[title] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[defect_type] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[severity] [varchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[quantity_affected] [int] NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[nc_id] [uniqueidentifier] NULL,
	[eight_d_id] [uniqueidentifier] NULL,
	[response_text] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[response_date] [datetime2](7) NULL,
	[response_by] [uniqueidentifier] NULL,
	[cost_credit_eur] [decimal](12, 2) NULL,
	[cost_sorting_eur] [decimal](12, 2) NULL,
	[cost_total_eur]  AS (isnull([cost_credit_eur],(0))+isnull([cost_sorting_eur],(0))),
	[root_cause] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[corrective_action] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
	[defect_type_id] [uniqueidentifier] NULL,
 CONSTRAINT [PK_client_claims] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[client_claims]') AND name = N'idx_FK_client_claims_delivery')
CREATE NONCLUSTERED INDEX [idx_FK_client_claims_delivery] ON [commercial].[client_claims]
(
	[delivery_note_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[client_claims]') AND name = N'idx_FK_client_claims_of')
CREATE NONCLUSTERED INDEX [idx_FK_client_claims_of] ON [commercial].[client_claims]
(
	[of_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[client_claims]') AND name = N'idx_FK_client_claims_response_by')
CREATE NONCLUSTERED INDEX [idx_FK_client_claims_response_by] ON [commercial].[client_claims]
(
	[response_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[client_claims]') AND name = N'idx_FK_commercial_client_claims_company')
CREATE NONCLUSTERED INDEX [idx_FK_commercial_client_claims_company] ON [commercial].[client_claims]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[client_claims]') AND name = N'IX_client_claims_customer')
CREATE NONCLUSTERED INDEX [IX_client_claims_customer] ON [commercial].[client_claims]
(
	[customer_id] ASC,
	[status] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[client_claims]') AND name = N'IX_client_claims_eight_d_id_fk')
CREATE NONCLUSTERED INDEX [IX_client_claims_eight_d_id_fk] ON [commercial].[client_claims]
(
	[eight_d_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[client_claims]') AND name = N'IX_client_claims_nc_id_fk')
CREATE NONCLUSTERED INDEX [IX_client_claims_nc_id_fk] ON [commercial].[client_claims]
(
	[nc_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[client_claims]') AND name = N'IX_client_claims_order')
CREATE NONCLUSTERED INDEX [IX_client_claims_order] ON [commercial].[client_claims]
(
	[order_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[client_claims]') AND name = N'UX_client_claims_code')
CREATE UNIQUE NONCLUSTERED INDEX [UX_client_claims_code] ON [commercial].[client_claims]
(
	[claim_code] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__client_claim__id__42E385AC]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[client_claims] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__client_cl__claim__44CBCE1E]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[client_claims] ADD  DEFAULT ('REC-'+right('000000'+CONVERT([varchar],NEXT VALUE FOR [commercial].[seq_claim_code]),(6))) FOR [claim_code]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__client_cl__sever__45BFF257]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[client_claims] ADD  DEFAULT ('menor') FOR [severity]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__client_cl__statu__47A83AC9]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[client_claims] ADD  DEFAULT ('recibida') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__client_cl__cost___4990833B]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[client_claims] ADD  DEFAULT ((0)) FOR [cost_credit_eur]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__client_cl__cost___4A84A774]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[client_claims] ADD  DEFAULT ((0)) FOR [cost_sorting_eur]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__client_cl__creat__4B78CBAD]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[client_claims] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__client_cl__is_ac__4C6CEFE6]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[client_claims] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__client_cl__modif__2712E4B3]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[client_claims] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__client_cl__is_de__044A6211]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[client_claims] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_client_claims_customer]') AND parent_object_id = OBJECT_ID(N'[commercial].[client_claims]'))
ALTER TABLE [commercial].[client_claims]  WITH CHECK ADD  CONSTRAINT [FK_client_claims_customer] FOREIGN KEY([customer_id])
REFERENCES [engineering].[customers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_client_claims_customer]') AND parent_object_id = OBJECT_ID(N'[commercial].[client_claims]'))
ALTER TABLE [commercial].[client_claims] CHECK CONSTRAINT [FK_client_claims_customer]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_client_claims_delivery]') AND parent_object_id = OBJECT_ID(N'[commercial].[client_claims]'))
ALTER TABLE [commercial].[client_claims]  WITH CHECK ADD  CONSTRAINT [FK_client_claims_delivery] FOREIGN KEY([delivery_note_id])
REFERENCES [commercial].[delivery_notes] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_client_claims_delivery]') AND parent_object_id = OBJECT_ID(N'[commercial].[client_claims]'))
ALTER TABLE [commercial].[client_claims] CHECK CONSTRAINT [FK_client_claims_delivery]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_client_claims_eight_d_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[client_claims]'))
ALTER TABLE [commercial].[client_claims]  WITH CHECK ADD  CONSTRAINT [FK_client_claims_eight_d_id] FOREIGN KEY([eight_d_id])
REFERENCES [quality].[eight_d_workflow] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_client_claims_eight_d_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[client_claims]'))
ALTER TABLE [commercial].[client_claims] CHECK CONSTRAINT [FK_client_claims_eight_d_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_client_claims_nc_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[client_claims]'))
ALTER TABLE [commercial].[client_claims]  WITH CHECK ADD  CONSTRAINT [FK_client_claims_nc_id] FOREIGN KEY([nc_id])
REFERENCES [quality].[non_conformances] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_client_claims_nc_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[client_claims]'))
ALTER TABLE [commercial].[client_claims] CHECK CONSTRAINT [FK_client_claims_nc_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_client_claims_of]') AND parent_object_id = OBJECT_ID(N'[commercial].[client_claims]'))
ALTER TABLE [commercial].[client_claims]  WITH CHECK ADD  CONSTRAINT [FK_client_claims_of] FOREIGN KEY([of_id])
REFERENCES [maintenance].[manufacturing_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_client_claims_of]') AND parent_object_id = OBJECT_ID(N'[commercial].[client_claims]'))
ALTER TABLE [commercial].[client_claims] CHECK CONSTRAINT [FK_client_claims_of]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_client_claims_order]') AND parent_object_id = OBJECT_ID(N'[commercial].[client_claims]'))
ALTER TABLE [commercial].[client_claims]  WITH CHECK ADD  CONSTRAINT [FK_client_claims_order] FOREIGN KEY([order_id])
REFERENCES [commercial].[client_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_client_claims_order]') AND parent_object_id = OBJECT_ID(N'[commercial].[client_claims]'))
ALTER TABLE [commercial].[client_claims] CHECK CONSTRAINT [FK_client_claims_order]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_client_claims_response_by]') AND parent_object_id = OBJECT_ID(N'[commercial].[client_claims]'))
ALTER TABLE [commercial].[client_claims]  WITH CHECK ADD  CONSTRAINT [FK_client_claims_response_by] FOREIGN KEY([response_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_client_claims_response_by]') AND parent_object_id = OBJECT_ID(N'[commercial].[client_claims]'))
ALTER TABLE [commercial].[client_claims] CHECK CONSTRAINT [FK_client_claims_response_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_commercial_client_claims_company]') AND parent_object_id = OBJECT_ID(N'[commercial].[client_claims]'))
ALTER TABLE [commercial].[client_claims]  WITH CHECK ADD  CONSTRAINT [FK_commercial_client_claims_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_commercial_client_claims_company]') AND parent_object_id = OBJECT_ID(N'[commercial].[client_claims]'))
ALTER TABLE [commercial].[client_claims] CHECK CONSTRAINT [FK_commercial_client_claims_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_client_claims_cost_credit_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[client_claims]'))
ALTER TABLE [commercial].[client_claims]  WITH CHECK ADD  CONSTRAINT [CHK_commercial_client_claims_cost_credit_eur_nn] CHECK  (([cost_credit_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_client_claims_cost_credit_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[client_claims]'))
ALTER TABLE [commercial].[client_claims] CHECK CONSTRAINT [CHK_commercial_client_claims_cost_credit_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_client_claims_cost_sorting_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[client_claims]'))
ALTER TABLE [commercial].[client_claims]  WITH CHECK ADD  CONSTRAINT [CHK_commercial_client_claims_cost_sorting_eur_nn] CHECK  (([cost_sorting_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_client_claims_cost_sorting_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[client_claims]'))
ALTER TABLE [commercial].[client_claims] CHECK CONSTRAINT [CHK_commercial_client_claims_cost_sorting_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_client_claims_quantity_affected_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[client_claims]'))
ALTER TABLE [commercial].[client_claims]  WITH CHECK ADD  CONSTRAINT [CHK_commercial_client_claims_quantity_affected_nn] CHECK  (([quantity_affected]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_client_claims_quantity_affected_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[client_claims]'))
ALTER TABLE [commercial].[client_claims] CHECK CONSTRAINT [CHK_commercial_client_claims_quantity_affected_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK__client_cl__sever__46B41690]') AND parent_object_id = OBJECT_ID(N'[commercial].[client_claims]'))
ALTER TABLE [commercial].[client_claims]  WITH CHECK ADD CHECK  (([severity]='critica' OR [severity]='mayor' OR [severity]='menor'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK__client_cl__statu__489C5F02]') AND parent_object_id = OBJECT_ID(N'[commercial].[client_claims]'))
ALTER TABLE [commercial].[client_claims]  WITH CHECK ADD CHECK  (([status]='cerrada' OR [status]='respuesta' OR [status]='investigacion' OR [status]='recibida'))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[tr_client_claims_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[tr_client_claims_audit] ON [commercial].[client_claims] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''client_claims'', @op, SYSTEM_USER, ''commercial'';
END' 
GO
ALTER TABLE [commercial].[client_claims] ENABLE TRIGGER [tr_client_claims_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[TR_client_claims_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[TR_client_claims_modified_at] ON [commercial].[client_claims] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [commercial].[client_claims] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [commercial].[client_claims] ENABLE TRIGGER [TR_client_claims_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[trg_audit_commercial_client_claims]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_commercial_client_claims] ON [commercial].[client_claims]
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
                ''commercial.client_claims'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [commercial].[client_claims] ENABLE TRIGGER [trg_audit_commercial_client_claims]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[client_orders]') AND type in (N'U'))
BEGIN
CREATE TABLE [commercial].[client_orders](
	[id] [uniqueidentifier] NOT NULL,
	[order_code] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[quotation_id] [uniqueidentifier] NULL,
	[customer_id] [uniqueidentifier] NOT NULL,
	[product_id] [uniqueidentifier] NULL,
	[die_id] [uniqueidentifier] NULL,
	[quantity] [int] NOT NULL,
	[unit_price_eur] [decimal](10, 4) NOT NULL,
	[total_eur]  AS (CONVERT([decimal](12,2),[quantity])*[unit_price_eur]) PERSISTED,
	[delivery_date] [datetime2](7) NULL,
	[payment_terms] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[of_id] [uniqueidentifier] NULL,
	[customer_po_number] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[notes] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [PK_client_orders] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[client_orders]') AND name = N'idx_FK_client_orders_of')
CREATE NONCLUSTERED INDEX [idx_FK_client_orders_of] ON [commercial].[client_orders]
(
	[of_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[client_orders]') AND name = N'idx_FK_client_orders_product')
CREATE NONCLUSTERED INDEX [idx_FK_client_orders_product] ON [commercial].[client_orders]
(
	[product_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[client_orders]') AND name = N'IX_client_orders_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_client_orders_company_id_fk] ON [commercial].[client_orders]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[client_orders]') AND name = N'IX_client_orders_customer')
CREATE NONCLUSTERED INDEX [IX_client_orders_customer] ON [commercial].[client_orders]
(
	[customer_id] ASC,
	[status] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[client_orders]') AND name = N'IX_client_orders_die_id_fk')
CREATE NONCLUSTERED INDEX [IX_client_orders_die_id_fk] ON [commercial].[client_orders]
(
	[die_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[client_orders]') AND name = N'IX_client_orders_status')
CREATE NONCLUSTERED INDEX [IX_client_orders_status] ON [commercial].[client_orders]
(
	[status] ASC,
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[client_orders]') AND name = N'UX_client_orders_code')
CREATE UNIQUE NONCLUSTERED INDEX [UX_client_orders_code] ON [commercial].[client_orders]
(
	[order_code] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__client_order__id__18ED4BE0]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[client_orders] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__client_or__order__1AD59452]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[client_orders] ADD  DEFAULT ('CLO-'+right('000000'+CONVERT([varchar],NEXT VALUE FOR [commercial].[seq_client_order_code]),(6))) FOR [order_code]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__client_or__statu__1CBDDCC4]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[client_orders] ADD  DEFAULT ('confirmado') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__client_or__creat__1EA62536]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[client_orders] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__client_or__modif__1F9A496F]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[client_orders] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__client_or__is_ac__208E6DA8]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[client_orders] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__client_or__creat__4576A4EB]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[client_orders] ADD  DEFAULT (suser_sname()) FOR [created_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__client_or__modif__466AC924]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[client_orders] ADD  DEFAULT (suser_sname()) FOR [modified_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__client_or__is_de__053E864A]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[client_orders] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_client_orders_customer]') AND parent_object_id = OBJECT_ID(N'[commercial].[client_orders]'))
ALTER TABLE [commercial].[client_orders]  WITH CHECK ADD  CONSTRAINT [FK_client_orders_customer] FOREIGN KEY([customer_id])
REFERENCES [engineering].[customers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_client_orders_customer]') AND parent_object_id = OBJECT_ID(N'[commercial].[client_orders]'))
ALTER TABLE [commercial].[client_orders] CHECK CONSTRAINT [FK_client_orders_customer]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_client_orders_die_id_to_dies]') AND parent_object_id = OBJECT_ID(N'[commercial].[client_orders]'))
ALTER TABLE [commercial].[client_orders]  WITH CHECK ADD  CONSTRAINT [FK_client_orders_die_id_to_dies] FOREIGN KEY([die_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_client_orders_die_id_to_dies]') AND parent_object_id = OBJECT_ID(N'[commercial].[client_orders]'))
ALTER TABLE [commercial].[client_orders] CHECK CONSTRAINT [FK_client_orders_die_id_to_dies]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_client_orders_of]') AND parent_object_id = OBJECT_ID(N'[commercial].[client_orders]'))
ALTER TABLE [commercial].[client_orders]  WITH CHECK ADD  CONSTRAINT [FK_client_orders_of] FOREIGN KEY([of_id])
REFERENCES [maintenance].[manufacturing_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_client_orders_of]') AND parent_object_id = OBJECT_ID(N'[commercial].[client_orders]'))
ALTER TABLE [commercial].[client_orders] CHECK CONSTRAINT [FK_client_orders_of]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_client_orders_product]') AND parent_object_id = OBJECT_ID(N'[commercial].[client_orders]'))
ALTER TABLE [commercial].[client_orders]  WITH CHECK ADD  CONSTRAINT [FK_client_orders_product] FOREIGN KEY([product_id])
REFERENCES [engineering].[products] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_client_orders_product]') AND parent_object_id = OBJECT_ID(N'[commercial].[client_orders]'))
ALTER TABLE [commercial].[client_orders] CHECK CONSTRAINT [FK_client_orders_product]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_commercial_client_orders_company]') AND parent_object_id = OBJECT_ID(N'[commercial].[client_orders]'))
ALTER TABLE [commercial].[client_orders]  WITH CHECK ADD  CONSTRAINT [FK_commercial_client_orders_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_commercial_client_orders_company]') AND parent_object_id = OBJECT_ID(N'[commercial].[client_orders]'))
ALTER TABLE [commercial].[client_orders] CHECK CONSTRAINT [FK_commercial_client_orders_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_client_orders_total_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[client_orders]'))
ALTER TABLE [commercial].[client_orders]  WITH CHECK ADD  CONSTRAINT [CHK_commercial_client_orders_total_eur_nn] CHECK  (([total_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_client_orders_total_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[client_orders]'))
ALTER TABLE [commercial].[client_orders] CHECK CONSTRAINT [CHK_commercial_client_orders_total_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK__client_or__quant__1BC9B88B]') AND parent_object_id = OBJECT_ID(N'[commercial].[client_orders]'))
ALTER TABLE [commercial].[client_orders]  WITH CHECK ADD CHECK  (([quantity]>(0)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK__client_or__statu__1DB200FD]') AND parent_object_id = OBJECT_ID(N'[commercial].[client_orders]'))
ALTER TABLE [commercial].[client_orders]  WITH CHECK ADD CHECK  (([status]='cancelado' OR [status]='facturado' OR [status]='entregado' OR [status]='parcial' OR [status]='en_produccion' OR [status]='confirmado'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_client_orders_quantity_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[client_orders]'))
ALTER TABLE [commercial].[client_orders]  WITH CHECK ADD  CONSTRAINT [CK_client_orders_quantity_nonneg] CHECK  (([quantity] IS NULL OR [quantity]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_client_orders_quantity_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[client_orders]'))
ALTER TABLE [commercial].[client_orders] CHECK CONSTRAINT [CK_client_orders_quantity_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_client_orders_unit_price]') AND parent_object_id = OBJECT_ID(N'[commercial].[client_orders]'))
ALTER TABLE [commercial].[client_orders]  WITH CHECK ADD  CONSTRAINT [CK_client_orders_unit_price] CHECK  (([unit_price_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_client_orders_unit_price]') AND parent_object_id = OBJECT_ID(N'[commercial].[client_orders]'))
ALTER TABLE [commercial].[client_orders] CHECK CONSTRAINT [CK_client_orders_unit_price]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[tr_client_orders_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[tr_client_orders_audit] ON [commercial].[client_orders] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''client_orders'', @op, SYSTEM_USER, ''commercial'';
END' 
GO
ALTER TABLE [commercial].[client_orders] ENABLE TRIGGER [tr_client_orders_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[TR_client_orders_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[TR_client_orders_modified_at] ON [commercial].[client_orders] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [commercial].[client_orders] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [commercial].[client_orders] ENABLE TRIGGER [TR_client_orders_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[trg_audit_commercial_client_orders]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_commercial_client_orders] ON [commercial].[client_orders]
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
                ''commercial.client_orders'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [commercial].[client_orders] ENABLE TRIGGER [trg_audit_commercial_client_orders]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[contact_roles]') AND type in (N'U'))
BEGIN
CREATE TABLE [commercial].[contact_roles](
	[id] [int] IDENTITY(1,1) NOT NULL,
	[contact_id] [uniqueidentifier] NOT NULL,
	[role_code] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_primary] [bit] NOT NULL,
	[assigned_at] [datetime2](7) NOT NULL,
	[assigned_by] [uniqueidentifier] NULL,
	[notes] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NULL,
 CONSTRAINT [PK_contact_roles] PRIMARY KEY CLUSTERED 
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
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[contact_roles]') AND name = N'IX_contact_roles_code')
CREATE NONCLUSTERED INDEX [IX_contact_roles_code] ON [commercial].[contact_roles]
(
	[role_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[contact_roles]') AND name = N'IX_contact_roles_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_contact_roles_company_id_fk] ON [commercial].[contact_roles]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[contact_roles]') AND name = N'IX_contact_roles_contact')
CREATE NONCLUSTERED INDEX [IX_contact_roles_contact] ON [commercial].[contact_roles]
(
	[contact_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__contact_r__is_pr__475E2206]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[contact_roles] ADD  DEFAULT ((0)) FOR [is_primary]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__contact_r__assig__4852463F]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[contact_roles] ADD  DEFAULT (sysutcdatetime()) FOR [assigned_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__contact_r__is_ac__49466A78]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[contact_roles] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__contact_r__creat__6EECF073]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[contact_roles] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__contact_r__modif__346CDFD1]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[contact_roles] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_contact_roles_company_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[contact_roles]'))
ALTER TABLE [commercial].[contact_roles]  WITH CHECK ADD  CONSTRAINT [FK_contact_roles_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_contact_roles_company_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[contact_roles]'))
ALTER TABLE [commercial].[contact_roles] CHECK CONSTRAINT [FK_contact_roles_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK__contact_r__role___4669FDCD]') AND parent_object_id = OBJECT_ID(N'[commercial].[contact_roles]'))
ALTER TABLE [commercial].[contact_roles]  WITH CHECK ADD CHECK  (([role_code]='SAFETY' OR [role_code]='PRODUCTION' OR [role_code]='TECHNICAL' OR [role_code]='MANAGEMENT' OR [role_code]='COMMERCIAL' OR [role_code]='FINANCE' OR [role_code]='LOGISTICS' OR [role_code]='PURCHASING' OR [role_code]='QUALITY_REP' OR [role_code]='ENGINEERING_LEAD'))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[tr_contact_roles_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[tr_contact_roles_audit] ON [commercial].[contact_roles]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = (SELECT TOP 1 id FROM inserted UNION ALL SELECT TOP 1 id FROM deleted)
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''contact_roles'', ISNULL(@id, 0), @op, SYSTEM_USER, N''commercial'')
        END' 
GO
ALTER TABLE [commercial].[contact_roles] ENABLE TRIGGER [tr_contact_roles_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[TR_contact_roles_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[TR_contact_roles_modified_at] ON [commercial].[contact_roles] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [commercial].[contact_roles] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [commercial].[contact_roles] ENABLE TRIGGER [TR_contact_roles_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[trg_audit_commercial_contact_roles]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_commercial_contact_roles] ON [commercial].[contact_roles]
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
                ''commercial.contact_roles'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [commercial].[contact_roles] ENABLE TRIGGER [trg_audit_commercial_contact_roles]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[cost_estimates]') AND type in (N'U'))
BEGIN
CREATE TABLE [commercial].[cost_estimates](
	[id] [uniqueidentifier] NOT NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[manufacturing_order_id] [uniqueidentifier] NULL,
	[die_id] [uniqueidentifier] NULL,
	[material_cost_eur] [decimal](18, 4) NULL,
	[labor_cost_eur] [decimal](18, 4) NULL,
	[machining_cost_eur] [decimal](18, 4) NULL,
	[subcontract_cost_eur] [decimal](18, 4) NULL,
	[overhead_pct] [decimal](8, 4) NULL,
	[margin_pct] [decimal](8, 4) NULL,
	[total_estimated_eur] [decimal](18, 4) NULL,
	[total_real_eur] [decimal](18, 4) NULL,
	[variance_pct] [decimal](8, 4) NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[approved_at] [datetime2](7) NULL,
	[approved_by] [uniqueidentifier] NULL,
	[closed_at] [datetime2](7) NULL,
	[closed_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[modified_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[row_version] [timestamp] NOT NULL,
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
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[cost_estimates]') AND name = N'IX_cost_estimates_created_at')
CREATE NONCLUSTERED INDEX [IX_cost_estimates_created_at] ON [commercial].[cost_estimates]
(
	[created_at] DESC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[cost_estimates]') AND name = N'IX_cost_estimates_die')
CREATE NONCLUSTERED INDEX [IX_cost_estimates_die] ON [commercial].[cost_estimates]
(
	[die_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[cost_estimates]') AND name = N'IX_cost_estimates_mfg_order')
CREATE NONCLUSTERED INDEX [IX_cost_estimates_mfg_order] ON [commercial].[cost_estimates]
(
	[manufacturing_order_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[cost_estimates]') AND name = N'IX_cost_estimates_status')
CREATE NONCLUSTERED INDEX [IX_cost_estimates_status] ON [commercial].[cost_estimates]
(
	[status] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__cost_estimat__id__161EF989]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[cost_estimates] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__cost_esti__statu__17131DC2]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[cost_estimates] ADD  DEFAULT ('draft') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__cost_esti__creat__180741FB]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[cost_estimates] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__cost_esti__modif__18FB6634]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[cost_estimates] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__cost_esti__is_ac__19EF8A6D]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[cost_estimates] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF_costestimates_is_demo]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[cost_estimates] ADD  CONSTRAINT [DF_costestimates_is_demo]  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_cost_estimates_labor_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[cost_estimates]'))
ALTER TABLE [commercial].[cost_estimates]  WITH CHECK ADD  CONSTRAINT [CK_cost_estimates_labor_nonneg] CHECK  (([labor_cost_eur] IS NULL OR [labor_cost_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_cost_estimates_labor_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[cost_estimates]'))
ALTER TABLE [commercial].[cost_estimates] CHECK CONSTRAINT [CK_cost_estimates_labor_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_cost_estimates_machining_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[cost_estimates]'))
ALTER TABLE [commercial].[cost_estimates]  WITH CHECK ADD  CONSTRAINT [CK_cost_estimates_machining_nonneg] CHECK  (([machining_cost_eur] IS NULL OR [machining_cost_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_cost_estimates_machining_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[cost_estimates]'))
ALTER TABLE [commercial].[cost_estimates] CHECK CONSTRAINT [CK_cost_estimates_machining_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_cost_estimates_margin_pct]') AND parent_object_id = OBJECT_ID(N'[commercial].[cost_estimates]'))
ALTER TABLE [commercial].[cost_estimates]  WITH CHECK ADD  CONSTRAINT [CK_cost_estimates_margin_pct] CHECK  (([margin_pct] IS NULL OR [margin_pct]>=(-100) AND [margin_pct]<=(1000)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_cost_estimates_margin_pct]') AND parent_object_id = OBJECT_ID(N'[commercial].[cost_estimates]'))
ALTER TABLE [commercial].[cost_estimates] CHECK CONSTRAINT [CK_cost_estimates_margin_pct]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_cost_estimates_material_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[cost_estimates]'))
ALTER TABLE [commercial].[cost_estimates]  WITH CHECK ADD  CONSTRAINT [CK_cost_estimates_material_nonneg] CHECK  (([material_cost_eur] IS NULL OR [material_cost_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_cost_estimates_material_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[cost_estimates]'))
ALTER TABLE [commercial].[cost_estimates] CHECK CONSTRAINT [CK_cost_estimates_material_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_cost_estimates_overhead_pct]') AND parent_object_id = OBJECT_ID(N'[commercial].[cost_estimates]'))
ALTER TABLE [commercial].[cost_estimates]  WITH CHECK ADD  CONSTRAINT [CK_cost_estimates_overhead_pct] CHECK  (([overhead_pct] IS NULL OR [overhead_pct]>=(0) AND [overhead_pct]<=(1000)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_cost_estimates_overhead_pct]') AND parent_object_id = OBJECT_ID(N'[commercial].[cost_estimates]'))
ALTER TABLE [commercial].[cost_estimates] CHECK CONSTRAINT [CK_cost_estimates_overhead_pct]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_cost_estimates_status]') AND parent_object_id = OBJECT_ID(N'[commercial].[cost_estimates]'))
ALTER TABLE [commercial].[cost_estimates]  WITH CHECK ADD  CONSTRAINT [CK_cost_estimates_status] CHECK  (([status]='rejected' OR [status]='cancelled' OR [status]='closed' OR [status]='approved' OR [status]='draft'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_cost_estimates_status]') AND parent_object_id = OBJECT_ID(N'[commercial].[cost_estimates]'))
ALTER TABLE [commercial].[cost_estimates] CHECK CONSTRAINT [CK_cost_estimates_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_cost_estimates_subcontract_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[cost_estimates]'))
ALTER TABLE [commercial].[cost_estimates]  WITH CHECK ADD  CONSTRAINT [CK_cost_estimates_subcontract_nonneg] CHECK  (([subcontract_cost_eur] IS NULL OR [subcontract_cost_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_cost_estimates_subcontract_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[cost_estimates]'))
ALTER TABLE [commercial].[cost_estimates] CHECK CONSTRAINT [CK_cost_estimates_subcontract_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[trg_audit_commercial_cost_estimates]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[trg_audit_commercial_cost_estimates] ON [commercial].[cost_estimates]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''commercial.cost_estimates'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [commercial].[cost_estimates] ENABLE TRIGGER [trg_audit_commercial_cost_estimates]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[customer_contacts]') AND type in (N'U'))
BEGIN
CREATE TABLE [commercial].[customer_contacts](
	[id] [uniqueidentifier] NOT NULL,
	[customer_id] [uniqueidentifier] NOT NULL,
	[first_name] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[last_name] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[position] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[department] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[email] [nvarchar](200) COLLATE Modern_Spanish_CI_AS MASKED WITH (FUNCTION = 'email()') NULL,
	[phone] [varchar](30) COLLATE Modern_Spanish_CI_AS MASKED WITH (FUNCTION = 'partial(3, "XXX-XX-", 2)') NULL,
	[mobile] [varchar](30) COLLATE Modern_Spanish_CI_AS MASKED WITH (FUNCTION = 'partial(2, "****", 2)') NULL,
	[contact_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_primary] [bit] NOT NULL,
	[is_emergency] [bit] NOT NULL,
	[preferred_language] [char](2) COLLATE Modern_Spanish_CI_AS NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_customer_contacts] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[customer_contacts]') AND name = N'ix_cc_customer')
CREATE NONCLUSTERED INDEX [ix_cc_customer] ON [commercial].[customer_contacts]
(
	[customer_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[customer_contacts]') AND name = N'IX_customer_contacts_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_customer_contacts_company_id_fk] ON [commercial].[customer_contacts]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[customer_contacts]') AND name = N'IX_customer_contacts_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_customer_contacts_created_by_fk] ON [commercial].[customer_contacts]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__customer_con__id__12BEA5E7]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[customer_contacts] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__customer___conta__13B2CA20]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[customer_contacts] ADD  DEFAULT ('general') FOR [contact_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__customer___is_pr__14A6EE59]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[customer_contacts] ADD  DEFAULT ((0)) FOR [is_primary]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__customer___is_em__159B1292]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[customer_contacts] ADD  DEFAULT ((0)) FOR [is_emergency]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__customer___prefe__168F36CB]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[customer_contacts] ADD  DEFAULT ('es') FOR [preferred_language]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__customer___creat__17835B04]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[customer_contacts] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__customer___is_ac__18777F3D]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[customer_contacts] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__customer___modif__74BC6F10]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[customer_contacts] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__customer___modif__3AF91678]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[customer_contacts] ADD  DEFAULT (suser_sname()) FOR [modified_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__customer___is_de__0632AA83]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[customer_contacts] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_cc_customer]') AND parent_object_id = OBJECT_ID(N'[commercial].[customer_contacts]'))
ALTER TABLE [commercial].[customer_contacts]  WITH CHECK ADD  CONSTRAINT [fk_cc_customer] FOREIGN KEY([customer_id])
REFERENCES [engineering].[customers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_cc_customer]') AND parent_object_id = OBJECT_ID(N'[commercial].[customer_contacts]'))
ALTER TABLE [commercial].[customer_contacts] CHECK CONSTRAINT [fk_cc_customer]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_customer_contacts_company_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[customer_contacts]'))
ALTER TABLE [commercial].[customer_contacts]  WITH CHECK ADD  CONSTRAINT [FK_customer_contacts_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_customer_contacts_company_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[customer_contacts]'))
ALTER TABLE [commercial].[customer_contacts] CHECK CONSTRAINT [FK_customer_contacts_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_customer_contacts_created_by]') AND parent_object_id = OBJECT_ID(N'[commercial].[customer_contacts]'))
ALTER TABLE [commercial].[customer_contacts]  WITH CHECK ADD  CONSTRAINT [FK_customer_contacts_created_by] FOREIGN KEY([created_by])
REFERENCES [dome_iam].[users] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_customer_contacts_created_by]') AND parent_object_id = OBJECT_ID(N'[commercial].[customer_contacts]'))
ALTER TABLE [commercial].[customer_contacts] CHECK CONSTRAINT [FK_customer_contacts_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[ck_cc_type]') AND parent_object_id = OBJECT_ID(N'[commercial].[customer_contacts]'))
ALTER TABLE [commercial].[customer_contacts]  WITH CHECK ADD  CONSTRAINT [ck_cc_type] CHECK  (([contact_type]='emergencia' OR [contact_type]='facturacion' OR [contact_type]='logistica' OR [contact_type]='calidad' OR [contact_type]='tecnico' OR [contact_type]='comercial' OR [contact_type]='general'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[ck_cc_type]') AND parent_object_id = OBJECT_ID(N'[commercial].[customer_contacts]'))
ALTER TABLE [commercial].[customer_contacts] CHECK CONSTRAINT [ck_cc_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[tr_customer_contacts_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[tr_customer_contacts_audit] ON [commercial].[customer_contacts] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''customer_contacts'', @op, SYSTEM_USER, ''commercial'';
END' 
GO
ALTER TABLE [commercial].[customer_contacts] ENABLE TRIGGER [tr_customer_contacts_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[TR_customer_contacts_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[TR_customer_contacts_modified_at] ON [commercial].[customer_contacts] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [commercial].[customer_contacts] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [commercial].[customer_contacts] ENABLE TRIGGER [TR_customer_contacts_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[trg_audit_commercial_customer_contacts]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_commercial_customer_contacts] ON [commercial].[customer_contacts]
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
                ''commercial.customer_contacts'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [commercial].[customer_contacts] ENABLE TRIGGER [trg_audit_commercial_customer_contacts]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[delivery_notes]') AND type in (N'U'))
BEGIN
CREATE TABLE [commercial].[delivery_notes](
	[id] [uniqueidentifier] NOT NULL,
	[delivery_code] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[order_id] [uniqueidentifier] NOT NULL,
	[customer_id] [uniqueidentifier] NOT NULL,
	[of_id] [uniqueidentifier] NULL,
	[lot_code] [varchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[quantity_delivered] [int] NOT NULL,
	[total_boxes] [int] NULL,
	[total_weight_kg] [decimal](10, 2) NULL,
	[packaging_spec] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[quality_certificate_id] [uniqueidentifier] NULL,
	[material_certificate_id] [uniqueidentifier] NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[shipped_at] [datetime2](7) NULL,
	[delivered_at] [datetime2](7) NULL,
	[signed_by] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
	[is_active] [bit] NOT NULL,
	[delivery_note_number] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[shipment_id] [uniqueidentifier] NULL,
	[delivery_date] [date] NULL,
	[received_by] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[signed] [bit] NULL,
	[document_file_path] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[notes] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [uniqueidentifier] NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [PK_delivery_notes] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[delivery_notes]') AND name = N'idx_FK_commercial_delivery_notes_company')
CREATE NONCLUSTERED INDEX [idx_FK_commercial_delivery_notes_company] ON [commercial].[delivery_notes]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[delivery_notes]') AND name = N'idx_FK_delivery_notes_customer')
CREATE NONCLUSTERED INDEX [idx_FK_delivery_notes_customer] ON [commercial].[delivery_notes]
(
	[customer_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[delivery_notes]') AND name = N'idx_FK_delivery_notes_of')
CREATE NONCLUSTERED INDEX [idx_FK_delivery_notes_of] ON [commercial].[delivery_notes]
(
	[of_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[delivery_notes]') AND name = N'IX_delivery_notes_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_delivery_notes_created_by_fk] ON [commercial].[delivery_notes]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[delivery_notes]') AND name = N'IX_delivery_notes_order')
CREATE NONCLUSTERED INDEX [IX_delivery_notes_order] ON [commercial].[delivery_notes]
(
	[order_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[delivery_notes]') AND name = N'IX_delivery_notes_quality_certificate_id_fk')
CREATE NONCLUSTERED INDEX [IX_delivery_notes_quality_certificate_id_fk] ON [commercial].[delivery_notes]
(
	[quality_certificate_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[delivery_notes]') AND name = N'IX_delivery_notes_shipment_id_fk')
CREATE NONCLUSTERED INDEX [IX_delivery_notes_shipment_id_fk] ON [commercial].[delivery_notes]
(
	[shipment_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[delivery_notes]') AND name = N'UX_delivery_notes_code')
CREATE UNIQUE NONCLUSTERED INDEX [UX_delivery_notes_code] ON [commercial].[delivery_notes]
(
	[delivery_code] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__delivery_not__id__273B6B37]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[delivery_notes] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__delivery___deliv__2923B3A9]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[delivery_notes] ADD  DEFAULT ('ALB-'+right('000000'+CONVERT([varchar],NEXT VALUE FOR [commercial].[seq_delivery_code]),(6))) FOR [delivery_code]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__delivery___statu__2B0BFC1B]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[delivery_notes] ADD  DEFAULT ('preparado') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__delivery___creat__2CF4448D]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[delivery_notes] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__delivery___is_ac__2DE868C6]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[delivery_notes] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__delivery___signe__35E97D41]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[delivery_notes] ADD  DEFAULT ((0)) FOR [signed]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__delivery___modif__36DDA17A]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[delivery_notes] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__delivery___is_de__0726CEBC]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[delivery_notes] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_commercial_delivery_notes_company]') AND parent_object_id = OBJECT_ID(N'[commercial].[delivery_notes]'))
ALTER TABLE [commercial].[delivery_notes]  WITH CHECK ADD  CONSTRAINT [FK_commercial_delivery_notes_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_commercial_delivery_notes_company]') AND parent_object_id = OBJECT_ID(N'[commercial].[delivery_notes]'))
ALTER TABLE [commercial].[delivery_notes] CHECK CONSTRAINT [FK_commercial_delivery_notes_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_delivery_notes_created_by]') AND parent_object_id = OBJECT_ID(N'[commercial].[delivery_notes]'))
ALTER TABLE [commercial].[delivery_notes]  WITH CHECK ADD  CONSTRAINT [FK_delivery_notes_created_by] FOREIGN KEY([created_by])
REFERENCES [dome_iam].[users] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_delivery_notes_created_by]') AND parent_object_id = OBJECT_ID(N'[commercial].[delivery_notes]'))
ALTER TABLE [commercial].[delivery_notes] CHECK CONSTRAINT [FK_delivery_notes_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_delivery_notes_customer]') AND parent_object_id = OBJECT_ID(N'[commercial].[delivery_notes]'))
ALTER TABLE [commercial].[delivery_notes]  WITH CHECK ADD  CONSTRAINT [FK_delivery_notes_customer] FOREIGN KEY([customer_id])
REFERENCES [engineering].[customers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_delivery_notes_customer]') AND parent_object_id = OBJECT_ID(N'[commercial].[delivery_notes]'))
ALTER TABLE [commercial].[delivery_notes] CHECK CONSTRAINT [FK_delivery_notes_customer]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_delivery_notes_of]') AND parent_object_id = OBJECT_ID(N'[commercial].[delivery_notes]'))
ALTER TABLE [commercial].[delivery_notes]  WITH CHECK ADD  CONSTRAINT [FK_delivery_notes_of] FOREIGN KEY([of_id])
REFERENCES [maintenance].[manufacturing_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_delivery_notes_of]') AND parent_object_id = OBJECT_ID(N'[commercial].[delivery_notes]'))
ALTER TABLE [commercial].[delivery_notes] CHECK CONSTRAINT [FK_delivery_notes_of]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_delivery_notes_order]') AND parent_object_id = OBJECT_ID(N'[commercial].[delivery_notes]'))
ALTER TABLE [commercial].[delivery_notes]  WITH CHECK ADD  CONSTRAINT [FK_delivery_notes_order] FOREIGN KEY([order_id])
REFERENCES [commercial].[client_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_delivery_notes_order]') AND parent_object_id = OBJECT_ID(N'[commercial].[delivery_notes]'))
ALTER TABLE [commercial].[delivery_notes] CHECK CONSTRAINT [FK_delivery_notes_order]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_delivery_notes_quality_certificate_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[delivery_notes]'))
ALTER TABLE [commercial].[delivery_notes]  WITH CHECK ADD  CONSTRAINT [FK_delivery_notes_quality_certificate_id] FOREIGN KEY([quality_certificate_id])
REFERENCES [quality].[certificates] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_delivery_notes_quality_certificate_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[delivery_notes]'))
ALTER TABLE [commercial].[delivery_notes] CHECK CONSTRAINT [FK_delivery_notes_quality_certificate_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_delivery_notes_shipment_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[delivery_notes]'))
ALTER TABLE [commercial].[delivery_notes]  WITH CHECK ADD  CONSTRAINT [FK_delivery_notes_shipment_id] FOREIGN KEY([shipment_id])
REFERENCES [logistics].[shipment_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_delivery_notes_shipment_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[delivery_notes]'))
ALTER TABLE [commercial].[delivery_notes] CHECK CONSTRAINT [FK_delivery_notes_shipment_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_delivery_notes_total_boxes_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[delivery_notes]'))
ALTER TABLE [commercial].[delivery_notes]  WITH CHECK ADD  CONSTRAINT [CHK_commercial_delivery_notes_total_boxes_nn] CHECK  (([total_boxes]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_delivery_notes_total_boxes_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[delivery_notes]'))
ALTER TABLE [commercial].[delivery_notes] CHECK CONSTRAINT [CHK_commercial_delivery_notes_total_boxes_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_delivery_notes_total_weight_kg_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[delivery_notes]'))
ALTER TABLE [commercial].[delivery_notes]  WITH CHECK ADD  CONSTRAINT [CHK_commercial_delivery_notes_total_weight_kg_nn] CHECK  (([total_weight_kg]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_delivery_notes_total_weight_kg_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[delivery_notes]'))
ALTER TABLE [commercial].[delivery_notes] CHECK CONSTRAINT [CHK_commercial_delivery_notes_total_weight_kg_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK__delivery___quant__2A17D7E2]') AND parent_object_id = OBJECT_ID(N'[commercial].[delivery_notes]'))
ALTER TABLE [commercial].[delivery_notes]  WITH CHECK ADD CHECK  (([quantity_delivered]>(0)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK__delivery___statu__2C002054]') AND parent_object_id = OBJECT_ID(N'[commercial].[delivery_notes]'))
ALTER TABLE [commercial].[delivery_notes]  WITH CHECK ADD CHECK  (([status]='firmado' OR [status]='entregado' OR [status]='enviado' OR [status]='preparado'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_delivery_notes_quantity_delivered_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[delivery_notes]'))
ALTER TABLE [commercial].[delivery_notes]  WITH CHECK ADD  CONSTRAINT [CK_delivery_notes_quantity_delivered_nonneg] CHECK  (([quantity_delivered] IS NULL OR [quantity_delivered]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_delivery_notes_quantity_delivered_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[delivery_notes]'))
ALTER TABLE [commercial].[delivery_notes] CHECK CONSTRAINT [CK_delivery_notes_quantity_delivered_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[tr_delivery_notes_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[tr_delivery_notes_audit] ON [commercial].[delivery_notes] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''delivery_notes'', @op, SYSTEM_USER, ''commercial'';
END' 
GO
ALTER TABLE [commercial].[delivery_notes] ENABLE TRIGGER [tr_delivery_notes_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[TR_delivery_notes_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[TR_delivery_notes_modified_at] ON [commercial].[delivery_notes] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [commercial].[delivery_notes] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [commercial].[delivery_notes] ENABLE TRIGGER [TR_delivery_notes_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[trg_audit_commercial_delivery_notes]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_commercial_delivery_notes] ON [commercial].[delivery_notes]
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
                ''commercial.delivery_notes'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [commercial].[delivery_notes] ENABLE TRIGGER [trg_audit_commercial_delivery_notes]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[die_cost_breakdown]') AND type in (N'U'))
BEGIN
CREATE TABLE [commercial].[die_cost_breakdown](
	[id] [uniqueidentifier] NOT NULL,
	[quotation_id] [uniqueidentifier] NOT NULL,
	[project_id] [uniqueidentifier] NULL,
	[cost_category] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[quantity] [decimal](10, 2) NOT NULL,
	[unit_cost_eur] [decimal](12, 2) NOT NULL,
	[total_cost_eur]  AS ([quantity]*[unit_cost_eur]) PERSISTED,
	[margin_pct] [decimal](5, 2) NOT NULL,
	[selling_price_eur]  AS (([quantity]*[unit_cost_eur])*((1)+[margin_pct]/(100.0))) PERSISTED,
	[supplier_id] [uniqueidentifier] NULL,
	[is_subcontracted] [bit] NOT NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_die_cost_breakdown] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[die_cost_breakdown]') AND name = N'idx_FK_dcb_quotation')
CREATE NONCLUSTERED INDEX [idx_FK_dcb_quotation] ON [commercial].[die_cost_breakdown]
(
	[quotation_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[die_cost_breakdown]') AND name = N'IX_die_cost_breakdown_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_die_cost_breakdown_company_id_fk] ON [commercial].[die_cost_breakdown]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[die_cost_breakdown]') AND name = N'IX_die_cost_breakdown_project_id_fk')
CREATE NONCLUSTERED INDEX [IX_die_cost_breakdown_project_id_fk] ON [commercial].[die_cost_breakdown]
(
	[project_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[die_cost_breakdown]') AND name = N'IX_die_cost_breakdown_supplier_id_fk')
CREATE NONCLUSTERED INDEX [IX_die_cost_breakdown_supplier_id_fk] ON [commercial].[die_cost_breakdown]
(
	[supplier_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__die_cost_bre__id__4322B177]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[die_cost_breakdown] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__die_cost___quant__4416D5B0]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[die_cost_breakdown] ADD  DEFAULT ((1)) FOR [quantity]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__die_cost___margi__450AF9E9]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[die_cost_breakdown] ADD  DEFAULT ((0)) FOR [margin_pct]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__die_cost___is_su__45FF1E22]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[die_cost_breakdown] ADD  DEFAULT ((0)) FOR [is_subcontracted]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__die_cost___creat__46F3425B]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[die_cost_breakdown] ADD  DEFAULT (getutcdate()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__die_cost___modif__28FB2D25]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[die_cost_breakdown] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__die_cost___is_de__081AF2F5]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[die_cost_breakdown] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_dcb_quotation]') AND parent_object_id = OBJECT_ID(N'[commercial].[die_cost_breakdown]'))
ALTER TABLE [commercial].[die_cost_breakdown]  WITH CHECK ADD  CONSTRAINT [fk_dcb_quotation] FOREIGN KEY([quotation_id])
REFERENCES [commercial].[quotations] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_dcb_quotation]') AND parent_object_id = OBJECT_ID(N'[commercial].[die_cost_breakdown]'))
ALTER TABLE [commercial].[die_cost_breakdown] CHECK CONSTRAINT [fk_dcb_quotation]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_die_cost_breakdown_company_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[die_cost_breakdown]'))
ALTER TABLE [commercial].[die_cost_breakdown]  WITH CHECK ADD  CONSTRAINT [FK_die_cost_breakdown_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_die_cost_breakdown_company_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[die_cost_breakdown]'))
ALTER TABLE [commercial].[die_cost_breakdown] CHECK CONSTRAINT [FK_die_cost_breakdown_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_die_cost_breakdown_project_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[die_cost_breakdown]'))
ALTER TABLE [commercial].[die_cost_breakdown]  WITH CHECK ADD  CONSTRAINT [FK_die_cost_breakdown_project_id] FOREIGN KEY([project_id])
REFERENCES [engineering].[design_projects] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_die_cost_breakdown_project_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[die_cost_breakdown]'))
ALTER TABLE [commercial].[die_cost_breakdown] CHECK CONSTRAINT [FK_die_cost_breakdown_project_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_die_cost_breakdown_supplier_id_to_suppliers]') AND parent_object_id = OBJECT_ID(N'[commercial].[die_cost_breakdown]'))
ALTER TABLE [commercial].[die_cost_breakdown]  WITH CHECK ADD  CONSTRAINT [FK_die_cost_breakdown_supplier_id_to_suppliers] FOREIGN KEY([supplier_id])
REFERENCES [master].[suppliers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_die_cost_breakdown_supplier_id_to_suppliers]') AND parent_object_id = OBJECT_ID(N'[commercial].[die_cost_breakdown]'))
ALTER TABLE [commercial].[die_cost_breakdown] CHECK CONSTRAINT [FK_die_cost_breakdown_supplier_id_to_suppliers]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_die_cost_breakdown_selling_price_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[die_cost_breakdown]'))
ALTER TABLE [commercial].[die_cost_breakdown]  WITH CHECK ADD  CONSTRAINT [CHK_commercial_die_cost_breakdown_selling_price_eur_nn] CHECK  (([selling_price_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_die_cost_breakdown_selling_price_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[die_cost_breakdown]'))
ALTER TABLE [commercial].[die_cost_breakdown] CHECK CONSTRAINT [CHK_commercial_die_cost_breakdown_selling_price_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_die_cost_breakdown_total_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[die_cost_breakdown]'))
ALTER TABLE [commercial].[die_cost_breakdown]  WITH CHECK ADD  CONSTRAINT [CHK_commercial_die_cost_breakdown_total_cost_eur_nn] CHECK  (([total_cost_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_die_cost_breakdown_total_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[die_cost_breakdown]'))
ALTER TABLE [commercial].[die_cost_breakdown] CHECK CONSTRAINT [CHK_commercial_die_cost_breakdown_total_cost_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_die_cost_breakdown_unit_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[die_cost_breakdown]'))
ALTER TABLE [commercial].[die_cost_breakdown]  WITH CHECK ADD  CONSTRAINT [CHK_commercial_die_cost_breakdown_unit_cost_eur_nn] CHECK  (([unit_cost_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_die_cost_breakdown_unit_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[die_cost_breakdown]'))
ALTER TABLE [commercial].[die_cost_breakdown] CHECK CONSTRAINT [CHK_commercial_die_cost_breakdown_unit_cost_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[ck_dcb_category]') AND parent_object_id = OBJECT_ID(N'[commercial].[die_cost_breakdown]'))
ALTER TABLE [commercial].[die_cost_breakdown]  WITH CHECK ADD  CONSTRAINT [ck_dcb_category] CHECK  (([cost_category]='other' OR [cost_category]='transport' OR [cost_category]='subcontract' OR [cost_category]='design' OR [cost_category]='tryout' OR [cost_category]='assembly' OR [cost_category]='grinding' OR [cost_category]='edm' OR [cost_category]='coating' OR [cost_category]='heat_treatment' OR [cost_category]='machining' OR [cost_category]='steel'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[ck_dcb_category]') AND parent_object_id = OBJECT_ID(N'[commercial].[die_cost_breakdown]'))
ALTER TABLE [commercial].[die_cost_breakdown] CHECK CONSTRAINT [ck_dcb_category]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_die_cost_breakdown_margin_pct_pct]') AND parent_object_id = OBJECT_ID(N'[commercial].[die_cost_breakdown]'))
ALTER TABLE [commercial].[die_cost_breakdown]  WITH CHECK ADD  CONSTRAINT [CK_die_cost_breakdown_margin_pct_pct] CHECK  (([margin_pct] IS NULL OR [margin_pct]>=(0) AND [margin_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_die_cost_breakdown_margin_pct_pct]') AND parent_object_id = OBJECT_ID(N'[commercial].[die_cost_breakdown]'))
ALTER TABLE [commercial].[die_cost_breakdown] CHECK CONSTRAINT [CK_die_cost_breakdown_margin_pct_pct]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_die_cost_breakdown_quantity_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[die_cost_breakdown]'))
ALTER TABLE [commercial].[die_cost_breakdown]  WITH CHECK ADD  CONSTRAINT [CK_die_cost_breakdown_quantity_nonneg] CHECK  (([quantity] IS NULL OR [quantity]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_die_cost_breakdown_quantity_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[die_cost_breakdown]'))
ALTER TABLE [commercial].[die_cost_breakdown] CHECK CONSTRAINT [CK_die_cost_breakdown_quantity_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_die_cost_qty]') AND parent_object_id = OBJECT_ID(N'[commercial].[die_cost_breakdown]'))
ALTER TABLE [commercial].[die_cost_breakdown]  WITH CHECK ADD  CONSTRAINT [CK_die_cost_qty] CHECK  (([quantity]>(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_die_cost_qty]') AND parent_object_id = OBJECT_ID(N'[commercial].[die_cost_breakdown]'))
ALTER TABLE [commercial].[die_cost_breakdown] CHECK CONSTRAINT [CK_die_cost_qty]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[tr_die_cost_breakdown_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[tr_die_cost_breakdown_audit] ON [commercial].[die_cost_breakdown]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''die_cost_breakdown'', @id, @op, SYSTEM_USER, N''commercial'')
        END' 
GO
ALTER TABLE [commercial].[die_cost_breakdown] ENABLE TRIGGER [tr_die_cost_breakdown_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[TR_die_cost_breakdown_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[TR_die_cost_breakdown_modified_at] ON [commercial].[die_cost_breakdown] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [commercial].[die_cost_breakdown] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [commercial].[die_cost_breakdown] ENABLE TRIGGER [TR_die_cost_breakdown_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[trg_audit_commercial_die_cost_breakdown]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_commercial_die_cost_breakdown] ON [commercial].[die_cost_breakdown]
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
                ''commercial.die_cost_breakdown'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [commercial].[die_cost_breakdown] ENABLE TRIGGER [trg_audit_commercial_die_cost_breakdown]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[dna_match_criteria]') AND type in (N'U'))
BEGIN
CREATE TABLE [commercial].[dna_match_criteria](
	[id] [uniqueidentifier] NOT NULL,
	[quotation_id] [uniqueidentifier] NOT NULL,
	[process_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[material_spec] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[num_stages_min] [int] NULL,
	[num_stages_max] [int] NULL,
	[strip_width_min_mm] [decimal](10, 2) NULL,
	[strip_width_max_mm] [decimal](10, 2) NULL,
	[part_weight_min_g] [decimal](10, 3) NULL,
	[part_weight_max_g] [decimal](10, 3) NULL,
	[part_complexity] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[matches_found] [int] NOT NULL,
	[search_date] [datetime2](3) NOT NULL,
	[searched_by] [uniqueidentifier] NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_dna_criteria] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[dna_match_criteria]') AND name = N'IX_dna_match_criteria_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_dna_match_criteria_company_id_fk] ON [commercial].[dna_match_criteria]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[dna_match_criteria]') AND name = N'IX_dna_match_criteria_quotation_id')
CREATE NONCLUSTERED INDEX [IX_dna_match_criteria_quotation_id] ON [commercial].[dna_match_criteria]
(
	[quotation_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[dna_match_criteria]') AND name = N'IX_dna_match_criteria_searched_by')
CREATE NONCLUSTERED INDEX [IX_dna_match_criteria_searched_by] ON [commercial].[dna_match_criteria]
(
	[searched_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__dna_match_cr__id__02883E1E]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[dna_match_criteria] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__dna_match__match__037C6257]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[dna_match_criteria] ADD  DEFAULT ((0)) FOR [matches_found]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__dna_match__searc__04708690]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[dna_match_criteria] ADD  DEFAULT (sysdatetime()) FOR [search_date]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__dna_match__creat__26D156E3]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[dna_match_criteria] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__dna_match__creat__316FAC3E]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[dna_match_criteria] ADD  DEFAULT (suser_sname()) FOR [created_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__dna_match__modif__2F1E1ACF]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[dna_match_criteria] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__dna_match__modif__3357F4B0]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[dna_match_criteria] ADD  DEFAULT (suser_sname()) FOR [modified_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__dna_match__is_de__090F172E]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[dna_match_criteria] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_dna_match_criteria_company_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[dna_match_criteria]'))
ALTER TABLE [commercial].[dna_match_criteria]  WITH CHECK ADD  CONSTRAINT [FK_dna_match_criteria_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_dna_match_criteria_company_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[dna_match_criteria]'))
ALTER TABLE [commercial].[dna_match_criteria] CHECK CONSTRAINT [FK_dna_match_criteria_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_dna_quotation]') AND parent_object_id = OBJECT_ID(N'[commercial].[dna_match_criteria]'))
ALTER TABLE [commercial].[dna_match_criteria]  WITH CHECK ADD  CONSTRAINT [fk_dna_quotation] FOREIGN KEY([quotation_id])
REFERENCES [commercial].[quotations] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_dna_quotation]') AND parent_object_id = OBJECT_ID(N'[commercial].[dna_match_criteria]'))
ALTER TABLE [commercial].[dna_match_criteria] CHECK CONSTRAINT [fk_dna_quotation]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_dna_searched_by]') AND parent_object_id = OBJECT_ID(N'[commercial].[dna_match_criteria]'))
ALTER TABLE [commercial].[dna_match_criteria]  WITH CHECK ADD  CONSTRAINT [fk_dna_searched_by] FOREIGN KEY([searched_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_dna_searched_by]') AND parent_object_id = OBJECT_ID(N'[commercial].[dna_match_criteria]'))
ALTER TABLE [commercial].[dna_match_criteria] CHECK CONSTRAINT [fk_dna_searched_by]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[ck_dna_complexity]') AND parent_object_id = OBJECT_ID(N'[commercial].[dna_match_criteria]'))
ALTER TABLE [commercial].[dna_match_criteria]  WITH CHECK ADD  CONSTRAINT [ck_dna_complexity] CHECK  (([part_complexity] IS NULL OR ([part_complexity]='muy_alta' OR [part_complexity]='alta' OR [part_complexity]='media' OR [part_complexity]='baja')))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[ck_dna_complexity]') AND parent_object_id = OBJECT_ID(N'[commercial].[dna_match_criteria]'))
ALTER TABLE [commercial].[dna_match_criteria] CHECK CONSTRAINT [ck_dna_complexity]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_dna_match_criteria_part_weight_max_g_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[dna_match_criteria]'))
ALTER TABLE [commercial].[dna_match_criteria]  WITH CHECK ADD  CONSTRAINT [CK_dna_match_criteria_part_weight_max_g_nonneg] CHECK  (([part_weight_max_g] IS NULL OR [part_weight_max_g]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_dna_match_criteria_part_weight_max_g_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[dna_match_criteria]'))
ALTER TABLE [commercial].[dna_match_criteria] CHECK CONSTRAINT [CK_dna_match_criteria_part_weight_max_g_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_dna_match_criteria_part_weight_min_g_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[dna_match_criteria]'))
ALTER TABLE [commercial].[dna_match_criteria]  WITH CHECK ADD  CONSTRAINT [CK_dna_match_criteria_part_weight_min_g_nonneg] CHECK  (([part_weight_min_g] IS NULL OR [part_weight_min_g]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_dna_match_criteria_part_weight_min_g_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[dna_match_criteria]'))
ALTER TABLE [commercial].[dna_match_criteria] CHECK CONSTRAINT [CK_dna_match_criteria_part_weight_min_g_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_dna_match_criteria_strip_width_max_mm_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[dna_match_criteria]'))
ALTER TABLE [commercial].[dna_match_criteria]  WITH CHECK ADD  CONSTRAINT [CK_dna_match_criteria_strip_width_max_mm_nonneg] CHECK  (([strip_width_max_mm] IS NULL OR [strip_width_max_mm]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_dna_match_criteria_strip_width_max_mm_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[dna_match_criteria]'))
ALTER TABLE [commercial].[dna_match_criteria] CHECK CONSTRAINT [CK_dna_match_criteria_strip_width_max_mm_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_dna_match_criteria_strip_width_min_mm_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[dna_match_criteria]'))
ALTER TABLE [commercial].[dna_match_criteria]  WITH CHECK ADD  CONSTRAINT [CK_dna_match_criteria_strip_width_min_mm_nonneg] CHECK  (([strip_width_min_mm] IS NULL OR [strip_width_min_mm]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_dna_match_criteria_strip_width_min_mm_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[dna_match_criteria]'))
ALTER TABLE [commercial].[dna_match_criteria] CHECK CONSTRAINT [CK_dna_match_criteria_strip_width_min_mm_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_dna_process_type]') AND parent_object_id = OBJECT_ID(N'[commercial].[dna_match_criteria]'))
ALTER TABLE [commercial].[dna_match_criteria]  WITH CHECK ADD  CONSTRAINT [CK_dna_process_type] CHECK  (([process_type]='deep_drawing' OR [process_type]='blanking' OR [process_type]='forming' OR [process_type]='compound' OR [process_type]='transfer' OR [process_type]='progressive'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_dna_process_type]') AND parent_object_id = OBJECT_ID(N'[commercial].[dna_match_criteria]'))
ALTER TABLE [commercial].[dna_match_criteria] CHECK CONSTRAINT [CK_dna_process_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[tr_dna_match_criteria_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[tr_dna_match_criteria_audit] ON [commercial].[dna_match_criteria] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''dna_match_criteria'', @op, SYSTEM_USER, ''commercial'';
END' 
GO
ALTER TABLE [commercial].[dna_match_criteria] ENABLE TRIGGER [tr_dna_match_criteria_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[TR_dna_match_criteria_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[TR_dna_match_criteria_modified_at] ON [commercial].[dna_match_criteria] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [commercial].[dna_match_criteria] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [commercial].[dna_match_criteria] ENABLE TRIGGER [TR_dna_match_criteria_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[trg_audit_commercial_dna_match_criteria]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_commercial_dna_match_criteria] ON [commercial].[dna_match_criteria]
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
                ''commercial.dna_match_criteria'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [commercial].[dna_match_criteria] ENABLE TRIGGER [trg_audit_commercial_dna_match_criteria]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[dna_match_results]') AND type in (N'U'))
BEGIN
CREATE TABLE [commercial].[dna_match_results](
	[id] [uniqueidentifier] NOT NULL,
	[criteria_id] [uniqueidentifier] NOT NULL,
	[die_id] [uniqueidentifier] NOT NULL,
	[match_score] [decimal](5, 2) NOT NULL,
	[score_breakdown_json] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[actual_total_hours] [decimal](10, 2) NULL,
	[actual_total_cost_eur] [decimal](12, 4) NULL,
	[is_selected] [bit] NOT NULL,
	[selected_by] [uniqueidentifier] NULL,
	[selected_at] [datetime2](3) NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_dna_results] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[dna_match_results]') AND name = N'IX_dna_match_results_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_dna_match_results_company_id_fk] ON [commercial].[dna_match_results]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[dna_match_results]') AND name = N'IX_dna_match_results_die_id')
CREATE NONCLUSTERED INDEX [IX_dna_match_results_die_id] ON [commercial].[dna_match_results]
(
	[die_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[dna_match_results]') AND name = N'IX_dna_match_results_selected_by')
CREATE NONCLUSTERED INDEX [IX_dna_match_results_selected_by] ON [commercial].[dna_match_results]
(
	[selected_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[dna_match_results]') AND name = N'ix_dnar_criteria')
CREATE NONCLUSTERED INDEX [ix_dnar_criteria] ON [commercial].[dna_match_results]
(
	[criteria_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[dna_match_results]') AND name = N'ix_dnar_score')
CREATE NONCLUSTERED INDEX [ix_dnar_score] ON [commercial].[dna_match_results]
(
	[match_score] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__dna_match_re__id__0A295FE6]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[dna_match_results] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__dna_match__is_se__0B1D841F]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[dna_match_results] ADD  DEFAULT ((0)) FOR [is_selected]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__dna_match__creat__27C57B1C]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[dna_match_results] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__dna_match__creat__344C18E9]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[dna_match_results] ADD  DEFAULT (suser_sname()) FOR [created_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__dna_match__modif__4AC63544]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[dna_match_results] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__dna_match__modif__3634615B]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[dna_match_results] ADD  DEFAULT (suser_sname()) FOR [modified_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__dna_match__is_de__0A033B67]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[dna_match_results] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_dna_match_results_company_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[dna_match_results]'))
ALTER TABLE [commercial].[dna_match_results]  WITH CHECK ADD  CONSTRAINT [FK_dna_match_results_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_dna_match_results_company_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[dna_match_results]'))
ALTER TABLE [commercial].[dna_match_results] CHECK CONSTRAINT [FK_dna_match_results_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_dnar_criteria]') AND parent_object_id = OBJECT_ID(N'[commercial].[dna_match_results]'))
ALTER TABLE [commercial].[dna_match_results]  WITH CHECK ADD  CONSTRAINT [fk_dnar_criteria] FOREIGN KEY([criteria_id])
REFERENCES [commercial].[dna_match_criteria] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_dnar_criteria]') AND parent_object_id = OBJECT_ID(N'[commercial].[dna_match_results]'))
ALTER TABLE [commercial].[dna_match_results] CHECK CONSTRAINT [fk_dnar_criteria]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_dnar_die]') AND parent_object_id = OBJECT_ID(N'[commercial].[dna_match_results]'))
ALTER TABLE [commercial].[dna_match_results]  WITH CHECK ADD  CONSTRAINT [fk_dnar_die] FOREIGN KEY([die_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_dnar_die]') AND parent_object_id = OBJECT_ID(N'[commercial].[dna_match_results]'))
ALTER TABLE [commercial].[dna_match_results] CHECK CONSTRAINT [fk_dnar_die]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_dnar_selected]') AND parent_object_id = OBJECT_ID(N'[commercial].[dna_match_results]'))
ALTER TABLE [commercial].[dna_match_results]  WITH CHECK ADD  CONSTRAINT [fk_dnar_selected] FOREIGN KEY([selected_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_dnar_selected]') AND parent_object_id = OBJECT_ID(N'[commercial].[dna_match_results]'))
ALTER TABLE [commercial].[dna_match_results] CHECK CONSTRAINT [fk_dnar_selected]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_dna_match_results_actual_total_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[dna_match_results]'))
ALTER TABLE [commercial].[dna_match_results]  WITH CHECK ADD  CONSTRAINT [CHK_commercial_dna_match_results_actual_total_cost_eur_nn] CHECK  (([actual_total_cost_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_dna_match_results_actual_total_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[dna_match_results]'))
ALTER TABLE [commercial].[dna_match_results] CHECK CONSTRAINT [CHK_commercial_dna_match_results_actual_total_cost_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_dna_match_results_actual_total_hours_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[dna_match_results]'))
ALTER TABLE [commercial].[dna_match_results]  WITH CHECK ADD  CONSTRAINT [CHK_commercial_dna_match_results_actual_total_hours_nn] CHECK  (([actual_total_hours]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_dna_match_results_actual_total_hours_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[dna_match_results]'))
ALTER TABLE [commercial].[dna_match_results] CHECK CONSTRAINT [CHK_commercial_dna_match_results_actual_total_hours_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[ck_dnar_json]') AND parent_object_id = OBJECT_ID(N'[commercial].[dna_match_results]'))
ALTER TABLE [commercial].[dna_match_results]  WITH CHECK ADD  CONSTRAINT [ck_dnar_json] CHECK  (([score_breakdown_json] IS NULL OR isjson([score_breakdown_json])=(1)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[ck_dnar_json]') AND parent_object_id = OBJECT_ID(N'[commercial].[dna_match_results]'))
ALTER TABLE [commercial].[dna_match_results] CHECK CONSTRAINT [ck_dnar_json]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[ck_dnar_score]') AND parent_object_id = OBJECT_ID(N'[commercial].[dna_match_results]'))
ALTER TABLE [commercial].[dna_match_results]  WITH CHECK ADD  CONSTRAINT [ck_dnar_score] CHECK  (([match_score]>=(0) AND [match_score]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[ck_dnar_score]') AND parent_object_id = OBJECT_ID(N'[commercial].[dna_match_results]'))
ALTER TABLE [commercial].[dna_match_results] CHECK CONSTRAINT [ck_dnar_score]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[tr_dna_match_results_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[tr_dna_match_results_audit] ON [commercial].[dna_match_results] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''dna_match_results'', @op, SYSTEM_USER, ''commercial'';
END' 
GO
ALTER TABLE [commercial].[dna_match_results] ENABLE TRIGGER [tr_dna_match_results_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[TR_dna_match_results_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[TR_dna_match_results_modified_at] ON [commercial].[dna_match_results] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [commercial].[dna_match_results] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [commercial].[dna_match_results] ENABLE TRIGGER [TR_dna_match_results_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[trg_audit_commercial_dna_match_results]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_commercial_dna_match_results] ON [commercial].[dna_match_results]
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
                ''commercial.dna_match_results'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [commercial].[dna_match_results] ENABLE TRIGGER [trg_audit_commercial_dna_match_results]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[incidents]') AND type in (N'U'))
BEGIN
CREATE TABLE [commercial].[incidents](
	[id] [uniqueidentifier] NOT NULL,
	[incident_id] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[area] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[incident_type] [varchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[severity] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[date_occurred] [datetime2](7) NOT NULL,
	[description] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[impact_description] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[customer_id] [uniqueidentifier] NULL,
	[order_id] [uniqueidentifier] NULL,
	[project_id] [uniqueidentifier] NULL,
	[responsible_id] [uniqueidentifier] NULL,
	[status] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[resolution_notes] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[incident_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[incidents]') AND name = N'IX_commercial_incidents_date')
CREATE NONCLUSTERED INDEX [IX_commercial_incidents_date] ON [commercial].[incidents]
(
	[date_occurred] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__incidents__id__1BD7D2DF]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[incidents] ADD  DEFAULT (newid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__incidents__statu__1CCBF718]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[incidents] ADD  DEFAULT ('Open') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__incidents__creat__1DC01B51]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[incidents] ADD  DEFAULT (getdate()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__incidents__is_de__1EB43F8A]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[incidents] ADD  DEFAULT ((1)) FOR [is_demo_data]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[trg_audit_commercial_incidents]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[trg_audit_commercial_incidents] ON [commercial].[incidents]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''commercial.incidents'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [commercial].[incidents] ENABLE TRIGGER [trg_audit_commercial_incidents]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[internal_invoices]') AND type in (N'U'))
BEGIN
CREATE TABLE [commercial].[internal_invoices](
	[id] [uniqueidentifier] NOT NULL,
	[invoice_code] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[of_id] [uniqueidentifier] NULL,
	[concept] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[quantity] [int] NULL,
	[unit_price_eur] [decimal](10, 2) NOT NULL,
	[total_eur]  AS ([quantity]*[unit_price_eur]),
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[notes] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[is_active] [bit] NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[from_company_id] [uniqueidentifier] NULL,
	[to_company_id] [uniqueidentifier] NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
	[transfer_price_eur] [decimal](12, 2) NULL,
	[is_at_cost] [bit] NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[internal_invoices]') AND name = N'idx_FK_commercial_internal_invoices_company')
CREATE NONCLUSTERED INDEX [idx_FK_commercial_internal_invoices_company] ON [commercial].[internal_invoices]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[internal_invoices]') AND name = N'idx_FK_internal_invoices_created_by')
CREATE NONCLUSTERED INDEX [idx_FK_internal_invoices_created_by] ON [commercial].[internal_invoices]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[internal_invoices]') AND name = N'IX_internal_invoices_from_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_internal_invoices_from_company_id_fk] ON [commercial].[internal_invoices]
(
	[from_company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[internal_invoices]') AND name = N'IX_internal_invoices_to_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_internal_invoices_to_company_id_fk] ON [commercial].[internal_invoices]
(
	[to_company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__internal_inv__id__6F370936]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[internal_invoices] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__internal___quant__711F51A8]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[internal_invoices] ADD  DEFAULT ((1)) FOR [quantity]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__internal___statu__73079A1A]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[internal_invoices] ADD  DEFAULT ('borrador') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__internal___creat__74EFE28C]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[internal_invoices] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__internal___is_ac__75E406C5]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[internal_invoices] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__internal___modif__4932F28D]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[internal_invoices] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__internal___is_de__0AF75FA0]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[internal_invoices] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_commercial_internal_invoices_company]') AND parent_object_id = OBJECT_ID(N'[commercial].[internal_invoices]'))
ALTER TABLE [commercial].[internal_invoices]  WITH CHECK ADD  CONSTRAINT [FK_commercial_internal_invoices_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_commercial_internal_invoices_company]') AND parent_object_id = OBJECT_ID(N'[commercial].[internal_invoices]'))
ALTER TABLE [commercial].[internal_invoices] CHECK CONSTRAINT [FK_commercial_internal_invoices_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_internal_invoices_created_by]') AND parent_object_id = OBJECT_ID(N'[commercial].[internal_invoices]'))
ALTER TABLE [commercial].[internal_invoices]  WITH CHECK ADD  CONSTRAINT [FK_internal_invoices_created_by] FOREIGN KEY([created_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_internal_invoices_created_by]') AND parent_object_id = OBJECT_ID(N'[commercial].[internal_invoices]'))
ALTER TABLE [commercial].[internal_invoices] CHECK CONSTRAINT [FK_internal_invoices_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_internal_invoices_from_company_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[internal_invoices]'))
ALTER TABLE [commercial].[internal_invoices]  WITH CHECK ADD  CONSTRAINT [FK_internal_invoices_from_company_id] FOREIGN KEY([from_company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_internal_invoices_from_company_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[internal_invoices]'))
ALTER TABLE [commercial].[internal_invoices] CHECK CONSTRAINT [FK_internal_invoices_from_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_internal_invoices_to_company_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[internal_invoices]'))
ALTER TABLE [commercial].[internal_invoices]  WITH CHECK ADD  CONSTRAINT [FK_internal_invoices_to_company_id] FOREIGN KEY([to_company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_internal_invoices_to_company_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[internal_invoices]'))
ALTER TABLE [commercial].[internal_invoices] CHECK CONSTRAINT [FK_internal_invoices_to_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_internal_invoices_quantity_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[internal_invoices]'))
ALTER TABLE [commercial].[internal_invoices]  WITH CHECK ADD  CONSTRAINT [CHK_commercial_internal_invoices_quantity_nn] CHECK  (([quantity]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_internal_invoices_quantity_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[internal_invoices]'))
ALTER TABLE [commercial].[internal_invoices] CHECK CONSTRAINT [CHK_commercial_internal_invoices_quantity_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK__internal___statu__73FBBE53]') AND parent_object_id = OBJECT_ID(N'[commercial].[internal_invoices]'))
ALTER TABLE [commercial].[internal_invoices]  WITH CHECK ADD CHECK  (([status]='anulada' OR [status]='pagada' OR [status]='aceptada' OR [status]='enviada' OR [status]='borrador'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK__internal___unit___721375E1]') AND parent_object_id = OBJECT_ID(N'[commercial].[internal_invoices]'))
ALTER TABLE [commercial].[internal_invoices]  WITH CHECK ADD CHECK  (([unit_price_eur]>=(0)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[ck_ii_transfer_price_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[internal_invoices]'))
ALTER TABLE [commercial].[internal_invoices]  WITH CHECK ADD  CONSTRAINT [ck_ii_transfer_price_nonneg] CHECK  (([transfer_price_eur] IS NULL OR [transfer_price_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[ck_ii_transfer_price_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[internal_invoices]'))
ALTER TABLE [commercial].[internal_invoices] CHECK CONSTRAINT [ck_ii_transfer_price_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[tr_internal_invoices_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[tr_internal_invoices_audit] ON [commercial].[internal_invoices]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''internal_invoices'', @id, @op, SYSTEM_USER, N''commercial'')
        END' 
GO
ALTER TABLE [commercial].[internal_invoices] ENABLE TRIGGER [tr_internal_invoices_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[TR_internal_invoices_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[TR_internal_invoices_modified_at] ON [commercial].[internal_invoices] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [commercial].[internal_invoices] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [commercial].[internal_invoices] ENABLE TRIGGER [TR_internal_invoices_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[trg_audit_commercial_internal_invoices]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_commercial_internal_invoices] ON [commercial].[internal_invoices]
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
                ''commercial.internal_invoices'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [commercial].[internal_invoices] ENABLE TRIGGER [trg_audit_commercial_internal_invoices]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[invoices]') AND type in (N'U'))
BEGIN
CREATE TABLE [commercial].[invoices](
	[id] [uniqueidentifier] NOT NULL,
	[invoice_code] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[delivery_note_id] [uniqueidentifier] NULL,
	[order_id] [uniqueidentifier] NOT NULL,
	[customer_id] [uniqueidentifier] NOT NULL,
	[invoice_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[quantity] [int] NOT NULL,
	[unit_price_eur] [decimal](10, 4) NOT NULL,
	[subtotal_eur]  AS (CONVERT([decimal](12,2),[quantity])*[unit_price_eur]) PERSISTED,
	[tax_rate] [decimal](5, 2) NOT NULL,
	[tax_eur]  AS (((CONVERT([decimal](12,2),[quantity])*[unit_price_eur])*[tax_rate])/(100.0)),
	[total_eur]  AS ((CONVERT([decimal](12,2),[quantity])*[unit_price_eur])*((1)+[tax_rate]/(100.0))),
	[payment_terms] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[payment_due_date] [datetime2](7) NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[paid_at] [datetime2](7) NULL,
	[paid_amount_eur] [decimal](12, 2) NULL,
	[notes] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
	[is_active] [bit] NOT NULL,
	[payment_status] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[payment_due_days] [int] NULL,
	[last_payment_at] [datetime2](7) NULL,
	[reminder_sent_at] [datetime2](7) NULL,
	[reminder_count] [int] NULL,
	[invoice_number] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[invoice_date] [date] NULL,
	[due_date] [date] NULL,
	[currency_code] [char](3) COLLATE Modern_Spanish_CI_AS NULL,
	[tax_rate_pct] [decimal](5, 2) NULL,
	[tax_amount_eur] [decimal](12, 2) NULL,
	[total_amount_eur] [decimal](12, 2) NULL,
	[total_with_tax_eur] [decimal](12, 2) NULL,
	[sage_reference] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [uniqueidentifier] NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [PK_invoices] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[invoices]') AND name = N'idx_FK_commercial_invoices_company')
CREATE NONCLUSTERED INDEX [idx_FK_commercial_invoices_company] ON [commercial].[invoices]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[invoices]') AND name = N'idx_FK_invoices_delivery')
CREATE NONCLUSTERED INDEX [idx_FK_invoices_delivery] ON [commercial].[invoices]
(
	[delivery_note_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[invoices]') AND name = N'IX_invoices_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_invoices_created_by_fk] ON [commercial].[invoices]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[invoices]') AND name = N'IX_invoices_customer')
CREATE NONCLUSTERED INDEX [IX_invoices_customer] ON [commercial].[invoices]
(
	[customer_id] ASC,
	[status] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[invoices]') AND name = N'IX_invoices_order')
CREATE NONCLUSTERED INDEX [IX_invoices_order] ON [commercial].[invoices]
(
	[order_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[invoices]') AND name = N'UX_invoices_code')
CREATE UNIQUE NONCLUSTERED INDEX [UX_invoices_code] ON [commercial].[invoices]
(
	[invoice_code] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[invoices]') AND name = N'UX_invoices_order_type')
CREATE UNIQUE NONCLUSTERED INDEX [UX_invoices_order_type] ON [commercial].[invoices]
(
	[order_id] ASC,
	[invoice_type] ASC
)
WHERE ([is_active]=(1) AND [order_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__invoices__id__33A1421C]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[invoices] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__invoices__invoic__35898A8E]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[invoices] ADD  DEFAULT ('FAC-'+right('000000'+CONVERT([varchar],NEXT VALUE FOR [commercial].[seq_invoice_code]),(6))) FOR [invoice_code]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__invoices__invoic__367DAEC7]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[invoices] ADD  DEFAULT ('pieza') FOR [invoice_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__invoices__tax_ra__395A1B72]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[invoices] ADD  DEFAULT ((21.00)) FOR [tax_rate]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__invoices__status__3A4E3FAB]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[invoices] ADD  DEFAULT ('borrador') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__invoices__create__3C36881D]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[invoices] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__invoices__is_act__3D2AAC56]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[invoices] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__invoices__paymen__004199A7]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[invoices] ADD  DEFAULT ('pendiente') FOR [payment_status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__invoices__paymen__0135BDE0]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[invoices] ADD  DEFAULT ((30)) FOR [payment_due_days]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__invoices__remind__0229E219]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[invoices] ADD  DEFAULT ((0)) FOR [reminder_count]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__invoices__curren__37D1C5B3]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[invoices] ADD  DEFAULT ('EUR') FOR [currency_code]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__invoices__modifi__38C5E9EC]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[invoices] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__invoices__is_dem__0BEB83D9]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[invoices] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_commercial_invoices_company]') AND parent_object_id = OBJECT_ID(N'[commercial].[invoices]'))
ALTER TABLE [commercial].[invoices]  WITH CHECK ADD  CONSTRAINT [FK_commercial_invoices_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_commercial_invoices_company]') AND parent_object_id = OBJECT_ID(N'[commercial].[invoices]'))
ALTER TABLE [commercial].[invoices] CHECK CONSTRAINT [FK_commercial_invoices_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_invoices_created_by]') AND parent_object_id = OBJECT_ID(N'[commercial].[invoices]'))
ALTER TABLE [commercial].[invoices]  WITH CHECK ADD  CONSTRAINT [FK_invoices_created_by] FOREIGN KEY([created_by])
REFERENCES [dome_iam].[users] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_invoices_created_by]') AND parent_object_id = OBJECT_ID(N'[commercial].[invoices]'))
ALTER TABLE [commercial].[invoices] CHECK CONSTRAINT [FK_invoices_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_invoices_customer]') AND parent_object_id = OBJECT_ID(N'[commercial].[invoices]'))
ALTER TABLE [commercial].[invoices]  WITH CHECK ADD  CONSTRAINT [FK_invoices_customer] FOREIGN KEY([customer_id])
REFERENCES [engineering].[customers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_invoices_customer]') AND parent_object_id = OBJECT_ID(N'[commercial].[invoices]'))
ALTER TABLE [commercial].[invoices] CHECK CONSTRAINT [FK_invoices_customer]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_invoices_delivery]') AND parent_object_id = OBJECT_ID(N'[commercial].[invoices]'))
ALTER TABLE [commercial].[invoices]  WITH CHECK ADD  CONSTRAINT [FK_invoices_delivery] FOREIGN KEY([delivery_note_id])
REFERENCES [commercial].[delivery_notes] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_invoices_delivery]') AND parent_object_id = OBJECT_ID(N'[commercial].[invoices]'))
ALTER TABLE [commercial].[invoices] CHECK CONSTRAINT [FK_invoices_delivery]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_invoices_order]') AND parent_object_id = OBJECT_ID(N'[commercial].[invoices]'))
ALTER TABLE [commercial].[invoices]  WITH CHECK ADD  CONSTRAINT [FK_invoices_order] FOREIGN KEY([order_id])
REFERENCES [commercial].[client_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_invoices_order]') AND parent_object_id = OBJECT_ID(N'[commercial].[invoices]'))
ALTER TABLE [commercial].[invoices] CHECK CONSTRAINT [FK_invoices_order]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_invoices_subtotal_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[invoices]'))
ALTER TABLE [commercial].[invoices]  WITH CHECK ADD  CONSTRAINT [CHK_commercial_invoices_subtotal_eur_nn] CHECK  (([subtotal_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_invoices_subtotal_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[invoices]'))
ALTER TABLE [commercial].[invoices] CHECK CONSTRAINT [CHK_commercial_invoices_subtotal_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_invoices_tax_amount_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[invoices]'))
ALTER TABLE [commercial].[invoices]  WITH CHECK ADD  CONSTRAINT [CHK_commercial_invoices_tax_amount_eur_nn] CHECK  (([tax_amount_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_invoices_tax_amount_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[invoices]'))
ALTER TABLE [commercial].[invoices] CHECK CONSTRAINT [CHK_commercial_invoices_tax_amount_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_invoices_total_amount_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[invoices]'))
ALTER TABLE [commercial].[invoices]  WITH CHECK ADD  CONSTRAINT [CHK_commercial_invoices_total_amount_eur_nn] CHECK  (([total_amount_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_invoices_total_amount_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[invoices]'))
ALTER TABLE [commercial].[invoices] CHECK CONSTRAINT [CHK_commercial_invoices_total_amount_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_invoices_total_with_tax_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[invoices]'))
ALTER TABLE [commercial].[invoices]  WITH CHECK ADD  CONSTRAINT [CHK_commercial_invoices_total_with_tax_eur_nn] CHECK  (([total_with_tax_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_invoices_total_with_tax_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[invoices]'))
ALTER TABLE [commercial].[invoices] CHECK CONSTRAINT [CHK_commercial_invoices_total_with_tax_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK__invoices__invoic__3771D300]') AND parent_object_id = OBJECT_ID(N'[commercial].[invoices]'))
ALTER TABLE [commercial].[invoices]  WITH CHECK ADD CHECK  (([invoice_type]='afilado' OR [invoice_type]='recambio' OR [invoice_type]='troquel' OR [invoice_type]='pieza'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK__invoices__quanti__3865F739]') AND parent_object_id = OBJECT_ID(N'[commercial].[invoices]'))
ALTER TABLE [commercial].[invoices]  WITH CHECK ADD CHECK  (([quantity]>(0)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK__invoices__status__3B4263E4]') AND parent_object_id = OBJECT_ID(N'[commercial].[invoices]'))
ALTER TABLE [commercial].[invoices]  WITH CHECK ADD CHECK  (([status]='anulada' OR [status]='impagada' OR [status]='cobrada' OR [status]='enviada' OR [status]='borrador'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_inv_due_after_creation]') AND parent_object_id = OBJECT_ID(N'[commercial].[invoices]'))
ALTER TABLE [commercial].[invoices]  WITH CHECK ADD  CONSTRAINT [CK_inv_due_after_creation] CHECK  (([payment_due_date] IS NULL OR [payment_due_date]>=CONVERT([date],[created_at])))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_inv_due_after_creation]') AND parent_object_id = OBJECT_ID(N'[commercial].[invoices]'))
ALTER TABLE [commercial].[invoices] CHECK CONSTRAINT [CK_inv_due_after_creation]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_inv_paid_amount_non_negative]') AND parent_object_id = OBJECT_ID(N'[commercial].[invoices]'))
ALTER TABLE [commercial].[invoices]  WITH CHECK ADD  CONSTRAINT [CK_inv_paid_amount_non_negative] CHECK  (([paid_amount_eur] IS NULL OR [paid_amount_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_inv_paid_amount_non_negative]') AND parent_object_id = OBJECT_ID(N'[commercial].[invoices]'))
ALTER TABLE [commercial].[invoices] CHECK CONSTRAINT [CK_inv_paid_amount_non_negative]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_inv_paid_consistency]') AND parent_object_id = OBJECT_ID(N'[commercial].[invoices]'))
ALTER TABLE [commercial].[invoices]  WITH CHECK ADD  CONSTRAINT [CK_inv_paid_consistency] CHECK  (([payment_status]<>'cobrada' OR [paid_amount_eur] IS NOT NULL AND [paid_amount_eur]>(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_inv_paid_consistency]') AND parent_object_id = OBJECT_ID(N'[commercial].[invoices]'))
ALTER TABLE [commercial].[invoices] CHECK CONSTRAINT [CK_inv_paid_consistency]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_inv_payment_due_days_positive]') AND parent_object_id = OBJECT_ID(N'[commercial].[invoices]'))
ALTER TABLE [commercial].[invoices]  WITH CHECK ADD  CONSTRAINT [CK_inv_payment_due_days_positive] CHECK  (([payment_due_days] IS NULL OR [payment_due_days]>(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_inv_payment_due_days_positive]') AND parent_object_id = OBJECT_ID(N'[commercial].[invoices]'))
ALTER TABLE [commercial].[invoices] CHECK CONSTRAINT [CK_inv_payment_due_days_positive]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_inv_payment_status]') AND parent_object_id = OBJECT_ID(N'[commercial].[invoices]'))
ALTER TABLE [commercial].[invoices]  WITH CHECK ADD  CONSTRAINT [CK_inv_payment_status] CHECK  (([payment_status]='reclamada' OR [payment_status]='impagada' OR [payment_status]='cobrada' OR [payment_status]='parcial' OR [payment_status]='pendiente'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_inv_payment_status]') AND parent_object_id = OBJECT_ID(N'[commercial].[invoices]'))
ALTER TABLE [commercial].[invoices] CHECK CONSTRAINT [CK_inv_payment_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_inv_reminder_count_non_negative]') AND parent_object_id = OBJECT_ID(N'[commercial].[invoices]'))
ALTER TABLE [commercial].[invoices]  WITH CHECK ADD  CONSTRAINT [CK_inv_reminder_count_non_negative] CHECK  (([reminder_count] IS NULL OR [reminder_count]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_inv_reminder_count_non_negative]') AND parent_object_id = OBJECT_ID(N'[commercial].[invoices]'))
ALTER TABLE [commercial].[invoices] CHECK CONSTRAINT [CK_inv_reminder_count_non_negative]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_inv_tax_rate_range]') AND parent_object_id = OBJECT_ID(N'[commercial].[invoices]'))
ALTER TABLE [commercial].[invoices]  WITH CHECK ADD  CONSTRAINT [CK_inv_tax_rate_range] CHECK  (([tax_rate]>=(0) AND [tax_rate]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_inv_tax_rate_range]') AND parent_object_id = OBJECT_ID(N'[commercial].[invoices]'))
ALTER TABLE [commercial].[invoices] CHECK CONSTRAINT [CK_inv_tax_rate_range]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_invoices_payment_due_days_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[invoices]'))
ALTER TABLE [commercial].[invoices]  WITH CHECK ADD  CONSTRAINT [CK_invoices_payment_due_days_nonneg] CHECK  (([payment_due_days] IS NULL OR [payment_due_days]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_invoices_payment_due_days_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[invoices]'))
ALTER TABLE [commercial].[invoices] CHECK CONSTRAINT [CK_invoices_payment_due_days_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_invoices_quantity_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[invoices]'))
ALTER TABLE [commercial].[invoices]  WITH CHECK ADD  CONSTRAINT [CK_invoices_quantity_nonneg] CHECK  (([quantity] IS NULL OR [quantity]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_invoices_quantity_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[invoices]'))
ALTER TABLE [commercial].[invoices] CHECK CONSTRAINT [CK_invoices_quantity_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_invoices_tax_rate_pct_pct]') AND parent_object_id = OBJECT_ID(N'[commercial].[invoices]'))
ALTER TABLE [commercial].[invoices]  WITH CHECK ADD  CONSTRAINT [CK_invoices_tax_rate_pct_pct] CHECK  (([tax_rate_pct] IS NULL OR [tax_rate_pct]>=(0) AND [tax_rate_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_invoices_tax_rate_pct_pct]') AND parent_object_id = OBJECT_ID(N'[commercial].[invoices]'))
ALTER TABLE [commercial].[invoices] CHECK CONSTRAINT [CK_invoices_tax_rate_pct_pct]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_invoices_unit_price]') AND parent_object_id = OBJECT_ID(N'[commercial].[invoices]'))
ALTER TABLE [commercial].[invoices]  WITH CHECK ADD  CONSTRAINT [CK_invoices_unit_price] CHECK  (([unit_price_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_invoices_unit_price]') AND parent_object_id = OBJECT_ID(N'[commercial].[invoices]'))
ALTER TABLE [commercial].[invoices] CHECK CONSTRAINT [CK_invoices_unit_price]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[TR_inv_status_machine]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[TR_inv_status_machine]
ON [commercial].[invoices]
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
                (d.status = ''borrador'' AND i.status IN (''enviada'', ''anulada''))
                OR (d.status = ''enviada'' AND i.status IN (''cobrada'', ''impagada'', ''anulada''))
                OR (d.status = ''impagada'' AND i.status IN (''cobrada'', ''anulada''))
            )
        )
        BEGIN
            RAISERROR(''Invalid invoice status transition. Valid: borrador->enviada->cobrada/impagada.'', 16, 1);
            ROLLBACK;
            RETURN;
        END;
    END;
END;
' 
GO
ALTER TABLE [commercial].[invoices] ENABLE TRIGGER [TR_inv_status_machine]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[tr_invoices_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[tr_invoices_audit] ON [commercial].[invoices] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''invoices'', @op, SYSTEM_USER, ''commercial'';
END' 
GO
ALTER TABLE [commercial].[invoices] ENABLE TRIGGER [tr_invoices_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[TR_invoices_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[TR_invoices_modified_at] ON [commercial].[invoices] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [commercial].[invoices] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [commercial].[invoices] ENABLE TRIGGER [TR_invoices_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[trg_audit_commercial_invoices]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_commercial_invoices] ON [commercial].[invoices]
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
                ''commercial.invoices'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [commercial].[invoices] ENABLE TRIGGER [trg_audit_commercial_invoices]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[opportunities]') AND type in (N'U'))
BEGIN
CREATE TABLE [commercial].[opportunities](
	[id] [uniqueidentifier] NOT NULL,
	[opportunity_code] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[customer_id] [uniqueidentifier] NOT NULL,
	[contact_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[contact_email] [varchar](200) COLLATE Modern_Spanish_CI_AS MASKED WITH (FUNCTION = 'email()') NULL,
	[contact_phone] [varchar](50) COLLATE Modern_Spanish_CI_AS MASKED WITH (FUNCTION = 'partial(2, "****", 2)') NULL,
	[title] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[source] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[product_reference] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[attached_drawing_path] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[estimated_annual_volume] [int] NULL,
	[estimated_value_eur] [decimal](12, 2) NULL,
	[assigned_to] [uniqueidentifier] NULL,
	[lost_reason] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [PK_opportunities] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[opportunities]') AND name = N'idx_FK_opportunities_assigned')
CREATE NONCLUSTERED INDEX [idx_FK_opportunities_assigned] ON [commercial].[opportunities]
(
	[assigned_to] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[opportunities]') AND name = N'IX_opportunities_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_opportunities_company_id_fk] ON [commercial].[opportunities]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[opportunities]') AND name = N'IX_opportunities_customer')
CREATE NONCLUSTERED INDEX [IX_opportunities_customer] ON [commercial].[opportunities]
(
	[customer_id] ASC,
	[status] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[opportunities]') AND name = N'IX_opportunities_status')
CREATE NONCLUSTERED INDEX [IX_opportunities_status] ON [commercial].[opportunities]
(
	[status] ASC,
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[opportunities]') AND name = N'UX_opportunities_code')
CREATE UNIQUE NONCLUSTERED INDEX [UX_opportunities_code] ON [commercial].[opportunities]
(
	[opportunity_code] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__opportunitie__id__7C510D32]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[opportunities] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__opportuni__oppor__7E3955A4]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[opportunities] ADD  DEFAULT ('OPP-'+right('000000'+CONVERT([varchar],NEXT VALUE FOR [commercial].[seq_opportunity_code]),(6))) FOR [opportunity_code]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__opportuni__sourc__7F2D79DD]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[opportunities] ADD  DEFAULT ('incoming') FOR [source]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__opportuni__statu__0115C24F]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[opportunities] ADD  DEFAULT ('nueva') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__opportuni__creat__02FE0AC1]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[opportunities] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__opportuni__modif__03F22EFA]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[opportunities] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__opportuni__is_ac__04E65333]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[opportunities] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__opportuni__is_de__0CDFA812]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[opportunities] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_commercial_opportunities_company]') AND parent_object_id = OBJECT_ID(N'[commercial].[opportunities]'))
ALTER TABLE [commercial].[opportunities]  WITH CHECK ADD  CONSTRAINT [FK_commercial_opportunities_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_commercial_opportunities_company]') AND parent_object_id = OBJECT_ID(N'[commercial].[opportunities]'))
ALTER TABLE [commercial].[opportunities] CHECK CONSTRAINT [FK_commercial_opportunities_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_opportunities_assigned]') AND parent_object_id = OBJECT_ID(N'[commercial].[opportunities]'))
ALTER TABLE [commercial].[opportunities]  WITH CHECK ADD  CONSTRAINT [FK_opportunities_assigned] FOREIGN KEY([assigned_to])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_opportunities_assigned]') AND parent_object_id = OBJECT_ID(N'[commercial].[opportunities]'))
ALTER TABLE [commercial].[opportunities] CHECK CONSTRAINT [FK_opportunities_assigned]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_opportunities_customer]') AND parent_object_id = OBJECT_ID(N'[commercial].[opportunities]'))
ALTER TABLE [commercial].[opportunities]  WITH CHECK ADD  CONSTRAINT [FK_opportunities_customer] FOREIGN KEY([customer_id])
REFERENCES [engineering].[customers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_opportunities_customer]') AND parent_object_id = OBJECT_ID(N'[commercial].[opportunities]'))
ALTER TABLE [commercial].[opportunities] CHECK CONSTRAINT [FK_opportunities_customer]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK__opportuni__sourc__00219E16]') AND parent_object_id = OBJECT_ID(N'[commercial].[opportunities]'))
ALTER TABLE [commercial].[opportunities]  WITH CHECK ADD CHECK  (([source]='tender' OR [source]='repeat' OR [source]='referral' OR [source]='incoming'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK__opportuni__statu__0209E688]') AND parent_object_id = OBJECT_ID(N'[commercial].[opportunities]'))
ALTER TABLE [commercial].[opportunities]  WITH CHECK ADD CHECK  (([status]='perdida' OR [status]='adjudicada' OR [status]='negociacion' OR [status]='ofertada' OR [status]='en_estudio' OR [status]='nueva'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_opportunities_estimated_value_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[opportunities]'))
ALTER TABLE [commercial].[opportunities]  WITH CHECK ADD  CONSTRAINT [CK_opportunities_estimated_value_eur_nonneg] CHECK  (([estimated_value_eur] IS NULL OR [estimated_value_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_opportunities_estimated_value_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[opportunities]'))
ALTER TABLE [commercial].[opportunities] CHECK CONSTRAINT [CK_opportunities_estimated_value_eur_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[tr_opportunities_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[tr_opportunities_audit] ON [commercial].[opportunities]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''opportunities'', @id, @op, SYSTEM_USER, N''commercial'')
        END' 
GO
ALTER TABLE [commercial].[opportunities] ENABLE TRIGGER [tr_opportunities_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[TR_opportunities_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[TR_opportunities_modified_at] ON [commercial].[opportunities] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [commercial].[opportunities] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [commercial].[opportunities] ENABLE TRIGGER [TR_opportunities_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[trg_audit_commercial_opportunities]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_commercial_opportunities] ON [commercial].[opportunities]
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
                ''commercial.opportunities'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [commercial].[opportunities] ENABLE TRIGGER [trg_audit_commercial_opportunities]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[orders]') AND type in (N'U'))
BEGIN
CREATE TABLE [commercial].[orders](
	[id] [uniqueidentifier] NOT NULL,
	[order_number] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[quotation_id] [uniqueidentifier] NULL,
	[customer_id] [uniqueidentifier] NULL,
	[customer_po_number] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[product_id] [uniqueidentifier] NULL,
	[die_id] [uniqueidentifier] NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[order_value_eur] [decimal](12, 4) NOT NULL,
	[currency_code] [char](3) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[payment_terms] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[order_date] [date] NOT NULL,
	[requested_delivery] [date] NULL,
	[confirmed_delivery] [date] NULL,
	[actual_delivery] [date] NULL,
	[sales_rep_id] [uniqueidentifier] NULL,
	[project_manager_id] [uniqueidentifier] NULL,
	[notes] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [uniqueidentifier] NOT NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[modified_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_orders] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_order_number] UNIQUE NONCLUSTERED 
(
	[order_number] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[orders]') AND name = N'ix_ord_customer')
CREATE NONCLUSTERED INDEX [ix_ord_customer] ON [commercial].[orders]
(
	[customer_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[orders]') AND name = N'ix_ord_date')
CREATE NONCLUSTERED INDEX [ix_ord_date] ON [commercial].[orders]
(
	[order_date] DESC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[orders]') AND name = N'ix_ord_quotation')
CREATE NONCLUSTERED INDEX [ix_ord_quotation] ON [commercial].[orders]
(
	[quotation_id] ASC
)
WHERE ([quotation_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[orders]') AND name = N'ix_ord_status')
CREATE NONCLUSTERED INDEX [ix_ord_status] ON [commercial].[orders]
(
	[status] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[orders]') AND name = N'IX_orders_company_id')
CREATE NONCLUSTERED INDEX [IX_orders_company_id] ON [commercial].[orders]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[orders]') AND name = N'IX_orders_created_by')
CREATE NONCLUSTERED INDEX [IX_orders_created_by] ON [commercial].[orders]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[orders]') AND name = N'IX_orders_die_id')
CREATE NONCLUSTERED INDEX [IX_orders_die_id] ON [commercial].[orders]
(
	[die_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[orders]') AND name = N'IX_orders_product_id')
CREATE NONCLUSTERED INDEX [IX_orders_product_id] ON [commercial].[orders]
(
	[product_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[orders]') AND name = N'IX_orders_project_manager_id')
CREATE NONCLUSTERED INDEX [IX_orders_project_manager_id] ON [commercial].[orders]
(
	[project_manager_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[orders]') AND name = N'IX_orders_sales_rep_id')
CREATE NONCLUSTERED INDEX [IX_orders_sales_rep_id] ON [commercial].[orders]
(
	[sales_rep_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__orders__id__715DB21C]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[orders] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__orders__status__7251D655]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[orders] ADD  DEFAULT ('confirmado') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__orders__currency__7345FA8E]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[orders] ADD  DEFAULT ('EUR') FOR [currency_code]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__orders__order_da__743A1EC7]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[orders] ADD  DEFAULT (CONVERT([date],sysdatetime())) FOR [order_date]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__orders__created___752E4300]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[orders] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__orders__modified__76226739]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[orders] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__orders__is_activ__77168B72]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[orders] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__orders__is_demo___0DD3CC4B]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[orders] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_commercial_orders_company]') AND parent_object_id = OBJECT_ID(N'[commercial].[orders]'))
ALTER TABLE [commercial].[orders]  WITH CHECK ADD  CONSTRAINT [FK_commercial_orders_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_commercial_orders_company]') AND parent_object_id = OBJECT_ID(N'[commercial].[orders]'))
ALTER TABLE [commercial].[orders] CHECK CONSTRAINT [FK_commercial_orders_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_ord_created]') AND parent_object_id = OBJECT_ID(N'[commercial].[orders]'))
ALTER TABLE [commercial].[orders]  WITH CHECK ADD  CONSTRAINT [fk_ord_created] FOREIGN KEY([created_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_ord_created]') AND parent_object_id = OBJECT_ID(N'[commercial].[orders]'))
ALTER TABLE [commercial].[orders] CHECK CONSTRAINT [fk_ord_created]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_ord_customer]') AND parent_object_id = OBJECT_ID(N'[commercial].[orders]'))
ALTER TABLE [commercial].[orders]  WITH CHECK ADD  CONSTRAINT [fk_ord_customer] FOREIGN KEY([customer_id])
REFERENCES [engineering].[customers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_ord_customer]') AND parent_object_id = OBJECT_ID(N'[commercial].[orders]'))
ALTER TABLE [commercial].[orders] CHECK CONSTRAINT [fk_ord_customer]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_ord_die]') AND parent_object_id = OBJECT_ID(N'[commercial].[orders]'))
ALTER TABLE [commercial].[orders]  WITH CHECK ADD  CONSTRAINT [fk_ord_die] FOREIGN KEY([die_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_ord_die]') AND parent_object_id = OBJECT_ID(N'[commercial].[orders]'))
ALTER TABLE [commercial].[orders] CHECK CONSTRAINT [fk_ord_die]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_ord_pm]') AND parent_object_id = OBJECT_ID(N'[commercial].[orders]'))
ALTER TABLE [commercial].[orders]  WITH CHECK ADD  CONSTRAINT [fk_ord_pm] FOREIGN KEY([project_manager_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_ord_pm]') AND parent_object_id = OBJECT_ID(N'[commercial].[orders]'))
ALTER TABLE [commercial].[orders] CHECK CONSTRAINT [fk_ord_pm]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_ord_product]') AND parent_object_id = OBJECT_ID(N'[commercial].[orders]'))
ALTER TABLE [commercial].[orders]  WITH CHECK ADD  CONSTRAINT [fk_ord_product] FOREIGN KEY([product_id])
REFERENCES [engineering].[products] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_ord_product]') AND parent_object_id = OBJECT_ID(N'[commercial].[orders]'))
ALTER TABLE [commercial].[orders] CHECK CONSTRAINT [fk_ord_product]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_ord_quotation]') AND parent_object_id = OBJECT_ID(N'[commercial].[orders]'))
ALTER TABLE [commercial].[orders]  WITH CHECK ADD  CONSTRAINT [fk_ord_quotation] FOREIGN KEY([quotation_id])
REFERENCES [commercial].[quotations] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_ord_quotation]') AND parent_object_id = OBJECT_ID(N'[commercial].[orders]'))
ALTER TABLE [commercial].[orders] CHECK CONSTRAINT [fk_ord_quotation]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_ord_sales]') AND parent_object_id = OBJECT_ID(N'[commercial].[orders]'))
ALTER TABLE [commercial].[orders]  WITH CHECK ADD  CONSTRAINT [fk_ord_sales] FOREIGN KEY([sales_rep_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_ord_sales]') AND parent_object_id = OBJECT_ID(N'[commercial].[orders]'))
ALTER TABLE [commercial].[orders] CHECK CONSTRAINT [fk_ord_sales]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_ord_currency_valid]') AND parent_object_id = OBJECT_ID(N'[commercial].[orders]'))
ALTER TABLE [commercial].[orders]  WITH CHECK ADD  CONSTRAINT [CK_ord_currency_valid] CHECK  (([currency_code]='CHF' OR [currency_code]='GBP' OR [currency_code]='USD' OR [currency_code]='EUR'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_ord_currency_valid]') AND parent_object_id = OBJECT_ID(N'[commercial].[orders]'))
ALTER TABLE [commercial].[orders] CHECK CONSTRAINT [CK_ord_currency_valid]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_ord_delivery_after_order]') AND parent_object_id = OBJECT_ID(N'[commercial].[orders]'))
ALTER TABLE [commercial].[orders]  WITH CHECK ADD  CONSTRAINT [CK_ord_delivery_after_order] CHECK  (([requested_delivery] IS NULL OR [requested_delivery]>=[order_date]))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_ord_delivery_after_order]') AND parent_object_id = OBJECT_ID(N'[commercial].[orders]'))
ALTER TABLE [commercial].[orders] CHECK CONSTRAINT [CK_ord_delivery_after_order]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[ck_ord_status]') AND parent_object_id = OBJECT_ID(N'[commercial].[orders]'))
ALTER TABLE [commercial].[orders]  WITH CHECK ADD  CONSTRAINT [ck_ord_status] CHECK  (([status]='cancelado' OR [status]='cerrado' OR [status]='facturado' OR [status]='entregado' OR [status]='en_pruebas' OR [status]='en_fabricacion' OR [status]='en_diseno' OR [status]='confirmado'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[ck_ord_status]') AND parent_object_id = OBJECT_ID(N'[commercial].[orders]'))
ALTER TABLE [commercial].[orders] CHECK CONSTRAINT [ck_ord_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_ord_value_positive]') AND parent_object_id = OBJECT_ID(N'[commercial].[orders]'))
ALTER TABLE [commercial].[orders]  WITH CHECK ADD  CONSTRAINT [CK_ord_value_positive] CHECK  (([order_value_eur]>(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_ord_value_positive]') AND parent_object_id = OBJECT_ID(N'[commercial].[orders]'))
ALTER TABLE [commercial].[orders] CHECK CONSTRAINT [CK_ord_value_positive]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_orders_order_value_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[orders]'))
ALTER TABLE [commercial].[orders]  WITH CHECK ADD  CONSTRAINT [CK_orders_order_value_eur_nonneg] CHECK  (([order_value_eur] IS NULL OR [order_value_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_orders_order_value_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[orders]'))
ALTER TABLE [commercial].[orders] CHECK CONSTRAINT [CK_orders_order_value_eur_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[TR_ord_status_machine]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[TR_ord_status_machine]
ON [commercial].[orders]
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
                (d.status = ''confirmado'' AND i.status IN (''en_diseno'', ''en_fabricacion'', ''cancelado''))
                OR (d.status = ''en_diseno'' AND i.status IN (''en_fabricacion'', ''cancelado''))
                OR (d.status = ''en_fabricacion'' AND i.status IN (''en_pruebas'', ''entregado'', ''cancelado''))
                OR (d.status = ''en_pruebas'' AND i.status IN (''entregado'', ''en_fabricacion'', ''cancelado''))
                OR (d.status = ''entregado'' AND i.status IN (''facturado'', ''cerrado''))
                OR (d.status = ''facturado'' AND i.status = ''cerrado'')
            )
        )
        BEGIN
            RAISERROR(''Invalid order status transition.'', 16, 1);
            ROLLBACK;
            RETURN;
        END;
    END;
END;
' 
GO
ALTER TABLE [commercial].[orders] ENABLE TRIGGER [TR_ord_status_machine]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[tr_orders_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[tr_orders_audit] ON [commercial].[orders]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''orders'', @id, @op, SYSTEM_USER, N''commercial'')
        END' 
GO
ALTER TABLE [commercial].[orders] ENABLE TRIGGER [tr_orders_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[TR_orders_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[TR_orders_modified_at] ON [commercial].[orders] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [commercial].[orders] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [commercial].[orders] ENABLE TRIGGER [TR_orders_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[trg_audit_commercial_orders]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_commercial_orders] ON [commercial].[orders]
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
                ''commercial.orders'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [commercial].[orders] ENABLE TRIGGER [trg_audit_commercial_orders]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[payment_entries]') AND type in (N'U'))
BEGIN
CREATE TABLE [commercial].[payment_entries](
	[id] [uniqueidentifier] NOT NULL,
	[invoice_id] [uniqueidentifier] NOT NULL,
	[amount_eur] [decimal](12, 2) NOT NULL,
	[payment_date] [date] NOT NULL,
	[payment_method] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[reference] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[registered_by] [uniqueidentifier] NULL,
	[created_at] [datetime2](3) NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NULL,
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
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[payment_entries]') AND name = N'IX_payment_entries_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_payment_entries_company_id_fk] ON [commercial].[payment_entries]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[payment_entries]') AND name = N'IX_pe_date')
CREATE NONCLUSTERED INDEX [IX_pe_date] ON [commercial].[payment_entries]
(
	[payment_date] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[payment_entries]') AND name = N'IX_pe_invoice')
CREATE NONCLUSTERED INDEX [IX_pe_invoice] ON [commercial].[payment_entries]
(
	[invoice_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__payment_entr__id__686A1016]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[payment_entries] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__payment_e__payme__6A525888]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[payment_entries] ADD  DEFAULT ('transferencia') FOR [payment_method]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__payment_e__creat__6C3AA0FA]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[payment_entries] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__payment_e__modif__3437D5A7]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[payment_entries] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__payment_e__is_de__0EC7F084]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[payment_entries] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_payment_entries_company_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[payment_entries]'))
ALTER TABLE [commercial].[payment_entries]  WITH CHECK ADD  CONSTRAINT [FK_payment_entries_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_payment_entries_company_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[payment_entries]'))
ALTER TABLE [commercial].[payment_entries] CHECK CONSTRAINT [FK_payment_entries_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_payment_entries_invoice_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[payment_entries]'))
ALTER TABLE [commercial].[payment_entries]  WITH CHECK ADD  CONSTRAINT [FK_payment_entries_invoice_id] FOREIGN KEY([invoice_id])
REFERENCES [commercial].[invoices] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_payment_entries_invoice_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[payment_entries]'))
ALTER TABLE [commercial].[payment_entries] CHECK CONSTRAINT [FK_payment_entries_invoice_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_com_pay_amount_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[payment_entries]'))
ALTER TABLE [commercial].[payment_entries]  WITH CHECK ADD  CONSTRAINT [CK_com_pay_amount_nonneg] CHECK  (([amount_eur] IS NULL OR [amount_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_com_pay_amount_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[payment_entries]'))
ALTER TABLE [commercial].[payment_entries] CHECK CONSTRAINT [CK_com_pay_amount_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_pe_amount]') AND parent_object_id = OBJECT_ID(N'[commercial].[payment_entries]'))
ALTER TABLE [commercial].[payment_entries]  WITH CHECK ADD  CONSTRAINT [CK_pe_amount] CHECK  (([amount_eur]>(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_pe_amount]') AND parent_object_id = OBJECT_ID(N'[commercial].[payment_entries]'))
ALTER TABLE [commercial].[payment_entries] CHECK CONSTRAINT [CK_pe_amount]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_pe_method]') AND parent_object_id = OBJECT_ID(N'[commercial].[payment_entries]'))
ALTER TABLE [commercial].[payment_entries]  WITH CHECK ADD  CONSTRAINT [CK_pe_method] CHECK  (([payment_method]='compensacion' OR [payment_method]='efectivo' OR [payment_method]='pagare' OR [payment_method]='cheque' OR [payment_method]='transferencia'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_pe_method]') AND parent_object_id = OBJECT_ID(N'[commercial].[payment_entries]'))
ALTER TABLE [commercial].[payment_entries] CHECK CONSTRAINT [CK_pe_method]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[tr_payment_entries_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[tr_payment_entries_audit] ON [commercial].[payment_entries]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''payment_entries'', @id, @op, SYSTEM_USER, N''commercial'')
        END' 
GO
ALTER TABLE [commercial].[payment_entries] ENABLE TRIGGER [tr_payment_entries_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[TR_payment_entries_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[TR_payment_entries_modified_at] ON [commercial].[payment_entries] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [commercial].[payment_entries] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [commercial].[payment_entries] ENABLE TRIGGER [TR_payment_entries_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[trg_audit_commercial_payment_entries]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_commercial_payment_entries] ON [commercial].[payment_entries]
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
                ''commercial.payment_entries'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [commercial].[payment_entries] ENABLE TRIGGER [trg_audit_commercial_payment_entries]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[piece_cost_breakdown]') AND type in (N'U'))
BEGIN
CREATE TABLE [commercial].[piece_cost_breakdown](
	[id] [uniqueidentifier] NOT NULL,
	[quotation_id] [uniqueidentifier] NOT NULL,
	[project_id] [uniqueidentifier] NULL,
	[cost_element] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[cost_per_piece_eur] [decimal](10, 6) NOT NULL,
	[annual_volume] [int] NULL,
	[annual_cost_eur]  AS ([cost_per_piece_eur]*[annual_volume]) PERSISTED,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_piece_cost_breakdown] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[piece_cost_breakdown]') AND name = N'idx_FK_pcb_quotation')
CREATE NONCLUSTERED INDEX [idx_FK_pcb_quotation] ON [commercial].[piece_cost_breakdown]
(
	[quotation_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[piece_cost_breakdown]') AND name = N'IX_piece_cost_breakdown_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_piece_cost_breakdown_company_id_fk] ON [commercial].[piece_cost_breakdown]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[piece_cost_breakdown]') AND name = N'IX_piece_cost_breakdown_project_id_fk')
CREATE NONCLUSTERED INDEX [IX_piece_cost_breakdown_project_id_fk] ON [commercial].[piece_cost_breakdown]
(
	[project_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__piece_cost_b__id__4BB7F778]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[piece_cost_breakdown] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__piece_cos__creat__4CAC1BB1]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[piece_cost_breakdown] ADD  DEFAULT (getutcdate()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__piece_cos__modif__477FB445]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[piece_cost_breakdown] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__piece_cos__is_de__0FBC14BD]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[piece_cost_breakdown] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_pcb_quotation]') AND parent_object_id = OBJECT_ID(N'[commercial].[piece_cost_breakdown]'))
ALTER TABLE [commercial].[piece_cost_breakdown]  WITH CHECK ADD  CONSTRAINT [fk_pcb_quotation] FOREIGN KEY([quotation_id])
REFERENCES [commercial].[quotations] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_pcb_quotation]') AND parent_object_id = OBJECT_ID(N'[commercial].[piece_cost_breakdown]'))
ALTER TABLE [commercial].[piece_cost_breakdown] CHECK CONSTRAINT [fk_pcb_quotation]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_piece_cost_breakdown_company_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[piece_cost_breakdown]'))
ALTER TABLE [commercial].[piece_cost_breakdown]  WITH CHECK ADD  CONSTRAINT [FK_piece_cost_breakdown_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_piece_cost_breakdown_company_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[piece_cost_breakdown]'))
ALTER TABLE [commercial].[piece_cost_breakdown] CHECK CONSTRAINT [FK_piece_cost_breakdown_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_piece_cost_breakdown_project_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[piece_cost_breakdown]'))
ALTER TABLE [commercial].[piece_cost_breakdown]  WITH CHECK ADD  CONSTRAINT [FK_piece_cost_breakdown_project_id] FOREIGN KEY([project_id])
REFERENCES [engineering].[design_projects] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_piece_cost_breakdown_project_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[piece_cost_breakdown]'))
ALTER TABLE [commercial].[piece_cost_breakdown] CHECK CONSTRAINT [FK_piece_cost_breakdown_project_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_piece_cost_breakdown_annual_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[piece_cost_breakdown]'))
ALTER TABLE [commercial].[piece_cost_breakdown]  WITH CHECK ADD  CONSTRAINT [CHK_commercial_piece_cost_breakdown_annual_cost_eur_nn] CHECK  (([annual_cost_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_piece_cost_breakdown_annual_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[piece_cost_breakdown]'))
ALTER TABLE [commercial].[piece_cost_breakdown] CHECK CONSTRAINT [CHK_commercial_piece_cost_breakdown_annual_cost_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_piece_cost_breakdown_cost_per_piece_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[piece_cost_breakdown]'))
ALTER TABLE [commercial].[piece_cost_breakdown]  WITH CHECK ADD  CONSTRAINT [CHK_commercial_piece_cost_breakdown_cost_per_piece_eur_nn] CHECK  (([cost_per_piece_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_piece_cost_breakdown_cost_per_piece_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[piece_cost_breakdown]'))
ALTER TABLE [commercial].[piece_cost_breakdown] CHECK CONSTRAINT [CHK_commercial_piece_cost_breakdown_cost_per_piece_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[ck_pcb_element]') AND parent_object_id = OBJECT_ID(N'[commercial].[piece_cost_breakdown]'))
ALTER TABLE [commercial].[piece_cost_breakdown]  WITH CHECK ADD  CONSTRAINT [ck_pcb_element] CHECK  (([cost_element]='other' OR [cost_element]='scrap' OR [cost_element]='overhead' OR [cost_element]='quality' OR [cost_element]='logistics' OR [cost_element]='packaging' OR [cost_element]='maintenance' OR [cost_element]='tooling_amortization' OR [cost_element]='labor' OR [cost_element]='stamping' OR [cost_element]='material'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[ck_pcb_element]') AND parent_object_id = OBJECT_ID(N'[commercial].[piece_cost_breakdown]'))
ALTER TABLE [commercial].[piece_cost_breakdown] CHECK CONSTRAINT [ck_pcb_element]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[tr_piece_cost_breakdown_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[tr_piece_cost_breakdown_audit] ON [commercial].[piece_cost_breakdown]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''piece_cost_breakdown'', @id, @op, SYSTEM_USER, N''commercial'')
        END' 
GO
ALTER TABLE [commercial].[piece_cost_breakdown] ENABLE TRIGGER [tr_piece_cost_breakdown_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[TR_piece_cost_breakdown_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[TR_piece_cost_breakdown_modified_at] ON [commercial].[piece_cost_breakdown] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [commercial].[piece_cost_breakdown] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [commercial].[piece_cost_breakdown] ENABLE TRIGGER [TR_piece_cost_breakdown_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[trg_audit_commercial_piece_cost_breakdown]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_commercial_piece_cost_breakdown] ON [commercial].[piece_cost_breakdown]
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
                ''commercial.piece_cost_breakdown'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [commercial].[piece_cost_breakdown] ENABLE TRIGGER [trg_audit_commercial_piece_cost_breakdown]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[profitability_analysis]') AND type in (N'U'))
BEGIN
CREATE TABLE [commercial].[profitability_analysis](
	[id] [uniqueidentifier] NOT NULL,
	[order_id] [uniqueidentifier] NOT NULL,
	[of_id] [uniqueidentifier] NULL,
	[revenue_eur] [decimal](12, 2) NOT NULL,
	[cost_material_eur] [decimal](12, 2) NOT NULL,
	[cost_stamping_eur] [decimal](12, 2) NOT NULL,
	[cost_labor_eur] [decimal](12, 2) NOT NULL,
	[cost_tooling_eur] [decimal](12, 2) NOT NULL,
	[cost_subcontract_eur] [decimal](12, 2) NOT NULL,
	[cost_quality_eur] [decimal](12, 2) NOT NULL,
	[cost_total_eur]  AS ((((([cost_material_eur]+[cost_stamping_eur])+[cost_labor_eur])+[cost_tooling_eur])+[cost_subcontract_eur])+[cost_quality_eur]) PERSISTED,
	[margin_eur]  AS ([revenue_eur]-((((([cost_material_eur]+[cost_stamping_eur])+[cost_labor_eur])+[cost_tooling_eur])+[cost_subcontract_eur])+[cost_quality_eur])) PERSISTED,
	[margin_pct]  AS (case when [revenue_eur]>(0) then (([revenue_eur]-((((([cost_material_eur]+[cost_stamping_eur])+[cost_labor_eur])+[cost_tooling_eur])+[cost_subcontract_eur])+[cost_quality_eur]))/[revenue_eur])*(100.0) else (0) end),
	[calculated_at] [datetime2](7) NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [PK_profitability_analysis] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[profitability_analysis]') AND name = N'idx_FK_profitability_of')
CREATE NONCLUSTERED INDEX [idx_FK_profitability_of] ON [commercial].[profitability_analysis]
(
	[of_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[profitability_analysis]') AND name = N'IX_profitability_analysis_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_profitability_analysis_company_id_fk] ON [commercial].[profitability_analysis]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[profitability_analysis]') AND name = N'IX_profitability_order')
CREATE NONCLUSTERED INDEX [IX_profitability_order] ON [commercial].[profitability_analysis]
(
	[order_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__profitabilit__id__540E11AE]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[profitability_analysis] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__profitabi__reven__550235E7]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[profitability_analysis] ADD  DEFAULT ((0)) FOR [revenue_eur]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__profitabi__cost___55F65A20]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[profitability_analysis] ADD  DEFAULT ((0)) FOR [cost_material_eur]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__profitabi__cost___56EA7E59]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[profitability_analysis] ADD  DEFAULT ((0)) FOR [cost_stamping_eur]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__profitabi__cost___57DEA292]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[profitability_analysis] ADD  DEFAULT ((0)) FOR [cost_labor_eur]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__profitabi__cost___58D2C6CB]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[profitability_analysis] ADD  DEFAULT ((0)) FOR [cost_tooling_eur]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__profitabi__cost___59C6EB04]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[profitability_analysis] ADD  DEFAULT ((0)) FOR [cost_subcontract_eur]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__profitabi__cost___5ABB0F3D]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[profitability_analysis] ADD  DEFAULT ((0)) FOR [cost_quality_eur]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__profitabi__calcu__5BAF3376]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[profitability_analysis] ADD  DEFAULT (sysutcdatetime()) FOR [calculated_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__profitabi__creat__28B99F55]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[profitability_analysis] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__profitabi__modif__67EC83D7]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[profitability_analysis] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__profitabi__is_de__10B038F6]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[profitability_analysis] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_profitability_analysis_company_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[profitability_analysis]'))
ALTER TABLE [commercial].[profitability_analysis]  WITH CHECK ADD  CONSTRAINT [FK_profitability_analysis_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_profitability_analysis_company_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[profitability_analysis]'))
ALTER TABLE [commercial].[profitability_analysis] CHECK CONSTRAINT [FK_profitability_analysis_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_profitability_of]') AND parent_object_id = OBJECT_ID(N'[commercial].[profitability_analysis]'))
ALTER TABLE [commercial].[profitability_analysis]  WITH CHECK ADD  CONSTRAINT [FK_profitability_of] FOREIGN KEY([of_id])
REFERENCES [maintenance].[manufacturing_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_profitability_of]') AND parent_object_id = OBJECT_ID(N'[commercial].[profitability_analysis]'))
ALTER TABLE [commercial].[profitability_analysis] CHECK CONSTRAINT [FK_profitability_of]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_profitability_order]') AND parent_object_id = OBJECT_ID(N'[commercial].[profitability_analysis]'))
ALTER TABLE [commercial].[profitability_analysis]  WITH CHECK ADD  CONSTRAINT [FK_profitability_order] FOREIGN KEY([order_id])
REFERENCES [commercial].[client_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_profitability_order]') AND parent_object_id = OBJECT_ID(N'[commercial].[profitability_analysis]'))
ALTER TABLE [commercial].[profitability_analysis] CHECK CONSTRAINT [FK_profitability_order]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_profitability_analysis_cost_labor_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[profitability_analysis]'))
ALTER TABLE [commercial].[profitability_analysis]  WITH CHECK ADD  CONSTRAINT [CHK_commercial_profitability_analysis_cost_labor_eur_nn] CHECK  (([cost_labor_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_profitability_analysis_cost_labor_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[profitability_analysis]'))
ALTER TABLE [commercial].[profitability_analysis] CHECK CONSTRAINT [CHK_commercial_profitability_analysis_cost_labor_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_profitability_analysis_cost_material_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[profitability_analysis]'))
ALTER TABLE [commercial].[profitability_analysis]  WITH CHECK ADD  CONSTRAINT [CHK_commercial_profitability_analysis_cost_material_eur_nn] CHECK  (([cost_material_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_profitability_analysis_cost_material_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[profitability_analysis]'))
ALTER TABLE [commercial].[profitability_analysis] CHECK CONSTRAINT [CHK_commercial_profitability_analysis_cost_material_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_profitability_analysis_cost_quality_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[profitability_analysis]'))
ALTER TABLE [commercial].[profitability_analysis]  WITH CHECK ADD  CONSTRAINT [CHK_commercial_profitability_analysis_cost_quality_eur_nn] CHECK  (([cost_quality_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_profitability_analysis_cost_quality_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[profitability_analysis]'))
ALTER TABLE [commercial].[profitability_analysis] CHECK CONSTRAINT [CHK_commercial_profitability_analysis_cost_quality_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_profitability_analysis_cost_stamping_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[profitability_analysis]'))
ALTER TABLE [commercial].[profitability_analysis]  WITH CHECK ADD  CONSTRAINT [CHK_commercial_profitability_analysis_cost_stamping_eur_nn] CHECK  (([cost_stamping_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_profitability_analysis_cost_stamping_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[profitability_analysis]'))
ALTER TABLE [commercial].[profitability_analysis] CHECK CONSTRAINT [CHK_commercial_profitability_analysis_cost_stamping_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_profitability_analysis_cost_subcontract_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[profitability_analysis]'))
ALTER TABLE [commercial].[profitability_analysis]  WITH CHECK ADD  CONSTRAINT [CHK_commercial_profitability_analysis_cost_subcontract_eur_nn] CHECK  (([cost_subcontract_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_profitability_analysis_cost_subcontract_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[profitability_analysis]'))
ALTER TABLE [commercial].[profitability_analysis] CHECK CONSTRAINT [CHK_commercial_profitability_analysis_cost_subcontract_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_profitability_analysis_cost_tooling_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[profitability_analysis]'))
ALTER TABLE [commercial].[profitability_analysis]  WITH CHECK ADD  CONSTRAINT [CHK_commercial_profitability_analysis_cost_tooling_eur_nn] CHECK  (([cost_tooling_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_profitability_analysis_cost_tooling_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[profitability_analysis]'))
ALTER TABLE [commercial].[profitability_analysis] CHECK CONSTRAINT [CHK_commercial_profitability_analysis_cost_tooling_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_profitability_analysis_cost_total_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[profitability_analysis]'))
ALTER TABLE [commercial].[profitability_analysis]  WITH CHECK ADD  CONSTRAINT [CHK_commercial_profitability_analysis_cost_total_eur_nn] CHECK  (([cost_total_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_profitability_analysis_cost_total_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[profitability_analysis]'))
ALTER TABLE [commercial].[profitability_analysis] CHECK CONSTRAINT [CHK_commercial_profitability_analysis_cost_total_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_profitability_analysis_revenue_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[profitability_analysis]'))
ALTER TABLE [commercial].[profitability_analysis]  WITH CHECK ADD  CONSTRAINT [CK_profitability_analysis_revenue_eur_nonneg] CHECK  (([revenue_eur] IS NULL OR [revenue_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_profitability_analysis_revenue_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[profitability_analysis]'))
ALTER TABLE [commercial].[profitability_analysis] CHECK CONSTRAINT [CK_profitability_analysis_revenue_eur_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[tr_profitability_analysis_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[tr_profitability_analysis_audit] ON [commercial].[profitability_analysis]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''profitability_analysis'', @id, @op, SYSTEM_USER, N''commercial'')
        END' 
GO
ALTER TABLE [commercial].[profitability_analysis] ENABLE TRIGGER [tr_profitability_analysis_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[TR_profitability_analysis_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[TR_profitability_analysis_modified_at] ON [commercial].[profitability_analysis] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [commercial].[profitability_analysis] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [commercial].[profitability_analysis] ENABLE TRIGGER [TR_profitability_analysis_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[trg_audit_commercial_profitability_analysis]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_commercial_profitability_analysis] ON [commercial].[profitability_analysis]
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
                ''commercial.profitability_analysis'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [commercial].[profitability_analysis] ENABLE TRIGGER [trg_audit_commercial_profitability_analysis]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[project_milestones]') AND type in (N'U'))
BEGIN
CREATE TABLE [commercial].[project_milestones](
	[id] [uniqueidentifier] NOT NULL,
	[project_id] [uniqueidentifier] NOT NULL,
	[milestone_code] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[milestone_name] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[sequence_order] [int] NOT NULL,
	[planned_date] [date] NULL,
	[actual_date] [date] NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[responsible_id] [uniqueidentifier] NULL,
	[department_id] [uniqueidentifier] NULL,
	[auto_generated] [bit] NOT NULL,
	[completion_pct] [decimal](5, 2) NOT NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_project_milestones] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[project_milestones]') AND name = N'ix_milestones_project')
CREATE NONCLUSTERED INDEX [ix_milestones_project] ON [commercial].[project_milestones]
(
	[project_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[project_milestones]') AND name = N'IX_project_milestones_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_project_milestones_company_id_fk] ON [commercial].[project_milestones]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[project_milestones]') AND name = N'IX_project_milestones_department_id_fk')
CREATE NONCLUSTERED INDEX [IX_project_milestones_department_id_fk] ON [commercial].[project_milestones]
(
	[department_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[project_milestones]') AND name = N'IX_project_milestones_responsible_id_fk')
CREATE NONCLUSTERED INDEX [IX_project_milestones_responsible_id_fk] ON [commercial].[project_milestones]
(
	[responsible_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__project_mile__id__3A8D6B76]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[project_milestones] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__project_m__statu__3B818FAF]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[project_milestones] ADD  DEFAULT ('pending') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__project_m__auto___3C75B3E8]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[project_milestones] ADD  DEFAULT ((1)) FOR [auto_generated]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__project_m__compl__3D69D821]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[project_milestones] ADD  DEFAULT ((0)) FOR [completion_pct]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__project_m__creat__3E5DFC5A]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[project_milestones] ADD  DEFAULT (getutcdate()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__project_m__creat__5C5A0A43]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[project_milestones] ADD  DEFAULT (suser_sname()) FOR [created_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__project_m__modif__02D5843D]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[project_milestones] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__project_m__modif__5E4252B5]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[project_milestones] ADD  DEFAULT (suser_sname()) FOR [modified_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__project_m__is_de__11A45D2F]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[project_milestones] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_milestones_project]') AND parent_object_id = OBJECT_ID(N'[commercial].[project_milestones]'))
ALTER TABLE [commercial].[project_milestones]  WITH CHECK ADD  CONSTRAINT [fk_milestones_project] FOREIGN KEY([project_id])
REFERENCES [commercial].[projects] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_milestones_project]') AND parent_object_id = OBJECT_ID(N'[commercial].[project_milestones]'))
ALTER TABLE [commercial].[project_milestones] CHECK CONSTRAINT [fk_milestones_project]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_project_milestones_company_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[project_milestones]'))
ALTER TABLE [commercial].[project_milestones]  WITH CHECK ADD  CONSTRAINT [FK_project_milestones_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_project_milestones_company_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[project_milestones]'))
ALTER TABLE [commercial].[project_milestones] CHECK CONSTRAINT [FK_project_milestones_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_project_milestones_department_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[project_milestones]'))
ALTER TABLE [commercial].[project_milestones]  WITH CHECK ADD  CONSTRAINT [FK_project_milestones_department_id] FOREIGN KEY([department_id])
REFERENCES [box00_adn].[departments] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_project_milestones_department_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[project_milestones]'))
ALTER TABLE [commercial].[project_milestones] CHECK CONSTRAINT [FK_project_milestones_department_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_project_milestones_responsible_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[project_milestones]'))
ALTER TABLE [commercial].[project_milestones]  WITH CHECK ADD  CONSTRAINT [FK_project_milestones_responsible_id] FOREIGN KEY([responsible_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_project_milestones_responsible_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[project_milestones]'))
ALTER TABLE [commercial].[project_milestones] CHECK CONSTRAINT [FK_project_milestones_responsible_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[ck_milestone_status]') AND parent_object_id = OBJECT_ID(N'[commercial].[project_milestones]'))
ALTER TABLE [commercial].[project_milestones]  WITH CHECK ADD  CONSTRAINT [ck_milestone_status] CHECK  (([status]='blocked' OR [status]='skipped' OR [status]='delayed' OR [status]='completed' OR [status]='in_progress' OR [status]='pending'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[ck_milestone_status]') AND parent_object_id = OBJECT_ID(N'[commercial].[project_milestones]'))
ALTER TABLE [commercial].[project_milestones] CHECK CONSTRAINT [ck_milestone_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_project_milestones_completion_pct_pct]') AND parent_object_id = OBJECT_ID(N'[commercial].[project_milestones]'))
ALTER TABLE [commercial].[project_milestones]  WITH CHECK ADD  CONSTRAINT [CK_project_milestones_completion_pct_pct] CHECK  (([completion_pct] IS NULL OR [completion_pct]>=(0) AND [completion_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_project_milestones_completion_pct_pct]') AND parent_object_id = OBJECT_ID(N'[commercial].[project_milestones]'))
ALTER TABLE [commercial].[project_milestones] CHECK CONSTRAINT [CK_project_milestones_completion_pct_pct]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[tr_project_milestones_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[tr_project_milestones_audit] ON [commercial].[project_milestones] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''project_milestones'', @op, SYSTEM_USER, ''commercial'';
END' 
GO
ALTER TABLE [commercial].[project_milestones] ENABLE TRIGGER [tr_project_milestones_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[TR_project_milestones_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[TR_project_milestones_modified_at] ON [commercial].[project_milestones] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [commercial].[project_milestones] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [commercial].[project_milestones] ENABLE TRIGGER [TR_project_milestones_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[trg_audit_commercial_project_milestones]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_commercial_project_milestones] ON [commercial].[project_milestones]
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
                ''commercial.project_milestones'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [commercial].[project_milestones] ENABLE TRIGGER [trg_audit_commercial_project_milestones]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[projects]') AND type in (N'U'))
BEGIN
CREATE TABLE [commercial].[projects](
	[id] [uniqueidentifier] NOT NULL,
	[project_code]  AS ('PRJ-'+right('000000'+CONVERT([varchar](6),[project_seq]),(6))) PERSISTED,
	[project_seq] [int] IDENTITY(1,1) NOT NULL,
	[project_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[customer_id] [uniqueidentifier] NOT NULL,
	[customer_contact_id] [uniqueidentifier] NULL,
	[quotation_id] [uniqueidentifier] NULL,
	[order_id] [uniqueidentifier] NULL,
	[product_id] [uniqueidentifier] NULL,
	[die_id] [uniqueidentifier] NULL,
	[project_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[status] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[priority] [varchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[annual_volume_estimated] [int] NULL,
	[annual_volume_confirmed] [int] NULL,
	[sop_date] [date] NULL,
	[eop_date] [date] NULL,
	[project_manager_id] [uniqueidentifier] NULL,
	[sales_rep_id] [uniqueidentifier] NULL,
	[total_investment_eur] [decimal](14, 2) NULL,
	[expected_revenue_eur] [decimal](14, 2) NULL,
	[expected_margin_pct] [decimal](5, 2) NULL,
	[risk_level] [varchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[notes] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[modified_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_commercial_projects] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[projects]') AND name = N'idx_FK_projects_die')
CREATE NONCLUSTERED INDEX [idx_FK_projects_die] ON [commercial].[projects]
(
	[die_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[projects]') AND name = N'idx_FK_projects_order')
CREATE NONCLUSTERED INDEX [idx_FK_projects_order] ON [commercial].[projects]
(
	[order_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[projects]') AND name = N'idx_FK_projects_product')
CREATE NONCLUSTERED INDEX [idx_FK_projects_product] ON [commercial].[projects]
(
	[product_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[projects]') AND name = N'idx_FK_projects_quotation')
CREATE NONCLUSTERED INDEX [idx_FK_projects_quotation] ON [commercial].[projects]
(
	[quotation_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[projects]') AND name = N'ix_projects_company')
CREATE NONCLUSTERED INDEX [ix_projects_company] ON [commercial].[projects]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[projects]') AND name = N'IX_projects_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_projects_created_by_fk] ON [commercial].[projects]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[projects]') AND name = N'ix_projects_customer')
CREATE NONCLUSTERED INDEX [ix_projects_customer] ON [commercial].[projects]
(
	[customer_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[projects]') AND name = N'IX_projects_customer_contact_id_fk')
CREATE NONCLUSTERED INDEX [IX_projects_customer_contact_id_fk] ON [commercial].[projects]
(
	[customer_contact_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[projects]') AND name = N'ix_projects_status')
CREATE NONCLUSTERED INDEX [ix_projects_status] ON [commercial].[projects]
(
	[status] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__projects__id__277A9702]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[projects] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__projects__projec__286EBB3B]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[projects] ADD  DEFAULT ('new_tool') FOR [project_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__projects__status__2962DF74]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[projects] ADD  DEFAULT ('rfq_received') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__projects__priori__2A5703AD]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[projects] ADD  DEFAULT ('normal') FOR [priority]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__projects__risk_l__2B4B27E6]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[projects] ADD  DEFAULT ('medium') FOR [risk_level]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__projects__create__2C3F4C1F]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[projects] ADD  DEFAULT (getutcdate()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__projects__modifi__2D337058]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[projects] ADD  DEFAULT (getutcdate()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__projects__is_act__2E279491]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[projects] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__projects__is_dem__12988168]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[projects] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_commercial_projects_company]') AND parent_object_id = OBJECT_ID(N'[commercial].[projects]'))
ALTER TABLE [commercial].[projects]  WITH CHECK ADD  CONSTRAINT [FK_commercial_projects_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_commercial_projects_company]') AND parent_object_id = OBJECT_ID(N'[commercial].[projects]'))
ALTER TABLE [commercial].[projects] CHECK CONSTRAINT [FK_commercial_projects_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_projects_created_by]') AND parent_object_id = OBJECT_ID(N'[commercial].[projects]'))
ALTER TABLE [commercial].[projects]  WITH CHECK ADD  CONSTRAINT [FK_projects_created_by] FOREIGN KEY([created_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_projects_created_by]') AND parent_object_id = OBJECT_ID(N'[commercial].[projects]'))
ALTER TABLE [commercial].[projects] CHECK CONSTRAINT [FK_projects_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_projects_customer]') AND parent_object_id = OBJECT_ID(N'[commercial].[projects]'))
ALTER TABLE [commercial].[projects]  WITH CHECK ADD  CONSTRAINT [fk_projects_customer] FOREIGN KEY([customer_id])
REFERENCES [engineering].[customers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_projects_customer]') AND parent_object_id = OBJECT_ID(N'[commercial].[projects]'))
ALTER TABLE [commercial].[projects] CHECK CONSTRAINT [fk_projects_customer]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_projects_customer_contact_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[projects]'))
ALTER TABLE [commercial].[projects]  WITH CHECK ADD  CONSTRAINT [FK_projects_customer_contact_id] FOREIGN KEY([customer_contact_id])
REFERENCES [commercial].[customer_contacts] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_projects_customer_contact_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[projects]'))
ALTER TABLE [commercial].[projects] CHECK CONSTRAINT [FK_projects_customer_contact_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_projects_die]') AND parent_object_id = OBJECT_ID(N'[commercial].[projects]'))
ALTER TABLE [commercial].[projects]  WITH CHECK ADD  CONSTRAINT [fk_projects_die] FOREIGN KEY([die_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_projects_die]') AND parent_object_id = OBJECT_ID(N'[commercial].[projects]'))
ALTER TABLE [commercial].[projects] CHECK CONSTRAINT [fk_projects_die]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_projects_order]') AND parent_object_id = OBJECT_ID(N'[commercial].[projects]'))
ALTER TABLE [commercial].[projects]  WITH CHECK ADD  CONSTRAINT [fk_projects_order] FOREIGN KEY([order_id])
REFERENCES [commercial].[orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_projects_order]') AND parent_object_id = OBJECT_ID(N'[commercial].[projects]'))
ALTER TABLE [commercial].[projects] CHECK CONSTRAINT [fk_projects_order]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_projects_product]') AND parent_object_id = OBJECT_ID(N'[commercial].[projects]'))
ALTER TABLE [commercial].[projects]  WITH CHECK ADD  CONSTRAINT [fk_projects_product] FOREIGN KEY([product_id])
REFERENCES [engineering].[products] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_projects_product]') AND parent_object_id = OBJECT_ID(N'[commercial].[projects]'))
ALTER TABLE [commercial].[projects] CHECK CONSTRAINT [fk_projects_product]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_projects_quotation]') AND parent_object_id = OBJECT_ID(N'[commercial].[projects]'))
ALTER TABLE [commercial].[projects]  WITH CHECK ADD  CONSTRAINT [fk_projects_quotation] FOREIGN KEY([quotation_id])
REFERENCES [commercial].[quotations] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_projects_quotation]') AND parent_object_id = OBJECT_ID(N'[commercial].[projects]'))
ALTER TABLE [commercial].[projects] CHECK CONSTRAINT [fk_projects_quotation]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_projects_total_investment_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[projects]'))
ALTER TABLE [commercial].[projects]  WITH CHECK ADD  CONSTRAINT [CHK_commercial_projects_total_investment_eur_nn] CHECK  (([total_investment_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_projects_total_investment_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[projects]'))
ALTER TABLE [commercial].[projects] CHECK CONSTRAINT [CHK_commercial_projects_total_investment_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[ck_project_priority]') AND parent_object_id = OBJECT_ID(N'[commercial].[projects]'))
ALTER TABLE [commercial].[projects]  WITH CHECK ADD  CONSTRAINT [ck_project_priority] CHECK  (([priority]='critical' OR [priority]='high' OR [priority]='normal' OR [priority]='low'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[ck_project_priority]') AND parent_object_id = OBJECT_ID(N'[commercial].[projects]'))
ALTER TABLE [commercial].[projects] CHECK CONSTRAINT [ck_project_priority]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[ck_project_risk]') AND parent_object_id = OBJECT_ID(N'[commercial].[projects]'))
ALTER TABLE [commercial].[projects]  WITH CHECK ADD  CONSTRAINT [ck_project_risk] CHECK  (([risk_level]='critical' OR [risk_level]='high' OR [risk_level]='medium' OR [risk_level]='low'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[ck_project_risk]') AND parent_object_id = OBJECT_ID(N'[commercial].[projects]'))
ALTER TABLE [commercial].[projects] CHECK CONSTRAINT [ck_project_risk]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[ck_project_status]') AND parent_object_id = OBJECT_ID(N'[commercial].[projects]'))
ALTER TABLE [commercial].[projects]  WITH CHECK ADD  CONSTRAINT [ck_project_status] CHECK  (([status]='cancelled' OR [status]='eol' OR [status]='series' OR [status]='ppap' OR [status]='tryout' OR [status]='tooling' OR [status]='design' OR [status]='lost' OR [status]='won' OR [status]='negotiation' OR [status]='quoted' OR [status]='quoting' OR [status]='feasibility' OR [status]='rfq_received'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[ck_project_status]') AND parent_object_id = OBJECT_ID(N'[commercial].[projects]'))
ALTER TABLE [commercial].[projects] CHECK CONSTRAINT [ck_project_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[ck_project_type]') AND parent_object_id = OBJECT_ID(N'[commercial].[projects]'))
ALTER TABLE [commercial].[projects]  WITH CHECK ADD  CONSTRAINT [ck_project_type] CHECK  (([project_type]='series_only' OR [project_type]='prototype' OR [project_type]='repair' OR [project_type]='transfer' OR [project_type]='modification' OR [project_type]='new_tool'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[ck_project_type]') AND parent_object_id = OBJECT_ID(N'[commercial].[projects]'))
ALTER TABLE [commercial].[projects] CHECK CONSTRAINT [ck_project_type]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_projects_expected_margin_pct_pct]') AND parent_object_id = OBJECT_ID(N'[commercial].[projects]'))
ALTER TABLE [commercial].[projects]  WITH CHECK ADD  CONSTRAINT [CK_projects_expected_margin_pct_pct] CHECK  (([expected_margin_pct] IS NULL OR [expected_margin_pct]>=(0) AND [expected_margin_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_projects_expected_margin_pct_pct]') AND parent_object_id = OBJECT_ID(N'[commercial].[projects]'))
ALTER TABLE [commercial].[projects] CHECK CONSTRAINT [CK_projects_expected_margin_pct_pct]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_projects_expected_revenue_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[projects]'))
ALTER TABLE [commercial].[projects]  WITH CHECK ADD  CONSTRAINT [CK_projects_expected_revenue_eur_nonneg] CHECK  (([expected_revenue_eur] IS NULL OR [expected_revenue_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_projects_expected_revenue_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[projects]'))
ALTER TABLE [commercial].[projects] CHECK CONSTRAINT [CK_projects_expected_revenue_eur_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[TR_project_auto_milestones]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[TR_project_auto_milestones]
ON [commercial].[projects]
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO commercial.project_milestones (project_id, milestone_code, milestone_name, sequence_order, auto_generated)
    SELECT
        i.id,
        v.milestone_code,
        v.milestone_name,
        v.seq,
        1
    FROM inserted i
    CROSS APPLY (VALUES
        (''RFQ'', ''RFQ Recibido'', 1),
        (''FEAS'', ''Estudio Factibilidad'', 2),
        (''QUOT'', ''Oferta Enviada'', 3),
        (''AWARD'', ''AdjudicaciÃ³n'', 4),
        (''DESIGN'', ''DiseÃ±o Completado'', 5),
        (''PURCH'', ''Material Pedido'', 6),
        (''MFG'', ''FabricaciÃ³n Troquel'', 7),
        (''TRYOUT1'', ''Primer Tryout'', 8),
        (''TRYOUT_OK'', ''Tryout Aprobado'', 9),
        (''PPAP'', ''PPAP Aprobado'', 10),
        (''SOP'', ''Inicio ProducciÃ³n Serie'', 11),
        (''REVIEW'', ''RevisiÃ³n 3 Meses'', 12)
    ) v(milestone_code, milestone_name, seq);
END;
' 
GO
ALTER TABLE [commercial].[projects] ENABLE TRIGGER [TR_project_auto_milestones]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[TR_project_status_dispatch]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[TR_project_status_dispatch]
ON [commercial].[projects]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    -- Solo disparar si cambiÃ³ el status
    IF UPDATE(status)
    BEGIN
        DECLARE @id UNIQUEIDENTIFIER, @new_status VARCHAR(30);
        SELECT @id = i.id, @new_status = i.status
        FROM inserted i
        JOIN deleted d ON i.id = d.id
        WHERE i.status != d.status;

        IF @id IS NOT NULL
        BEGIN
            EXEC commercial.sp_dispatch_project_tasks @id, @new_status;

            -- Actualizar milestone correspondiente
            UPDATE commercial.project_milestones
            SET status = ''completed'', actual_date = CAST(GETUTCDATE() AS DATE)
            WHERE project_id = @id
              AND status != ''completed''
              AND milestone_code = CASE @new_status
                    WHEN ''feasibility'' THEN ''RFQ''
                    WHEN ''quoting'' THEN ''FEAS''
                    WHEN ''quoted'' THEN ''QUOT''
                    WHEN ''won'' THEN ''AWARD''
                    WHEN ''tooling'' THEN ''DESIGN''
                    WHEN ''tryout'' THEN ''MFG''
                    WHEN ''ppap'' THEN ''TRYOUT_OK''
                    WHEN ''series'' THEN ''PPAP''
                    ELSE NULL
                END;
        END
    END
END;
' 
GO
ALTER TABLE [commercial].[projects] ENABLE TRIGGER [TR_project_status_dispatch]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[tr_projects_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[tr_projects_audit] ON [commercial].[projects] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''projects'', @op, SYSTEM_USER, ''commercial'';
END' 
GO
ALTER TABLE [commercial].[projects] ENABLE TRIGGER [tr_projects_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[TR_projects_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[TR_projects_modified_at] ON [commercial].[projects] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [commercial].[projects] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [commercial].[projects] ENABLE TRIGGER [TR_projects_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[trg_audit_commercial_projects]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_commercial_projects] ON [commercial].[projects]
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
                ''commercial.projects'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [commercial].[projects] ENABLE TRIGGER [trg_audit_commercial_projects]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[quotation_lines]') AND type in (N'U'))
BEGIN
CREATE TABLE [commercial].[quotation_lines](
	[id] [uniqueidentifier] NOT NULL,
	[quotation_id] [uniqueidentifier] NOT NULL,
	[line_number] [int] NOT NULL,
	[concept] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[estimated_hours] [decimal](8, 2) NULL,
	[cost_per_hour_eur] [decimal](10, 4) NULL,
	[material_cost_eur] [decimal](12, 4) NULL,
	[subcontract_cost_eur] [decimal](12, 4) NULL,
	[total_cost_eur] [decimal](12, 4) NULL,
	[selling_price_eur] [decimal](12, 4) NULL,
	[phase_type_id] [uniqueidentifier] NULL,
	[machine_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[inherited_from_die_id] [uniqueidentifier] NULL,
	[inherited_adjustment_pct] [decimal](6, 2) NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](3) NOT NULL,
	[is_active] [bit] NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_quot_lines] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_ql_line] UNIQUE NONCLUSTERED 
(
	[quotation_id] ASC,
	[line_number] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[quotation_lines]') AND name = N'ix_ql_quotation')
CREATE NONCLUSTERED INDEX [ix_ql_quotation] ON [commercial].[quotation_lines]
(
	[quotation_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[quotation_lines]') AND name = N'IX_quotation_lines_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_quotation_lines_company_id_fk] ON [commercial].[quotation_lines]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[quotation_lines]') AND name = N'IX_quotation_lines_inherited_from_die_id')
CREATE NONCLUSTERED INDEX [IX_quotation_lines_inherited_from_die_id] ON [commercial].[quotation_lines]
(
	[inherited_from_die_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[quotation_lines]') AND name = N'IX_quotation_lines_phase_type_id')
CREATE NONCLUSTERED INDEX [IX_quotation_lines_phase_type_id] ON [commercial].[quotation_lines]
(
	[phase_type_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__quotation_li__id__66E023A9]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[quotation_lines] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__quotation__creat__67D447E2]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[quotation_lines] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__quotation__is_ac__68C86C1B]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[quotation_lines] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__quotation__modif__28C622FB]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[quotation_lines] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__quotation__is_de__138CA5A1]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[quotation_lines] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_ql_inherited]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotation_lines]'))
ALTER TABLE [commercial].[quotation_lines]  WITH CHECK ADD  CONSTRAINT [fk_ql_inherited] FOREIGN KEY([inherited_from_die_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_ql_inherited]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotation_lines]'))
ALTER TABLE [commercial].[quotation_lines] CHECK CONSTRAINT [fk_ql_inherited]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_ql_phase]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotation_lines]'))
ALTER TABLE [commercial].[quotation_lines]  WITH CHECK ADD  CONSTRAINT [fk_ql_phase] FOREIGN KEY([phase_type_id])
REFERENCES [master].[manufacturing_phase_types] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_ql_phase]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotation_lines]'))
ALTER TABLE [commercial].[quotation_lines] CHECK CONSTRAINT [fk_ql_phase]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_ql_quotation]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotation_lines]'))
ALTER TABLE [commercial].[quotation_lines]  WITH CHECK ADD  CONSTRAINT [fk_ql_quotation] FOREIGN KEY([quotation_id])
REFERENCES [commercial].[quotations] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_ql_quotation]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotation_lines]'))
ALTER TABLE [commercial].[quotation_lines] CHECK CONSTRAINT [fk_ql_quotation]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_quotation_lines_company_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotation_lines]'))
ALTER TABLE [commercial].[quotation_lines]  WITH CHECK ADD  CONSTRAINT [FK_quotation_lines_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_quotation_lines_company_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotation_lines]'))
ALTER TABLE [commercial].[quotation_lines] CHECK CONSTRAINT [FK_quotation_lines_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_quotation_lines_cost_per_hour_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotation_lines]'))
ALTER TABLE [commercial].[quotation_lines]  WITH CHECK ADD  CONSTRAINT [CHK_commercial_quotation_lines_cost_per_hour_eur_nn] CHECK  (([cost_per_hour_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_quotation_lines_cost_per_hour_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotation_lines]'))
ALTER TABLE [commercial].[quotation_lines] CHECK CONSTRAINT [CHK_commercial_quotation_lines_cost_per_hour_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_quotation_lines_material_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotation_lines]'))
ALTER TABLE [commercial].[quotation_lines]  WITH CHECK ADD  CONSTRAINT [CHK_commercial_quotation_lines_material_cost_eur_nn] CHECK  (([material_cost_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_quotation_lines_material_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotation_lines]'))
ALTER TABLE [commercial].[quotation_lines] CHECK CONSTRAINT [CHK_commercial_quotation_lines_material_cost_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_quotation_lines_selling_price_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotation_lines]'))
ALTER TABLE [commercial].[quotation_lines]  WITH CHECK ADD  CONSTRAINT [CHK_commercial_quotation_lines_selling_price_eur_nn] CHECK  (([selling_price_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_quotation_lines_selling_price_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotation_lines]'))
ALTER TABLE [commercial].[quotation_lines] CHECK CONSTRAINT [CHK_commercial_quotation_lines_selling_price_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_quotation_lines_subcontract_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotation_lines]'))
ALTER TABLE [commercial].[quotation_lines]  WITH CHECK ADD  CONSTRAINT [CHK_commercial_quotation_lines_subcontract_cost_eur_nn] CHECK  (([subcontract_cost_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_quotation_lines_subcontract_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotation_lines]'))
ALTER TABLE [commercial].[quotation_lines] CHECK CONSTRAINT [CHK_commercial_quotation_lines_subcontract_cost_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_quotation_lines_total_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotation_lines]'))
ALTER TABLE [commercial].[quotation_lines]  WITH CHECK ADD  CONSTRAINT [CHK_commercial_quotation_lines_total_cost_eur_nn] CHECK  (([total_cost_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_quotation_lines_total_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotation_lines]'))
ALTER TABLE [commercial].[quotation_lines] CHECK CONSTRAINT [CHK_commercial_quotation_lines_total_cost_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[ck_ql_concept]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotation_lines]'))
ALTER TABLE [commercial].[quotation_lines]  WITH CHECK ADD  CONSTRAINT [ck_ql_concept] CHECK  (([concept]='otro' OR [concept]='margen' OR [concept]='transporte' OR [concept]='subcontratacion' OR [concept]='componentes_normalizados' OR [concept]='material_pieza' OR [concept]='material_troquel' OR [concept]='ajuste' OR [concept]='montaje' OR [concept]='tratamiento_superficie' OR [concept]='tratamiento_termico' OR [concept]='rectificado' OR [concept]='electroerosion' OR [concept]='mecanizado' OR [concept]='diseno'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[ck_ql_concept]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotation_lines]'))
ALTER TABLE [commercial].[quotation_lines] CHECK CONSTRAINT [ck_ql_concept]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_quotation_lines_estimated_hours_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotation_lines]'))
ALTER TABLE [commercial].[quotation_lines]  WITH CHECK ADD  CONSTRAINT [CK_quotation_lines_estimated_hours_nonneg] CHECK  (([estimated_hours] IS NULL OR [estimated_hours]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_quotation_lines_estimated_hours_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotation_lines]'))
ALTER TABLE [commercial].[quotation_lines] CHECK CONSTRAINT [CK_quotation_lines_estimated_hours_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_quotation_lines_inherited_adjustment_pct_pct]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotation_lines]'))
ALTER TABLE [commercial].[quotation_lines]  WITH CHECK ADD  CONSTRAINT [CK_quotation_lines_inherited_adjustment_pct_pct] CHECK  (([inherited_adjustment_pct] IS NULL OR [inherited_adjustment_pct]>=(0) AND [inherited_adjustment_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_quotation_lines_inherited_adjustment_pct_pct]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotation_lines]'))
ALTER TABLE [commercial].[quotation_lines] CHECK CONSTRAINT [CK_quotation_lines_inherited_adjustment_pct_pct]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_quotation_lines_line_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotation_lines]'))
ALTER TABLE [commercial].[quotation_lines]  WITH CHECK ADD  CONSTRAINT [CK_quotation_lines_line_number_nonneg] CHECK  (([line_number] IS NULL OR [line_number]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_quotation_lines_line_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotation_lines]'))
ALTER TABLE [commercial].[quotation_lines] CHECK CONSTRAINT [CK_quotation_lines_line_number_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[tr_quotation_lines_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[tr_quotation_lines_audit] ON [commercial].[quotation_lines]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''quotation_lines'', @id, @op, SYSTEM_USER, N''commercial'')
        END' 
GO
ALTER TABLE [commercial].[quotation_lines] ENABLE TRIGGER [tr_quotation_lines_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[TR_quotation_lines_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[TR_quotation_lines_modified_at] ON [commercial].[quotation_lines] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [commercial].[quotation_lines] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [commercial].[quotation_lines] ENABLE TRIGGER [TR_quotation_lines_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[trg_audit_commercial_quotation_lines]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_commercial_quotation_lines] ON [commercial].[quotation_lines]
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
                ''commercial.quotation_lines'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [commercial].[quotation_lines] ENABLE TRIGGER [trg_audit_commercial_quotation_lines]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[quotations]') AND type in (N'U'))
BEGIN
CREATE TABLE [commercial].[quotations](
	[id] [uniqueidentifier] NOT NULL,
	[quotation_number] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[revision] [int] NOT NULL,
	[customer_id] [uniqueidentifier] NOT NULL,
	[customer_contact_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[customer_reference] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[product_id] [uniqueidentifier] NULL,
	[part_description] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[part_drawing_ref] [varchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[annual_volume] [int] NULL,
	[material_spec] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[quotation_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[dna_match_die_id] [uniqueidentifier] NULL,
	[dna_match_score] [decimal](5, 2) NULL,
	[dna_match_notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[estimated_hours_total] [decimal](10, 2) NULL,
	[estimated_cost_eur] [decimal](12, 4) NULL,
	[selling_price_eur] [decimal](12, 4) NULL,
	[margin_pct] [decimal](6, 2) NULL,
	[currency_code] [char](3) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[quotation_date] [date] NOT NULL,
	[validity_days] [int] NOT NULL,
	[valid_until]  AS (dateadd(day,[validity_days],[quotation_date])) PERSISTED,
	[expected_decision_date] [date] NULL,
	[won_lost_date] [date] NULL,
	[won_lost_reason] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[competitor_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[competitor_price_eur] [decimal](12, 4) NULL,
	[sales_rep_id] [uniqueidentifier] NULL,
	[proposal_file_path] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[proposal_sha256] [char](64) COLLATE Modern_Spanish_CI_AS NULL,
	[notes] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[internal_notes] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [uniqueidentifier] NOT NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[modified_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
	[project_id] [uniqueidentifier] NULL,
	[payment_terms] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[incoterm] [varchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[tooling_ownership] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[annual_volume_min] [int] NULL,
	[annual_volume_max] [int] NULL,
	[piece_price_eur] [decimal](10, 6) NULL,
	[die_price_eur] [decimal](12, 2) NULL,
	[quotation_code] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[die_type] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[die_stations] [int] NULL,
	[die_ownership] [varchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[die_lead_weeks] [int] NULL,
	[delivery_weeks] [int] NULL,
	[minimum_lot] [int] NULL,
	[material_cost_per_kg] [decimal](10, 4) NULL,
	[material_cost_per_piece] [decimal](10, 4) NULL,
	[material_yield_pct] [decimal](5, 2) NULL,
	[stamping_cost_per_piece] [decimal](10, 4) NULL,
	[unit_price_eur] [decimal](10, 4) NULL,
	[total_die_eur] [decimal](12, 2) NULL,
	[total_annual_eur] [decimal](12, 2) NULL,
	[engineering_data] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[warranty_text] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[opportunity_id] [uniqueidentifier] NULL,
	[sent_at] [datetime2](7) NULL,
	[approved_by] [uniqueidentifier] NULL,
	[approved_at] [datetime2](7) NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[product_version_id] [uniqueidentifier] NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_quotations] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_quot_number_rev] UNIQUE NONCLUSTERED 
(
	[quotation_number] ASC,
	[revision] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[quotations]') AND name = N'ix_quot_customer')
CREATE NONCLUSTERED INDEX [ix_quot_customer] ON [commercial].[quotations]
(
	[customer_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[quotations]') AND name = N'ix_quot_date')
CREATE NONCLUSTERED INDEX [ix_quot_date] ON [commercial].[quotations]
(
	[quotation_date] DESC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[quotations]') AND name = N'ix_quot_dna_die')
CREATE NONCLUSTERED INDEX [ix_quot_dna_die] ON [commercial].[quotations]
(
	[dna_match_die_id] ASC
)
WHERE ([dna_match_die_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[quotations]') AND name = N'ix_quot_sales_rep')
CREATE NONCLUSTERED INDEX [ix_quot_sales_rep] ON [commercial].[quotations]
(
	[sales_rep_id] ASC
)
WHERE ([sales_rep_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[quotations]') AND name = N'ix_quot_status')
CREATE NONCLUSTERED INDEX [ix_quot_status] ON [commercial].[quotations]
(
	[status] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[quotations]') AND name = N'IX_quotations_approved_by_fk')
CREATE NONCLUSTERED INDEX [IX_quotations_approved_by_fk] ON [commercial].[quotations]
(
	[approved_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[quotations]') AND name = N'IX_quotations_company_id')
CREATE NONCLUSTERED INDEX [IX_quotations_company_id] ON [commercial].[quotations]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[quotations]') AND name = N'IX_quotations_created_by')
CREATE NONCLUSTERED INDEX [IX_quotations_created_by] ON [commercial].[quotations]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[quotations]') AND name = N'IX_quotations_opportunity_id_fk')
CREATE NONCLUSTERED INDEX [IX_quotations_opportunity_id_fk] ON [commercial].[quotations]
(
	[opportunity_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[quotations]') AND name = N'IX_quotations_product_id')
CREATE NONCLUSTERED INDEX [IX_quotations_product_id] ON [commercial].[quotations]
(
	[product_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[quotations]') AND name = N'IX_quotations_product_version')
CREATE NONCLUSTERED INDEX [IX_quotations_product_version] ON [commercial].[quotations]
(
	[product_version_id] ASC
)
WHERE ([product_version_id] IS NOT NULL AND [is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__quotations__id__50F0E28A]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[quotations] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__quotation__revis__51E506C3]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[quotations] ADD  DEFAULT ((1)) FOR [revision]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__quotation__quota__52D92AFC]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[quotations] ADD  DEFAULT ('troquel_nuevo') FOR [quotation_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__quotation__statu__53CD4F35]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[quotations] ADD  DEFAULT ('borrador') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__quotation__curre__54C1736E]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[quotations] ADD  DEFAULT ('EUR') FOR [currency_code]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__quotation__quota__55B597A7]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[quotations] ADD  DEFAULT (CONVERT([date],sysdatetime())) FOR [quotation_date]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__quotation__valid__56A9BBE0]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[quotations] ADD  DEFAULT ((30)) FOR [validity_days]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__quotation__creat__579DE019]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[quotations] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__quotation__modif__58920452]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[quotations] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__quotation__is_ac__5986288B]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[quotations] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__quotation__tooli__4F88885C]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[quotations] ADD  DEFAULT ('customer') FOR [tooling_ownership]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF__quotation__is_de__1480C9DA]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[quotations] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_commercial_quotations_company]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations]  WITH CHECK ADD  CONSTRAINT [FK_commercial_quotations_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_commercial_quotations_company]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations] CHECK CONSTRAINT [FK_commercial_quotations_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_quot_created_by]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations]  WITH CHECK ADD  CONSTRAINT [fk_quot_created_by] FOREIGN KEY([created_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_quot_created_by]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations] CHECK CONSTRAINT [fk_quot_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_quot_customer]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations]  WITH CHECK ADD  CONSTRAINT [fk_quot_customer] FOREIGN KEY([customer_id])
REFERENCES [engineering].[customers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_quot_customer]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations] CHECK CONSTRAINT [fk_quot_customer]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_quot_dna_die]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations]  WITH CHECK ADD  CONSTRAINT [fk_quot_dna_die] FOREIGN KEY([dna_match_die_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_quot_dna_die]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations] CHECK CONSTRAINT [fk_quot_dna_die]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_quot_product]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations]  WITH CHECK ADD  CONSTRAINT [fk_quot_product] FOREIGN KEY([product_id])
REFERENCES [engineering].[products] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_quot_product]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations] CHECK CONSTRAINT [fk_quot_product]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_quot_sales_rep]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations]  WITH CHECK ADD  CONSTRAINT [fk_quot_sales_rep] FOREIGN KEY([sales_rep_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[fk_quot_sales_rep]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations] CHECK CONSTRAINT [fk_quot_sales_rep]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_quotations_approved_by]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations]  WITH CHECK ADD  CONSTRAINT [FK_quotations_approved_by] FOREIGN KEY([approved_by])
REFERENCES [dome_iam].[users] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_quotations_approved_by]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations] CHECK CONSTRAINT [FK_quotations_approved_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_quotations_opportunity_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations]  WITH CHECK ADD  CONSTRAINT [FK_quotations_opportunity_id] FOREIGN KEY([opportunity_id])
REFERENCES [commercial].[opportunities] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_quotations_opportunity_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations] CHECK CONSTRAINT [FK_quotations_opportunity_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_quotations_product_version]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations]  WITH CHECK ADD  CONSTRAINT [FK_quotations_product_version] FOREIGN KEY([product_version_id])
REFERENCES [engineering].[product_versions] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_quotations_product_version]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations] CHECK CONSTRAINT [FK_quotations_product_version]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_quotations_competitor_price_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations]  WITH CHECK ADD  CONSTRAINT [CHK_commercial_quotations_competitor_price_eur_nn] CHECK  (([competitor_price_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_quotations_competitor_price_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations] CHECK CONSTRAINT [CHK_commercial_quotations_competitor_price_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_quotations_estimated_hours_total_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations]  WITH CHECK ADD  CONSTRAINT [CHK_commercial_quotations_estimated_hours_total_nn] CHECK  (([estimated_hours_total]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_quotations_estimated_hours_total_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations] CHECK CONSTRAINT [CHK_commercial_quotations_estimated_hours_total_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_quotations_material_cost_per_kg_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations]  WITH CHECK ADD  CONSTRAINT [CHK_commercial_quotations_material_cost_per_kg_nn] CHECK  (([material_cost_per_kg]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_quotations_material_cost_per_kg_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations] CHECK CONSTRAINT [CHK_commercial_quotations_material_cost_per_kg_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_quotations_material_cost_per_piece_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations]  WITH CHECK ADD  CONSTRAINT [CHK_commercial_quotations_material_cost_per_piece_nn] CHECK  (([material_cost_per_piece]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_quotations_material_cost_per_piece_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations] CHECK CONSTRAINT [CHK_commercial_quotations_material_cost_per_piece_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_quotations_stamping_cost_per_piece_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations]  WITH CHECK ADD  CONSTRAINT [CHK_commercial_quotations_stamping_cost_per_piece_nn] CHECK  (([stamping_cost_per_piece]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_quotations_stamping_cost_per_piece_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations] CHECK CONSTRAINT [CHK_commercial_quotations_stamping_cost_per_piece_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_quotations_total_annual_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations]  WITH CHECK ADD  CONSTRAINT [CHK_commercial_quotations_total_annual_eur_nn] CHECK  (([total_annual_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_quotations_total_annual_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations] CHECK CONSTRAINT [CHK_commercial_quotations_total_annual_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_quotations_total_die_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations]  WITH CHECK ADD  CONSTRAINT [CHK_commercial_quotations_total_die_eur_nn] CHECK  (([total_die_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_quotations_total_die_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations] CHECK CONSTRAINT [CHK_commercial_quotations_total_die_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_quotations_unit_price_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations]  WITH CHECK ADD  CONSTRAINT [CHK_commercial_quotations_unit_price_eur_nn] CHECK  (([unit_price_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CHK_commercial_quotations_unit_price_eur_nn]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations] CHECK CONSTRAINT [CHK_commercial_quotations_unit_price_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_com_quot_die_price_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations]  WITH CHECK ADD  CONSTRAINT [CK_com_quot_die_price_nonneg] CHECK  (([die_price_eur] IS NULL OR [die_price_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_com_quot_die_price_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations] CHECK CONSTRAINT [CK_com_quot_die_price_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_com_quot_est_cost_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations]  WITH CHECK ADD  CONSTRAINT [CK_com_quot_est_cost_nonneg] CHECK  (([estimated_cost_eur] IS NULL OR [estimated_cost_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_com_quot_est_cost_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations] CHECK CONSTRAINT [CK_com_quot_est_cost_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_com_quot_piece_price_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations]  WITH CHECK ADD  CONSTRAINT [CK_com_quot_piece_price_nonneg] CHECK  (([piece_price_eur] IS NULL OR [piece_price_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_com_quot_piece_price_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations] CHECK CONSTRAINT [CK_com_quot_piece_price_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_com_quot_sell_price_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations]  WITH CHECK ADD  CONSTRAINT [CK_com_quot_sell_price_nonneg] CHECK  (([selling_price_eur] IS NULL OR [selling_price_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_com_quot_sell_price_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations] CHECK CONSTRAINT [CK_com_quot_sell_price_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[ck_quot_dna_score]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations]  WITH CHECK ADD  CONSTRAINT [ck_quot_dna_score] CHECK  (([dna_match_score] IS NULL OR [dna_match_score]>=(0) AND [dna_match_score]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[ck_quot_dna_score]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations] CHECK CONSTRAINT [ck_quot_dna_score]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[ck_quot_margin]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations]  WITH CHECK ADD  CONSTRAINT [ck_quot_margin] CHECK  (([margin_pct] IS NULL OR [margin_pct]>=(-100) AND [margin_pct]<=(200)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[ck_quot_margin]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations] CHECK CONSTRAINT [ck_quot_margin]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_quot_part_desc_nonempty]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations]  WITH CHECK ADD  CONSTRAINT [CK_quot_part_desc_nonempty] CHECK  ((ltrim(rtrim([part_description]))<>''))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_quot_part_desc_nonempty]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations] CHECK CONSTRAINT [CK_quot_part_desc_nonempty]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[ck_quot_status]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations]  WITH CHECK ADD  CONSTRAINT [ck_quot_status] CHECK  (([status]='expirada' OR [status]='cancelada' OR [status]='perdida' OR [status]='ganada' OR [status]='en_negociacion' OR [status]='enviada' OR [status]='borrador'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[ck_quot_status]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations] CHECK CONSTRAINT [ck_quot_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[ck_quot_type]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations]  WITH CHECK ADD  CONSTRAINT [ck_quot_type] CHECK  (([quotation_type]='otro' OR [quotation_type]='produccion_piezas' OR [quotation_type]='recambios' OR [quotation_type]='reparacion' OR [quotation_type]='modificacion' OR [quotation_type]='troquel_nuevo'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[ck_quot_type]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations] CHECK CONSTRAINT [ck_quot_type]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_quot_validity_positive]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations]  WITH CHECK ADD  CONSTRAINT [CK_quot_validity_positive] CHECK  (([validity_days]>(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_quot_validity_positive]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations] CHECK CONSTRAINT [CK_quot_validity_positive]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_quotations_material_yield_pct_pct]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations]  WITH CHECK ADD  CONSTRAINT [CK_quotations_material_yield_pct_pct] CHECK  (([material_yield_pct] IS NULL OR [material_yield_pct]>=(0) AND [material_yield_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_quotations_material_yield_pct_pct]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations] CHECK CONSTRAINT [CK_quotations_material_yield_pct_pct]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_quotations_validity_days_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations]  WITH CHECK ADD  CONSTRAINT [CK_quotations_validity_days_nonneg] CHECK  (([validity_days] IS NULL OR [validity_days]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_quotations_validity_days_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[quotations]'))
ALTER TABLE [commercial].[quotations] CHECK CONSTRAINT [CK_quotations_validity_days_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[TR_quot_mass_update_guard]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[TR_quot_mass_update_guard]
ON [commercial].[quotations]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    -- Block mass updates affecting > 50 rows (likely forgot WHERE clause)
    IF (SELECT COUNT(*) FROM inserted) > 50 AND UPDATE(status)
    BEGIN
        RAISERROR(''Mass update detected (>50 rows). This looks like a forgotten WHERE clause. Aborting.'', 16, 1);
        ROLLBACK;
        RETURN;
    END;
END;
' 
GO
ALTER TABLE [commercial].[quotations] ENABLE TRIGGER [TR_quot_mass_update_guard]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[TR_quot_status_machine]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[TR_quot_status_machine]
ON [commercial].[quotations]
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
                (d.status = ''borrador'' AND i.status IN (''enviada'', ''cancelada''))
                OR (d.status = ''enviada'' AND i.status IN (''en_negociacion'', ''ganada'', ''perdida'', ''cancelada'', ''expirada''))
                OR (d.status = ''en_negociacion'' AND i.status IN (''ganada'', ''perdida'', ''cancelada'', ''expirada''))
            )
        )
        BEGIN
            RAISERROR(''Invalid quotation status transition.'', 16, 1);
            ROLLBACK;
            RETURN;
        END;
    END;
END;
' 
GO
ALTER TABLE [commercial].[quotations] ENABLE TRIGGER [TR_quot_status_machine]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[TR_quot_xss_and_guards]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[TR_quot_xss_and_guards]
ON [commercial].[quotations]
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    -- Mass update guard
    IF (SELECT COUNT(*) FROM inserted) > 50 AND UPDATE(status)
    BEGIN
        RAISERROR(''Mass status update detected (>50 rows). Aborting.'', 16, 1);
        ROLLBACK;
        RETURN;
    END;
    -- XSS in notes and part_description
    IF EXISTS (
        SELECT 1 FROM inserted
        WHERE notes LIKE ''%<script%'' OR notes LIKE ''%<iframe%'' OR notes LIKE ''%<svg%''
           OR notes LIKE ''%onerror%=%'' OR notes LIKE ''%onload%=%''
           OR notes LIKE ''%<img%onerror%'' OR notes LIKE ''%<table%''
           OR notes LIKE ''%<span%style%'' OR notes LIKE ''%{\rtf%''
           OR part_description LIKE ''%<script%'' OR part_description LIKE ''%<iframe%''
           OR part_description LIKE ''%<svg%'' OR part_description LIKE ''%onerror%=%''
    )
    BEGIN
        RAISERROR(''HTML/script tags detected. XSS prevention active.'', 16, 1);
        ROLLBACK;
        RETURN;
    END;
    -- Control characters in customer_reference
    IF EXISTS (
        SELECT 1 FROM inserted
        WHERE customer_reference LIKE ''%'' + CHAR(0) + ''%''
           OR customer_reference LIKE ''%'' + CHAR(9) + ''%''
           OR customer_reference LIKE ''%'' + CHAR(10) + ''%''
           OR customer_reference LIKE ''%'' + CHAR(13) + ''%''
    )
    BEGIN
        RAISERROR(''Control characters in customer_reference.'', 16, 1);
        ROLLBACK;
        RETURN;
    END;
    -- Invisible unicode
    IF EXISTS (
        SELECT 1 FROM inserted
        WHERE customer_reference LIKE N''%'' + NCHAR(8203) + N''%''
           OR customer_reference LIKE N''%'' + NCHAR(173) + N''%''
           OR customer_reference LIKE N''%'' + NCHAR(160) + N''%''
           OR customer_reference LIKE N''%'' + NCHAR(65279) + N''%''
           OR quotation_number LIKE N''%'' + NCHAR(160) + N''%''
           OR quotation_number LIKE N''%'' + NCHAR(8203) + N''%''
    )
    BEGIN
        RAISERROR(''Invisible unicode characters in code fields.'', 16, 1);
        ROLLBACK;
        RETURN;
    END;
END;
' 
GO
ALTER TABLE [commercial].[quotations] ENABLE TRIGGER [TR_quot_xss_and_guards]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[TR_quot_xss_prevention]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[TR_quot_xss_prevention]
ON [commercial].[quotations]
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (
        SELECT 1 FROM inserted
        WHERE notes LIKE ''%<script%'' OR notes LIKE ''%<iframe%'' OR notes LIKE ''%<svg%''
           OR notes LIKE ''%onerror%=%'' OR notes LIKE ''%onload%=%''
           OR notes LIKE ''%<img%onerror%'' OR notes LIKE ''%<table%''
           OR notes LIKE ''%<span%style%'' OR notes LIKE ''%{\rtf%''
           OR part_description LIKE ''%<script%'' OR part_description LIKE ''%<iframe%''
           OR part_description LIKE ''%<svg%'' OR part_description LIKE ''%onerror%=%''
    )
    BEGIN
        RAISERROR(''HTML/script tags detected in text fields. XSS prevention active.'', 16, 1);
        ROLLBACK;
        RETURN;
    END;
    -- Prevent control characters in customer_reference
    IF EXISTS (
        SELECT 1 FROM inserted
        WHERE customer_reference LIKE ''%'' + CHAR(0) + ''%''
           OR customer_reference LIKE ''%'' + CHAR(9) + ''%''
           OR customer_reference LIKE ''%'' + CHAR(10) + ''%''
           OR customer_reference LIKE ''%'' + CHAR(13) + ''%''
    )
    BEGIN
        RAISERROR(''Control characters (tab, newline, null) detected in customer_reference.'', 16, 1);
        ROLLBACK;
        RETURN;
    END;
    -- Prevent zero-width and invisible unicode in critical fields
    IF EXISTS (
        SELECT 1 FROM inserted
        WHERE customer_reference LIKE N''%'' + NCHAR(8203) + N''%''
           OR customer_reference LIKE N''%'' + NCHAR(173) + N''%''
           OR customer_reference LIKE N''%'' + NCHAR(160) + N''%''
           OR customer_reference LIKE N''%'' + NCHAR(65279) + N''%''
           OR quotation_number LIKE N''%'' + NCHAR(160) + N''%''
           OR quotation_number LIKE N''%'' + NCHAR(8203) + N''%''
    )
    BEGIN
        RAISERROR(''Invisible unicode characters detected in code fields.'', 16, 1);
        ROLLBACK;
        RETURN;
    END;
END;
' 
GO
ALTER TABLE [commercial].[quotations] ENABLE TRIGGER [TR_quot_xss_prevention]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[tr_quotations_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[tr_quotations_audit] ON [commercial].[quotations]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''quotations'', @id, @op, SYSTEM_USER, N''commercial'')
        END' 
GO
ALTER TABLE [commercial].[quotations] ENABLE TRIGGER [tr_quotations_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[TR_quotations_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[TR_quotations_modified_at] ON [commercial].[quotations] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [commercial].[quotations] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [commercial].[quotations] ENABLE TRIGGER [TR_quotations_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[trg_audit_commercial_quotations]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_commercial_quotations] ON [commercial].[quotations]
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
                ''commercial.quotations'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [commercial].[quotations] ENABLE TRIGGER [trg_audit_commercial_quotations]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[subcontract_delivery_notes]') AND type in (N'U'))
BEGIN
CREATE TABLE [commercial].[subcontract_delivery_notes](
	[id] [uniqueidentifier] NOT NULL,
	[delivery_note_code] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[supplier_id] [uniqueidentifier] NOT NULL,
	[from_company_id] [uniqueidentifier] NOT NULL,
	[process_type] [nvarchar](40) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[related_wo_id] [uniqueidentifier] NULL,
	[related_die_id] [uniqueidentifier] NULL,
	[sent_at] [datetime2](7) NULL,
	[expected_return_at] [datetime2](7) NULL,
	[actual_return_at] [datetime2](7) NULL,
	[status] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[items_json] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[cost_estimated_eur] [decimal](18, 2) NULL,
	[cost_actual_eur] [decimal](18, 2) NULL,
	[is_international] [bit] NOT NULL,
	[country_code] [char](2) COLLATE Modern_Spanish_CI_AS NULL,
	[tracking_number] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[carrier_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
 CONSTRAINT [PK_subcontract_delivery_notes] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_sdn_code] UNIQUE NONCLUSTERED 
(
	[delivery_note_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[subcontract_delivery_notes]') AND name = N'IX_sdn_overdue')
CREATE NONCLUSTERED INDEX [IX_sdn_overdue] ON [commercial].[subcontract_delivery_notes]
(
	[expected_return_at] ASC
)
WHERE (([status] IN ('sent', 'at_supplier', 'in_process', 'returning')) AND [actual_return_at] IS NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[subcontract_delivery_notes]') AND name = N'IX_sdn_supplier_status')
CREATE NONCLUSTERED INDEX [IX_sdn_supplier_status] ON [commercial].[subcontract_delivery_notes]
(
	[supplier_id] ASC,
	[status] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[subcontract_delivery_notes]') AND name = N'IX_subcontract_delivery_notes_from_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_subcontract_delivery_notes_from_company_id_fk] ON [commercial].[subcontract_delivery_notes]
(
	[from_company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[subcontract_delivery_notes]') AND name = N'IX_subcontract_delivery_notes_related_die_id_fk')
CREATE NONCLUSTERED INDEX [IX_subcontract_delivery_notes_related_die_id_fk] ON [commercial].[subcontract_delivery_notes]
(
	[related_die_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[subcontract_delivery_notes]') AND name = N'IX_subcontract_delivery_notes_related_wo_id_fk')
CREATE NONCLUSTERED INDEX [IX_subcontract_delivery_notes_related_wo_id_fk] ON [commercial].[subcontract_delivery_notes]
(
	[related_wo_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF_sdn_id]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[subcontract_delivery_notes] ADD  CONSTRAINT [DF_sdn_id]  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF_sdn_status]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[subcontract_delivery_notes] ADD  CONSTRAINT [DF_sdn_status]  DEFAULT ('created') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF_sdn_intl]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[subcontract_delivery_notes] ADD  CONSTRAINT [DF_sdn_intl]  DEFAULT ((0)) FOR [is_international]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF_sdn_at]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[subcontract_delivery_notes] ADD  CONSTRAINT [DF_sdn_at]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_sdn_company]') AND parent_object_id = OBJECT_ID(N'[commercial].[subcontract_delivery_notes]'))
ALTER TABLE [commercial].[subcontract_delivery_notes]  WITH CHECK ADD  CONSTRAINT [FK_sdn_company] FOREIGN KEY([from_company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_sdn_company]') AND parent_object_id = OBJECT_ID(N'[commercial].[subcontract_delivery_notes]'))
ALTER TABLE [commercial].[subcontract_delivery_notes] CHECK CONSTRAINT [FK_sdn_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_sdn_die]') AND parent_object_id = OBJECT_ID(N'[commercial].[subcontract_delivery_notes]'))
ALTER TABLE [commercial].[subcontract_delivery_notes]  WITH CHECK ADD  CONSTRAINT [FK_sdn_die] FOREIGN KEY([related_die_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_sdn_die]') AND parent_object_id = OBJECT_ID(N'[commercial].[subcontract_delivery_notes]'))
ALTER TABLE [commercial].[subcontract_delivery_notes] CHECK CONSTRAINT [FK_sdn_die]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_sdn_supplier]') AND parent_object_id = OBJECT_ID(N'[commercial].[subcontract_delivery_notes]'))
ALTER TABLE [commercial].[subcontract_delivery_notes]  WITH CHECK ADD  CONSTRAINT [FK_sdn_supplier] FOREIGN KEY([supplier_id])
REFERENCES [master].[suppliers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_sdn_supplier]') AND parent_object_id = OBJECT_ID(N'[commercial].[subcontract_delivery_notes]'))
ALTER TABLE [commercial].[subcontract_delivery_notes] CHECK CONSTRAINT [FK_sdn_supplier]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_subcontract_delivery_notes_related_wo_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[subcontract_delivery_notes]'))
ALTER TABLE [commercial].[subcontract_delivery_notes]  WITH CHECK ADD  CONSTRAINT [FK_subcontract_delivery_notes_related_wo_id] FOREIGN KEY([related_wo_id])
REFERENCES [maintenance].[work_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_subcontract_delivery_notes_related_wo_id]') AND parent_object_id = OBJECT_ID(N'[commercial].[subcontract_delivery_notes]'))
ALTER TABLE [commercial].[subcontract_delivery_notes] CHECK CONSTRAINT [FK_subcontract_delivery_notes_related_wo_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_sdn_json]') AND parent_object_id = OBJECT_ID(N'[commercial].[subcontract_delivery_notes]'))
ALTER TABLE [commercial].[subcontract_delivery_notes]  WITH CHECK ADD  CONSTRAINT [CK_sdn_json] CHECK  (([items_json] IS NULL OR isjson([items_json])=(1)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_sdn_json]') AND parent_object_id = OBJECT_ID(N'[commercial].[subcontract_delivery_notes]'))
ALTER TABLE [commercial].[subcontract_delivery_notes] CHECK CONSTRAINT [CK_sdn_json]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_sdn_process]') AND parent_object_id = OBJECT_ID(N'[commercial].[subcontract_delivery_notes]'))
ALTER TABLE [commercial].[subcontract_delivery_notes]  WITH CHECK ADD  CONSTRAINT [CK_sdn_process] CHECK  (([process_type]='other' OR [process_type]='testing' OR [process_type]='assembly' OR [process_type]='painting' OR [process_type]='machining_external' OR [process_type]='sharpening' OR [process_type]='coating' OR [process_type]='heat_treatment'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_sdn_process]') AND parent_object_id = OBJECT_ID(N'[commercial].[subcontract_delivery_notes]'))
ALTER TABLE [commercial].[subcontract_delivery_notes] CHECK CONSTRAINT [CK_sdn_process]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_sdn_status]') AND parent_object_id = OBJECT_ID(N'[commercial].[subcontract_delivery_notes]'))
ALTER TABLE [commercial].[subcontract_delivery_notes]  WITH CHECK ADD  CONSTRAINT [CK_sdn_status] CHECK  (([status]='closed' OR [status]='rejected' OR [status]='accepted' OR [status]='delivered' OR [status]='returning' OR [status]='in_process' OR [status]='at_supplier' OR [status]='sent' OR [status]='created'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_sdn_status]') AND parent_object_id = OBJECT_ID(N'[commercial].[subcontract_delivery_notes]'))
ALTER TABLE [commercial].[subcontract_delivery_notes] CHECK CONSTRAINT [CK_sdn_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_subcontract_delivery_notes_cost_actual_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[subcontract_delivery_notes]'))
ALTER TABLE [commercial].[subcontract_delivery_notes]  WITH CHECK ADD  CONSTRAINT [CK_subcontract_delivery_notes_cost_actual_eur_nonneg] CHECK  (([cost_actual_eur] IS NULL OR [cost_actual_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_subcontract_delivery_notes_cost_actual_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[subcontract_delivery_notes]'))
ALTER TABLE [commercial].[subcontract_delivery_notes] CHECK CONSTRAINT [CK_subcontract_delivery_notes_cost_actual_eur_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_subcontract_delivery_notes_cost_estimated_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[subcontract_delivery_notes]'))
ALTER TABLE [commercial].[subcontract_delivery_notes]  WITH CHECK ADD  CONSTRAINT [CK_subcontract_delivery_notes_cost_estimated_eur_nonneg] CHECK  (([cost_estimated_eur] IS NULL OR [cost_estimated_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_subcontract_delivery_notes_cost_estimated_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[commercial].[subcontract_delivery_notes]'))
ALTER TABLE [commercial].[subcontract_delivery_notes] CHECK CONSTRAINT [CK_subcontract_delivery_notes_cost_estimated_eur_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[supplier_milestone_events]') AND type in (N'U'))
BEGIN
CREATE TABLE [commercial].[supplier_milestone_events](
	[id] [uniqueidentifier] NOT NULL,
	[delivery_note_id] [uniqueidentifier] NULL,
	[supplier_id] [uniqueidentifier] NOT NULL,
	[milestone_type] [nvarchar](40) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[milestone_at] [datetime2](7) NOT NULL,
	[location] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[evidence_url] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[ingested_from] [nvarchar](40) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NOT NULL,
 CONSTRAINT [PK_supplier_milestone_events] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[supplier_milestone_events]') AND name = N'IX_sme_dn')
CREATE NONCLUSTERED INDEX [IX_sme_dn] ON [commercial].[supplier_milestone_events]
(
	[delivery_note_id] ASC,
	[milestone_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[supplier_milestone_events]') AND name = N'IX_supplier_milestone_events_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_supplier_milestone_events_company_id_fk] ON [commercial].[supplier_milestone_events]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[commercial].[supplier_milestone_events]') AND name = N'IX_supplier_milestone_events_supplier_id_fk')
CREATE NONCLUSTERED INDEX [IX_supplier_milestone_events_supplier_id_fk] ON [commercial].[supplier_milestone_events]
(
	[supplier_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF_sme_id]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[supplier_milestone_events] ADD  CONSTRAINT [DF_sme_id]  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[commercial].[DF_sme_at]') AND type = 'D')
BEGIN
ALTER TABLE [commercial].[supplier_milestone_events] ADD  CONSTRAINT [DF_sme_at]  DEFAULT (sysutcdatetime()) FOR [milestone_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_sme_company]') AND parent_object_id = OBJECT_ID(N'[commercial].[supplier_milestone_events]'))
ALTER TABLE [commercial].[supplier_milestone_events]  WITH CHECK ADD  CONSTRAINT [FK_sme_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_sme_company]') AND parent_object_id = OBJECT_ID(N'[commercial].[supplier_milestone_events]'))
ALTER TABLE [commercial].[supplier_milestone_events] CHECK CONSTRAINT [FK_sme_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_sme_dn]') AND parent_object_id = OBJECT_ID(N'[commercial].[supplier_milestone_events]'))
ALTER TABLE [commercial].[supplier_milestone_events]  WITH CHECK ADD  CONSTRAINT [FK_sme_dn] FOREIGN KEY([delivery_note_id])
REFERENCES [commercial].[subcontract_delivery_notes] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_sme_dn]') AND parent_object_id = OBJECT_ID(N'[commercial].[supplier_milestone_events]'))
ALTER TABLE [commercial].[supplier_milestone_events] CHECK CONSTRAINT [FK_sme_dn]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_sme_supplier]') AND parent_object_id = OBJECT_ID(N'[commercial].[supplier_milestone_events]'))
ALTER TABLE [commercial].[supplier_milestone_events]  WITH CHECK ADD  CONSTRAINT [FK_sme_supplier] FOREIGN KEY([supplier_id])
REFERENCES [master].[suppliers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[commercial].[FK_sme_supplier]') AND parent_object_id = OBJECT_ID(N'[commercial].[supplier_milestone_events]'))
ALTER TABLE [commercial].[supplier_milestone_events] CHECK CONSTRAINT [FK_sme_supplier]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_sme_type]') AND parent_object_id = OBJECT_ID(N'[commercial].[supplier_milestone_events]'))
ALTER TABLE [commercial].[supplier_milestone_events]  WITH CHECK ADD  CONSTRAINT [CK_sme_type] CHECK  (([milestone_type]='closed' OR [milestone_type]='delivered_to_paver' OR [milestone_type]='arrived_destination' OR [milestone_type]='shipped_back' OR [milestone_type]='quality_failed' OR [milestone_type]='quality_passed' OR [milestone_type]='process_completed' OR [milestone_type]='process_started' OR [milestone_type]='arrived_supplier' OR [milestone_type]='customs_out' OR [milestone_type]='customs_in' OR [milestone_type]='shipped'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[commercial].[CK_sme_type]') AND parent_object_id = OBJECT_ID(N'[commercial].[supplier_milestone_events]'))
ALTER TABLE [commercial].[supplier_milestone_events] CHECK CONSTRAINT [CK_sme_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[commercial].[trg_audit_commercial_supplier_milestone_events]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [commercial].[trg_audit_commercial_supplier_milestone_events] ON [commercial].[supplier_milestone_events]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''commercial.supplier_milestone_events'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [commercial].[supplier_milestone_events] ENABLE TRIGGER [trg_audit_commercial_supplier_milestone_events]
GO

-- ##### VISTAS (14) — IF NOT EXISTS #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[commercial].[v_claim_traceability]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW commercial.v_claim_traceability AS
SELECT
  cc.id                AS claim_id,
  cc.company_id,
  cc.claim_code,
  cc.title             AS claim_title,
  cc.severity,
  cc.status            AS claim_status,
  cc.defect_type,
  cc.quantity_affected,
  cc.cost_total_eur    AS claim_cost_eur,
  -- Customer
  cust.customer_name,
  cust.customer_code,
  -- Order
  co.order_code,
  co.quantity          AS order_quantity,
  -- Delivery
  dn.delivery_code,
  dn.lot_code,
  -- Manufacturing Order
  mo.of_number,
  mo.die_id,
  mo.assigned_to       AS operator_id,
  mo.parts_produced,
  mo.parts_ok,
  mo.parts_nok,
  -- NC & 8D
  cc.nc_id,
  cc.eight_d_id,
  cc.root_cause,
  cc.corrective_action,
  cc.response_date,
  cc.created_at
FROM commercial.client_claims cc
  JOIN engineering.customers cust ON cust.id = cc.customer_id
  LEFT JOIN commercial.client_orders co ON co.id = cc.order_id
  LEFT JOIN commercial.delivery_notes dn ON dn.id = cc.delivery_note_id
  LEFT JOIN maintenance.manufacturing_orders mo ON mo.id = cc.of_id
WHERE cc.is_active = 1;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[commercial].[v_cost_variance]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW commercial.v_cost_variance AS
  SELECT *, (total_real_eur - total_estimated_eur) AS variance_eur
  FROM commercial.cost_estimates WHERE is_active = 1' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[commercial].[v_inter_company_summary]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW commercial.v_inter_company_summary AS
SELECT 
    mo.owner_company_id, 
    mo.producer_company_id,
    COUNT(*) as total_ofs,
    SUM(CASE WHEN mo.status = ''completed'' THEN 1 ELSE 0 END) as completed,
    SUM(CASE WHEN mo.status = ''in_progress'' THEN 1 ELSE 0 END) as in_progress
FROM maintenance.manufacturing_orders mo
WHERE mo.owner_company_id IS NOT NULL AND mo.producer_company_id IS NOT NULL
GROUP BY mo.owner_company_id, mo.producer_company_id
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[commercial].[v_margin_by_company]'))
EXEC dbo.sp_executesql @statement = N'
/* [C1] Fix cartesian join â€” cada factura interna pertenece a from_company_id o to_company_id */
CREATE   VIEW commercial.v_margin_by_company AS
SELECT
    c.id AS company_id,
    c.name,
    COUNT(DISTINCT ii.id) AS internal_invoices,
    ISNULL(SUM(ii.quantity * ii.unit_price_eur), 0) AS total_internal_eur
FROM box00_adn.companies c
LEFT JOIN commercial.internal_invoices ii
    ON (ii.from_company_id = c.id OR ii.to_company_id = c.id)
    AND ii.is_active = 1
GROUP BY c.id, c.name;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[commercial].[v_order_profitability_auto]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW commercial.v_order_profitability_auto AS
SELECT
    co.id               AS order_id,
    co.order_code,
    co.customer_id,
    c.customer_name,
    co.quantity,
    co.unit_price_eur,
    co.total_eur        AS order_total_eur,
    ISNULL(inv_agg.total_revenue_eur, 0)     AS revenue_eur,
    ISNULL(nc_agg.total_nc_cost_eur, 0)      AS cost_quality_eur,
    ISNULL(ext_agg.total_external_cost_eur, 0) AS cost_subcontract_eur,
    ISNULL(inv_agg.total_revenue_eur, 0)
      - ISNULL(nc_agg.total_nc_cost_eur, 0)
      - ISNULL(ext_agg.total_external_cost_eur, 0) AS gross_margin_eur,
    CASE
        WHEN ISNULL(inv_agg.total_revenue_eur, 0) > 0
        THEN ROUND(
            (ISNULL(inv_agg.total_revenue_eur, 0)
             - ISNULL(nc_agg.total_nc_cost_eur, 0)
             - ISNULL(ext_agg.total_external_cost_eur, 0))
            / inv_agg.total_revenue_eur * 100, 2)
        ELSE 0
    END AS margin_pct,
    co.created_at AS order_date
FROM commercial.client_orders co
JOIN engineering.customers c ON c.id = co.customer_id
LEFT JOIN (
    SELECT order_id, SUM(total_eur) AS total_revenue_eur
    FROM commercial.invoices
    WHERE is_active = 1 AND status <> ''anulada''
    GROUP BY order_id
) inv_agg ON inv_agg.order_id = co.id
LEFT JOIN (
    SELECT source_of_id, SUM(ISNULL(cost_total_eur, 0)) AS total_nc_cost_eur
    FROM quality.non_conformities
    WHERE is_active = 1
    GROUP BY source_of_id
) nc_agg ON nc_agg.source_of_id = co.of_id
LEFT JOIN (
    SELECT wo.die_id, SUM(ISNULL(woo.external_cost_eur, 0)) AS total_external_cost_eur
    FROM maintenance.work_orders wo
    JOIN maintenance.work_order_operations woo ON woo.work_order_id = wo.id
    WHERE wo.is_active = 1 AND woo.is_external = 1
    GROUP BY wo.die_id
) ext_agg ON ext_agg.die_id = co.die_id
WHERE co.is_active = 1
    ' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[commercial].[v_order_status]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW commercial.v_order_status AS
SELECT
    o.order_number, o.status, o.order_date,
    o.order_value_eur, o.requested_delivery, o.confirmed_delivery, o.actual_delivery,
    o.customer_po_number,
    c.customer_name, c.customer_code,
    p.internal_code AS product_code,
    d.die_number,
    q.quotation_number,
    CONCAT(sr.first_name, '' '', sr.last_name) AS comercial,
    CONCAT(pm.first_name, '' '', pm.last_name) AS project_manager,
    DATEDIFF(DAY, o.order_date, ISNULL(o.actual_delivery, GETDATE())) AS dias_transcurridos,
    comp.name AS empresa
FROM commercial.orders o
JOIN engineering.customers c ON c.id = o.customer_id
JOIN box00_adn.companies comp ON comp.id = o.company_id
LEFT JOIN engineering.products p ON p.id = o.product_id
LEFT JOIN engineering.dies d ON d.id = o.die_id
LEFT JOIN commercial.quotations q ON q.id = o.quotation_id
LEFT JOIN box00_adn.staff sr ON sr.id = o.sales_rep_id
LEFT JOIN box00_adn.staff pm ON pm.id = o.project_manager_id
WHERE o.is_active = 1;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[commercial].[v_order_tracking]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW commercial.v_order_tracking AS
SELECT
  co.id                AS order_id,
  co.company_id,
  co.order_code,
  co.customer_id,
  c.customer_name,
  c.customer_code,
  co.quantity,
  co.unit_price_eur,
  co.total_eur,
  co.delivery_date,
  co.status            AS order_status,
  co.of_id,
  mo.status            AS production_status,
  mo.parts_produced,
  mo.parts_ok,
  (SELECT COUNT(*) FROM commercial.delivery_notes dn WHERE dn.order_id = co.id AND dn.is_active = 1) AS delivery_count,
  (SELECT SUM(dn.quantity_delivered) FROM commercial.delivery_notes dn WHERE dn.order_id = co.id AND dn.is_active = 1) AS total_delivered,
  (SELECT MAX(dn.status) FROM commercial.delivery_notes dn WHERE dn.order_id = co.id AND dn.is_active = 1) AS last_delivery_status,
  (SELECT COUNT(*) FROM commercial.invoices inv WHERE inv.order_id = co.id AND inv.is_active = 1) AS invoice_count,
  (SELECT SUM(inv.paid_amount_eur) FROM commercial.invoices inv WHERE inv.order_id = co.id AND inv.is_active = 1 AND inv.status = ''cobrada'') AS total_paid_eur,
  (SELECT MAX(inv.status) FROM commercial.invoices inv WHERE inv.order_id = co.id AND inv.is_active = 1) AS last_invoice_status,
  co.created_at
FROM commercial.client_orders co
  JOIN engineering.customers c ON c.id = co.customer_id
  LEFT JOIN maintenance.manufacturing_orders mo ON mo.id = co.of_id
WHERE co.is_active = 1;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[commercial].[v_payment_aging]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW commercial.v_payment_aging AS
  SELECT i.id AS invoice_id, i.company_id, i.customer_id, i.invoice_code,
    COALESCE(i.total_amount_eur, i.total_eur) AS total_eur,
    COALESCE(i.paid_amount_eur,0) + COALESCE((SELECT SUM(pe.amount_eur) FROM commercial.payment_entries pe WHERE pe.invoice_id = i.id),0) AS paid_eur,
    COALESCE(i.total_amount_eur, i.total_eur) - (COALESCE(i.paid_amount_eur,0) + COALESCE((SELECT SUM(pe.amount_eur) FROM commercial.payment_entries pe WHERE pe.invoice_id = i.id),0)) AS remaining_eur,
    DATEDIFF(day, i.invoice_date, CAST(SYSUTCDATETIME() AS DATE)) AS days_since_invoice,
    CASE WHEN DATEDIFF(day, i.invoice_date, CAST(SYSUTCDATETIME() AS DATE)) <= 30 THEN N''al_dia''
         WHEN DATEDIFF(day, i.invoice_date, CAST(SYSUTCDATETIME() AS DATE)) <= 60 THEN N''30_60_dias''
         WHEN DATEDIFF(day, i.invoice_date, CAST(SYSUTCDATETIME() AS DATE)) <= 90 THEN N''60_90_dias''
         ELSE N''mas_90_dias'' END AS aging_bucket
  FROM commercial.invoices i WHERE i.is_active = 1' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[commercial].[v_profitability_by_customer]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW commercial.v_profitability_by_customer AS
SELECT
  co.customer_id,
  c.customer_name,
  c.customer_code,
  co.company_id,
  COUNT(DISTINCT co.id)             AS order_count,
  SUM(pa.revenue_eur)               AS total_revenue_eur,
  SUM(pa.cost_total_eur)            AS total_cost_eur,
  SUM(pa.margin_eur)                AS total_margin_eur,
  CASE WHEN SUM(pa.revenue_eur) > 0
       THEN SUM(pa.margin_eur) / SUM(pa.revenue_eur) * 100.0
       ELSE 0 END                   AS avg_margin_pct,
  (SELECT COUNT(*) FROM commercial.client_claims cc WHERE cc.customer_id = co.customer_id AND cc.is_active = 1) AS claim_count
FROM commercial.client_orders co
  JOIN engineering.customers c ON c.id = co.customer_id
  LEFT JOIN commercial.profitability_analysis pa ON pa.order_id = co.id
WHERE co.is_active = 1
GROUP BY co.customer_id, c.customer_name, c.customer_code, co.company_id;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[commercial].[v_profitability_by_product]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW commercial.v_profitability_by_product AS
SELECT
  co.product_id,
  p.name                            AS product_name,
  p.internal_code                   AS product_code,
  co.company_id,
  COUNT(DISTINCT co.id)             AS order_count,
  SUM(co.quantity)                  AS total_quantity,
  SUM(pa.revenue_eur)               AS total_revenue_eur,
  SUM(pa.cost_total_eur)            AS total_cost_eur,
  SUM(pa.margin_eur)                AS total_margin_eur,
  CASE WHEN SUM(pa.revenue_eur) > 0
       THEN SUM(pa.margin_eur) / SUM(pa.revenue_eur) * 100.0
       ELSE 0 END                   AS avg_margin_pct
FROM commercial.client_orders co
  LEFT JOIN engineering.products p ON p.id = co.product_id
  LEFT JOIN commercial.profitability_analysis pa ON pa.order_id = co.id
WHERE co.is_active = 1 AND co.product_id IS NOT NULL
GROUP BY co.product_id, p.name, p.internal_code, co.company_id;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[commercial].[v_project_360]'))
EXEC dbo.sp_executesql @statement = N'
/* ---------------------------------------------------------------------------
   [9] commercial.v_project_360 â€” expose company_id so handler RLS filter works
   Original def preserved verbatim; only p.company_id added.
   --------------------------------------------------------------------------- */
CREATE   VIEW commercial.v_project_360 AS
SELECT
    p.id AS project_id,
    p.company_id,                                   -- ADDED (RLS key)
    p.project_code,
    p.project_name,
    p.status AS project_status,
    p.priority,
    c.customer_name,
    q.quotation_number,
    q.piece_price_eur,
    q.die_price_eur,
    p.annual_volume_confirmed,
    p.sop_date,
    p.eop_date,
    p.risk_level,
    (SELECT COUNT(*) FROM commercial.project_milestones m WHERE m.project_id = p.id) AS total_milestones,
    (SELECT COUNT(*) FROM commercial.project_milestones m WHERE m.project_id = p.id AND m.status = ''completed'') AS completed_milestones,
    (SELECT COUNT(*) FROM quality.customer_claims cc WHERE cc.project_id = p.id AND cc.status != ''closed'') AS open_claims,
    (SELECT COUNT(*) FROM engineering.tryout_sessions ts WHERE ts.project_id = p.id) AS tryout_count,
    (SELECT TOP 1 ts.overall_result FROM engineering.tryout_sessions ts WHERE ts.project_id = p.id ORDER BY ts.tryout_number DESC) AS last_tryout_result,
    p.created_at
FROM commercial.projects p
LEFT JOIN engineering.customers c ON p.customer_id = c.id
LEFT JOIN commercial.quotations q ON p.quotation_id = q.id
WHERE p.is_active = 1;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[commercial].[v_project_workload]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW commercial.v_project_workload AS
SELECT
    p.id AS project_id,
    p.project_code,
    p.project_name,
    p.status,
    c.customer_name,
    -- Hitos
    (SELECT COUNT(*) FROM commercial.project_milestones m WHERE m.project_id = p.id AND m.status = ''completed'') AS milestones_done,
    (SELECT COUNT(*) FROM commercial.project_milestones m WHERE m.project_id = p.id) AS milestones_total,
    -- Tareas pendientes por departamento
    (SELECT COUNT(*) FROM maintenance.task_queue tq WHERE tq.task_title LIKE ''%'' + p.project_name + ''%'' AND tq.status NOT IN (''completed'',''cancelled'')) AS tasks_pending,
    (SELECT COUNT(*) FROM maintenance.task_queue tq WHERE tq.task_title LIKE ''%'' + p.project_name + ''%'' AND tq.status = ''completed'') AS tasks_done,
    -- Modificaciones troquel activas
    (SELECT COUNT(*) FROM engineering.die_modifications dm WHERE dm.project_id = p.id AND dm.status NOT IN (''completed'',''cancelled'')) AS active_modifications,
    -- Incidencias calidad troquel abiertas
    (SELECT COUNT(*) FROM quality.die_quality_incidents dqi WHERE dqi.project_id = p.id AND dqi.status != ''closed'') AS open_quality_incidents,
    p.created_at
FROM commercial.projects p
LEFT JOIN engineering.customers c ON p.customer_id = c.id
WHERE p.is_active = 1;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[commercial].[v_quotation_pipeline]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW commercial.v_quotation_pipeline AS
SELECT
    q.quotation_number, q.revision, q.status,
    q.quotation_type, q.quotation_date, q.valid_until,
    q.estimated_cost_eur, q.selling_price_eur, q.margin_pct,
    q.dna_match_score,
    q.annual_volume, q.material_spec,
    c.customer_name, c.customer_code, c.country AS customer_country,
    p.internal_code AS product_code, p.name AS product_name,
    CONCAT(s.first_name, '' '', s.last_name) AS comercial,
    d.die_number AS dna_match_die,
    comp.name AS empresa,
    CASE
        WHEN q.status = ''expirada'' OR q.valid_until < CAST(GETDATE() AS DATE) THEN ''expirada''
        WHEN q.status IN (''ganada'',''perdida'',''cancelada'') THEN q.status
        ELSE q.status
    END AS estado_real,
    (SELECT COUNT(*) FROM commercial.quotation_lines ql WHERE ql.quotation_id = q.id AND ql.is_active = 1) AS num_lineas,
    (SELECT SUM(ql2.total_cost_eur) FROM commercial.quotation_lines ql2 WHERE ql2.quotation_id = q.id AND ql2.is_active = 1) AS coste_lineas
FROM commercial.quotations q
JOIN engineering.customers c ON c.id = q.customer_id
JOIN box00_adn.companies comp ON comp.id = q.company_id
LEFT JOIN engineering.products p ON p.id = q.product_id
LEFT JOIN box00_adn.staff s ON s.id = q.sales_rep_id
LEFT JOIN engineering.dies d ON d.id = q.dna_match_die_id
WHERE q.is_active = 1;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[commercial].[v_sales_pipeline]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW commercial.v_sales_pipeline AS
SELECT
  o.company_id,
  o.status,
  COUNT(*)                          AS count_opportunities,
  SUM(o.estimated_value_eur)        AS total_estimated_eur,
  AVG(o.estimated_value_eur)        AS avg_estimated_eur,
  SUM(o.estimated_annual_volume)    AS total_annual_volume,
  c.customer_name,
  c.customer_code,
  -- Conversion rate: adjudicada / total active
  CAST(
    SUM(CASE WHEN o.status = ''adjudicada'' THEN 1 ELSE 0 END) * 100.0 /
    NULLIF(COUNT(*), 0)
  AS DECIMAL(5,2)) AS conversion_rate_pct
FROM commercial.opportunities o
  JOIN engineering.customers c ON c.id = o.customer_id
WHERE o.is_active = 1
GROUP BY o.company_id, o.status, c.customer_name, c.customer_code;
' 
GO

-- ##### FUNCIONES (0) — IF NOT EXISTS #####
GO

-- ##### PROCEDIMIENTOS (4) — CREATE OR ALTER #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

-- =============================================================================
-- SP 2: commercial.sp_charge_nonquality_to_production
-- =============================================================================
-- Para un incidente OF (of_incident) cuya root_cause_category sea 'man' o
-- 'operator_error-like' (negligencia de operario), crea:
--   a) commercial.internal_invoices  â†’ cargo del coste al departamento ProducciÃ³n
--   b) nexus.cost_imputations        â†’ imputa de DEPT-PROD a ningÃºn proveedor
--      (de_depto_prod â†’ DEPT-PROD mismo, como coste de no-calidad interno)
-- El marcador "NEGLIGENCIA" va en concept/notes, NUNCA en created_by.
-- =============================================================================

CREATE OR ALTER PROCEDURE commercial.sp_charge_nonquality_to_production
    @of_incident_id         UNIQUEIDENTIFIER,   -- FK maintenance.of_incidents.id
    @created_by_staff_id    UNIQUEIDENTIFIER,   -- FK box00_adn.staff (quien ejecuta)
    @created_by_user_id     UNIQUEIDENTIFIER,   -- FK dome_iam.users  (para cost_imputation)
    @company_id             UNIQUEIDENTIFIER,   -- company de contexto
    @is_demo_data           BIT = 1,            -- FAIL-SAFE
    @invoice_id_out         UNIQUEIDENTIFIER = NULL OUTPUT,
    @imputation_id_out      UNIQUEIDENTIFIER = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    -- -------------------------------------------------------------------------
    -- Validaciones FK
    -- -------------------------------------------------------------------------
    IF @of_incident_id IS NULL
        THROW 50010, 'sp_charge_nonquality_to_production: @of_incident_id es obligatorio.', 1;

    IF @created_by_staff_id IS NULL
        THROW 50011, 'sp_charge_nonquality_to_production: @created_by_staff_id es obligatorio.', 1;

    IF @created_by_user_id IS NULL
        THROW 50012, 'sp_charge_nonquality_to_production: @created_by_user_id es obligatorio.', 1;

    -- Validar staff
    IF NOT EXISTS (SELECT 1 FROM box00_adn.staff WHERE id = @created_by_staff_id AND is_active = 1)
        THROW 50013, 'sp_charge_nonquality_to_production: @created_by_staff_id no existe en staff activos.', 1;

    -- Validar user
    IF NOT EXISTS (SELECT 1 FROM dome_iam.users WHERE id = @created_by_user_id AND is_active = 1)
        THROW 50014, 'sp_charge_nonquality_to_production: @created_by_user_id no existe en users activos.', 1;

    -- -------------------------------------------------------------------------
    -- Obtener datos del incidente
    -- -------------------------------------------------------------------------
    DECLARE @cost_impact         DECIMAL(9,2);
    DECLARE @root_cause_category VARCHAR(30);
    DECLARE @of_id               UNIQUEIDENTIFIER;
    DECLARE @incident_description NVARCHAR(MAX);

    SELECT
        @cost_impact          = oi.cost_impact,
        @root_cause_category  = oi.root_cause_category,
        @of_id                = oi.of_id,
        @incident_description = oi.description
    FROM maintenance.of_incidents oi
    WHERE oi.id        = @of_incident_id
      AND oi.is_active = 1;

    IF @of_id IS NULL
        THROW 50015, 'sp_charge_nonquality_to_production: of_incident no encontrado o inactivo.', 1;

    -- Validar que root_cause_category sea del CHECK real: man/machine/material/method/environment/measurement
    IF @root_cause_category NOT IN ('man', 'machine', 'material', 'method', 'environment', 'measurement')
        THROW 50016, 'sp_charge_nonquality_to_production: root_cause_category fuera del CHECK vÃ¡lido (man/machine/material/method/environment/measurement).', 1;

    -- Para no-calidad por negligencia el root_cause_category DEBE ser 'man'
    IF @root_cause_category <> 'man'
        THROW 50017, 'sp_charge_nonquality_to_production: este SP aplica a incidentes con root_cause_category=''man'' (negligencia operario). Para otras categorÃ­as usar el SP correspondiente.', 1;

    IF ISNULL(@cost_impact, 0) <= 0
        THROW 50018, 'sp_charge_nonquality_to_production: cost_impact debe ser > 0 para generar cargo.', 1;

    -- -------------------------------------------------------------------------
    -- Departamentos para esta company
    -- -------------------------------------------------------------------------
    DECLARE @dept_prod UNIQUEIDENTIFIER;
    SELECT TOP 1 @dept_prod = id
    FROM   box00_adn.departments
    WHERE  code = 'DEPT-PROD' AND company_id = @company_id AND is_active = 1;

    IF @dept_prod IS NULL
        THROW 50019, 'sp_charge_nonquality_to_production: departamento DEPT-PROD no encontrado para esta company.', 1;

    -- -------------------------------------------------------------------------
    -- Generar invoice_code correlativo: FI-YYYY-NNN
    -- -------------------------------------------------------------------------
    DECLARE @now DATETIME2 = SYSDATETIME();
    DECLARE @year_str VARCHAR(4) = FORMAT(@now, 'yyyy');

    DECLARE @max_seq INT;
    SELECT @max_seq = ISNULL(MAX(
        TRY_CAST(
            SUBSTRING(invoice_code, 9, LEN(invoice_code))
            AS INT)
        ), 0)
    FROM commercial.internal_invoices
    WHERE invoice_code LIKE 'FI-' + @year_str + '-%';

    DECLARE @next_seq     INT  = @max_seq + 1;
    DECLARE @invoice_code VARCHAR(30) = 'FI-' + @year_str + '-' + RIGHT('000' + CAST(@next_seq AS VARCHAR(3)), 3);

    -- -------------------------------------------------------------------------
    -- Concept: incluir marcador NEGLIGENCIA en texto (NO en created_by)
    -- -------------------------------------------------------------------------
    DECLARE @concept NVARCHAR(1000);
    SET @concept = N'Cargo no-calidad [NEGLIGENCIA OPERARIO] â€” Incidente OF ' +
                   CAST(@of_incident_id AS NVARCHAR(36)) +
                   N' | root_cause: man | importe: ' +
                   CAST(@cost_impact AS NVARCHAR(20)) + N' EUR';

    -- -------------------------------------------------------------------------
    -- INSERT commercial.internal_invoices
    -- total_eur es COLUMNA COMPUTED: quantity*unit_price_eur â†’ NO se inserta.
    -- SQL Server la autocalcula tras insertar quantity y unit_price_eur.
    -- -------------------------------------------------------------------------
    SET @invoice_id_out = NEWID();

    INSERT INTO commercial.internal_invoices (
        id,
        invoice_code,
        of_id,
        concept,
        quantity,
        unit_price_eur,
        -- total_eur OMITIDA: columna computed (quantity*unit_price_eur), error 271 si se inserta
        status,
        notes,
        created_at,
        created_by,        -- uniqueidentifier FK box00_adn.staff
        is_active,
        company_id,
        transfer_price_eur,
        is_at_cost,
        is_demo_data
    )
    VALUES (
        @invoice_id_out,
        @invoice_code,
        @of_id,
        @concept,
        1,
        @cost_impact,
        -- total_eur no va aquÃ­ (computed)
        'borrador',
        N'Generado automÃ¡ticamente por sp_charge_nonquality_to_production. ' +
        N'DescripciÃ³n incidente: ' + ISNULL(LEFT(@incident_description, 300), N'N/A'),
        @now,
        @created_by_staff_id,  -- uniqueidentifier correcto
        1,
        @company_id,
        @cost_impact,
        1,       -- is_at_cost = precio de coste real
        @is_demo_data
    );

    -- -------------------------------------------------------------------------
    -- Generar imputation_number correlativo: IMP-YYYY-NNN
    -- -------------------------------------------------------------------------
    DECLARE @max_imp_seq INT;
    SELECT @max_imp_seq = ISNULL(MAX(
        TRY_CAST(
            SUBSTRING(imputation_number, LEN('IMP-' + @year_str + '-') + 1, LEN(imputation_number))
            AS INT)
        ), 0)
    FROM nexus.cost_imputations
    WHERE imputation_number LIKE 'IMP-' + @year_str + '-%';

    DECLARE @next_imp_seq   INT  = @max_imp_seq + 1;
    DECLARE @imp_number  VARCHAR(20) = 'IMP-' + @year_str + '-' + RIGHT('000' + CAST(@next_imp_seq AS VARCHAR(3)), 3);

    DECLARE @period VARCHAR(7) = FORMAT(@now, 'yyyy-MM');

    -- -------------------------------------------------------------------------
    -- INSERT nexus.cost_imputations
    -- (from_dept=PROD â†’ to_dept=PROD: coste de no-calidad interno)
    -- concept_category real del CHECK: 'labor' (coste humano negligencia)
    -- marcador NEGLIGENCIA va en concept (texto), NUNCA en created_by
    -- -------------------------------------------------------------------------
    SET @imputation_id_out = NEWID();

    INSERT INTO nexus.cost_imputations (
        id,
        imputation_number,
        period,
        from_dept_id,
        to_dept_id,
        concept,
        concept_category,
        amount,
        status,
        created_by,         -- uniqueidentifier FK dome_iam.users
        created_at,
        modified_at,
        is_active,
        is_demo_data
    )
    VALUES (
        @imputation_id_out,
        @imp_number,
        @period,
        @dept_prod,    -- from: ProducciÃ³n asume el coste
        @dept_prod,    -- to: mismo dpto (coste absorbido internamente)
        N'[NO-CALIDAD/NEGLIGENCIA] Coste impacto OF incidente ' +
        CAST(@of_incident_id AS NVARCHAR(36)) +
        N' â€” root_cause_category: man â€” factura ref: ' + @invoice_code,
        'labor',       -- valor real del CHECK: labor (coste de mano de obra negligente)
        @cost_impact,
        'draft',
        @created_by_user_id,   -- uniqueidentifier FK dome_iam.users
        @now,
        @now,
        1,
        @is_demo_data
    );

    -- Devolver resumen
    SELECT
        @invoice_id_out      AS invoice_id,
        @invoice_code        AS invoice_code,
        @imputation_id_out   AS imputation_id,
        @imp_number          AS imputation_number,
        @cost_impact         AS cost_eur,
        @is_demo_data        AS is_demo_data_flag;
END;

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE OR ALTER PROCEDURE commercial.sp_create_ai_quote_draft
    @source_drawing_ocr_id UNIQUEIDENTIFIER = NULL,
    @customer_request_ref  NVARCHAR(100)    = NULL,
    @ai_model              NVARCHAR(100),
    @ai_confidence_pct     DECIMAL(5,2)     = NULL,
    @proposed_quote_json   NVARCHAR(MAX),
    @estimated_cost_eur    DECIMAL(18,2)    = NULL,
    @estimated_margin_pct  DECIMAL(5,2)     = NULL,
    @company_id            UNIQUEIDENTIFIER
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        DECLARE @id UNIQUEIDENTIFIER = NEWID();
        INSERT INTO commercial.ai_quote_drafts
            (id, source_drawing_ocr_id, customer_request_ref, ai_model, ai_confidence_pct,
             proposed_quote_json, estimated_cost_eur, estimated_margin_pct, company_id)
        VALUES
            (@id, @source_drawing_ocr_id, @customer_request_ref, @ai_model, @ai_confidence_pct,
             @proposed_quote_json, @estimated_cost_eur, @estimated_margin_pct, @company_id);
        SELECT @id AS quote_draft_id;
    END TRY
    BEGIN CATCH
        INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message, params_json, company_id)
        VALUES ('commercial', 'sp_create_ai_quote_draft', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE(),
                N'{"ai_model":"' + ISNULL(@ai_model, N'null') + N'"}', @company_id);
        THROW;
    END CATCH
END;

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE OR ALTER PROCEDURE commercial.sp_create_of_from_order
    @order_id UNIQUEIDENTIFIER,
    @created_by UNIQUEIDENTIFIER = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @product_id UNIQUEIDENTIFIER, @die_id UNIQUEIDENTIFIER, @quantity INT,
            @customer_id UNIQUEIDENTIFIER, @order_code NVARCHAR(30), @order_status NVARCHAR(30),
            @existing_of_id UNIQUEIDENTIFIER, @company_id UNIQUEIDENTIFIER;

    BEGIN TRY
        -- Read with explicit lock to avoid race
        SELECT @product_id = product_id, @die_id = die_id, @quantity = quantity,
               @customer_id = customer_id, @order_code = order_code, @order_status = status,
               @existing_of_id = of_id, @company_id = company_id
        FROM commercial.client_orders WITH (UPDLOCK, HOLDLOCK)
        WHERE id = @order_id AND is_active = 1;

        IF @order_code IS NULL
            THROW 51001, 'Order not found or inactive', 1;

        IF @order_status <> 'confirmado'
            THROW 51002, 'Order must be in confirmado status', 1;

        IF @existing_of_id IS NOT NULL
            THROW 51003, 'Order already has a manufacturing order', 1;

        DECLARE @of_id UNIQUEIDENTIFIER = NEWID();
        DECLARE @ym NVARCHAR(4) = FORMAT(GETUTCDATE(), 'yyMM');
        DECLARE @next_seq INT;

        SELECT @next_seq = ISNULL(MAX(TRY_CAST(RIGHT(of_number, 3) AS INT)), 0) + 1
        FROM maintenance.manufacturing_orders
        WHERE of_number LIKE 'OF-' + @ym + '-%';

        DECLARE @of_number NVARCHAR(30) = 'OF-' + @ym + '-' + RIGHT('000' + CAST(@next_seq AS NVARCHAR), 3);

        BEGIN TRANSACTION;

        INSERT INTO maintenance.manufacturing_orders (
            id, company_id, of_number, product_id, die_id, customer_id,
            batch_size, status, priority,
            created_by, created_at, is_active
        )
        VALUES (
            @of_id, @company_id, @of_number, @product_id, @die_id, @customer_id,
            @quantity, 'planificada', 3,
            @created_by, SYSUTCDATETIME(), 1
        );

        UPDATE commercial.client_orders
        SET of_id = @of_id, status = 'en_produccion', modified_at = SYSUTCDATETIME()
        WHERE id = @order_id;

        COMMIT TRANSACTION;

        SELECT @of_id AS of_id, @of_number AS of_number, @order_code AS order_code;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;

        -- Log structured error
        INSERT INTO dbo.sp_error_log
            (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message, params_json, company_id)
        VALUES (
            'commercial', 'sp_create_of_from_order',
            ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(),
            ERROR_MESSAGE(),
            CONCAT('{"order_id":"', CAST(@order_id AS NVARCHAR(36)),
                   '","created_by":"', ISNULL(CAST(@created_by AS NVARCHAR(36)), 'null'), '"}'),
            @company_id
        );

        THROW;  -- Re-raise para que el caller sepa
    END CATCH
END;

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE OR ALTER PROCEDURE commercial.sp_dispatch_project_tasks
    @project_id UNIQUEIDENTIFIER,
    @new_status VARCHAR(30)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @company_id UNIQUEIDENTIFIER;
    DECLARE @project_name NVARCHAR(200);
    DECLARE @customer_name NVARCHAR(200);

    SELECT @company_id = p.company_id, @project_name = p.project_name,
           @customer_name = c.customer_name
    FROM commercial.projects p
    LEFT JOIN engineering.customers c ON p.customer_id = c.id
    WHERE p.id = @project_id;

    DECLARE @dept_ing UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM box00_adn.departments WHERE company_id=@company_id AND code LIKE '%ING%');
    DECLARE @dept_cal UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM box00_adn.departments WHERE company_id=@company_id AND code LIKE '%CAL%');
    DECLARE @dept_prod UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM box00_adn.departments WHERE company_id=@company_id AND code LIKE '%PROD%');
    DECLARE @dept_com UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM box00_adn.departments WHERE company_id=@company_id AND code='COM');
    DECLARE @dept_cpr UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM box00_adn.departments WHERE company_id=@company_id AND code='CPR');
    DECLARE @dept_log UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM box00_adn.departments WHERE company_id=@company_id AND code LIKE '%LOG%');
    DECLARE @dept_mnt UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM box00_adn.departments WHERE company_id=@company_id AND code LIKE '%MNT%');
    DECLARE @default_dept UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM box00_adn.departments WHERE company_id=@company_id);

    SET @dept_ing = ISNULL(@dept_ing, @default_dept);
    SET @dept_cal = ISNULL(@dept_cal, @default_dept);
    SET @dept_prod = ISNULL(@dept_prod, @default_dept);
    SET @dept_com = ISNULL(@dept_com, @default_dept);
    SET @dept_cpr = ISNULL(@dept_cpr, @default_dept);
    SET @dept_log = ISNULL(@dept_log, @default_dept);
    SET @dept_mnt = ISNULL(@dept_mnt, @default_dept);

    DECLARE @pm UNIQUEIDENTIFIER;
    SELECT @pm = project_manager_id FROM commercial.projects WHERE id = @project_id;
    IF @pm IS NULL SELECT TOP 1 @pm = id FROM box00_adn.staff WHERE is_active = 1;

    IF @new_status = 'rfq_received'
        INSERT INTO maintenance.task_queue (company_id, assigned_to, department_id, source_type, task_code, task_title, task_description, priority, estimated_minutes)
        VALUES (@company_id, @pm, @dept_com, 'planning', 'RFQ-REVIEW', 'Revisar RFQ: '+@project_name, 'Cliente '+ISNULL(@customer_name,'?')+' solicitud oferta.', 80, 60);

    IF @new_status = 'feasibility'
    BEGIN
        INSERT INTO maintenance.task_queue (company_id, assigned_to, department_id, source_type, task_code, task_title, task_description, priority, estimated_minutes)
        VALUES (@company_id, @pm, @dept_ing, 'planning', 'FEAS-STUDY', 'Estudio Factibilidad: '+@project_name, 'Evaluar geometria pieza, material, estaciones, tonelaje, riesgos.', 85, 240);
        INSERT INTO maintenance.task_queue (company_id, assigned_to, department_id, source_type, task_code, task_title, task_description, priority, estimated_minutes)
        VALUES (@company_id, @pm, @dept_cal, 'planning', 'CSR-REVIEW', 'Requisitos Cliente: '+@project_name, 'Recopilar customer_specific_requirements del cliente.', 70, 120);
    END

    IF @new_status = 'quoting'
        INSERT INTO maintenance.task_queue (company_id, assigned_to, department_id, source_type, task_code, task_title, task_description, priority, estimated_minutes)
        VALUES (@company_id, @pm, @dept_com, 'planning', 'QUOT-PREP', 'Preparar Oferta: '+@project_name, 'die_cost_breakdown + piece_cost_breakdown + risk_scenarios.', 85, 480);

    IF @new_status = 'won'
    BEGIN
        INSERT INTO maintenance.task_queue (company_id, assigned_to, department_id, source_type, task_code, task_title, task_description, priority, estimated_minutes)
        VALUES (@company_id, @pm, @dept_ing, 'planning', 'DESIGN-START', 'Disenar Troquel: '+@project_name, 'strip_design, 3D, die_station_operations, design_reviews.', 90, 2400);
        INSERT INTO maintenance.task_queue (company_id, assigned_to, department_id, source_type, task_code, task_title, task_description, priority, estimated_minutes)
        VALUES (@company_id, @pm, @dept_cpr, 'planning', 'MAT-PLAN', 'Compras Material: '+@project_name, 'purchase_requisitions aceros, consumibles.', 75, 120);
        INSERT INTO maintenance.task_queue (company_id, assigned_to, department_id, source_type, task_code, task_title, task_description, priority, estimated_minutes)
        VALUES (@company_id, @pm, @dept_cal, 'planning', 'CP-PREP', 'Plan Control: '+@project_name, 'critical_characteristics, AMFE proceso, control_plan prototype.', 80, 360);
    END

    IF @new_status = 'tooling'
        INSERT INTO maintenance.task_queue (company_id, assigned_to, department_id, source_type, task_code, task_title, task_description, priority, estimated_minutes)
        VALUES (@company_id, @pm, @dept_mnt, 'manufacturing_order', 'MFG-DIE', 'Fabricar Troquel: '+@project_name, 'Crear OF, asignar operarios, seguimiento subcontratacion.', 90, 4800);

    IF @new_status = 'tryout'
    BEGIN
        INSERT INTO maintenance.task_queue (company_id, assigned_to, department_id, source_type, task_code, task_title, task_description, priority, estimated_minutes)
        VALUES (@company_id, @pm, @dept_ing, 'planning', 'TRYOUT-PLAN', 'Planificar Tryout: '+@project_name, 'Reservar prensa, process_parameters, tryout_sessions.', 90, 480);
        INSERT INTO maintenance.task_queue (company_id, assigned_to, department_id, source_type, task_code, task_title, task_description, priority, estimated_minutes)
        VALUES (@company_id, @pm, @dept_cal, 'planning', 'MEAS-PREP', 'Medicion Tryout: '+@project_name, 'Programa medicion 3D, tryout_measurements.', 85, 240);
    END

    IF @new_status = 'ppap'
        INSERT INTO maintenance.task_queue (company_id, assigned_to, department_id, source_type, task_code, task_title, task_description, priority, estimated_minutes)
        VALUES (@company_id, @pm, @dept_cal, 'planning', 'PPAP-FULL', 'Preparar PPAP: '+@project_name, '18 elementos PPAP: design records, AMFE, control plan, MSA, SPC, dimensional.', 95, 960);

    IF @new_status = 'series'
    BEGIN
        INSERT INTO maintenance.task_queue (company_id, assigned_to, department_id, source_type, task_code, task_title, task_description, priority, estimated_minutes)
        VALUES (@company_id, @pm, @dept_prod, 'planning', 'SERIES-START', 'Produccion Serie: '+@project_name, 'production_orders, operator_instructions, SPC charts.', 90, 240);
        INSERT INTO maintenance.task_queue (company_id, assigned_to, department_id, source_type, task_code, task_title, task_description, priority, estimated_minutes)
        VALUES (@company_id, @pm, @dept_log, 'planning', 'DELIV-PLAN', 'Planificar Entregas: '+@project_name, 'delivery_schedules, packaging_specs, warehouse_locations.', 80, 120);
    END

    INSERT INTO nexus.event_bus (event_type, event_category, source_entity_type, source_entity_id, payload_json, emitted_at)
    VALUES ('project.status_changed', 'workflow', 'project', CAST(@project_id AS NVARCHAR(100)),
            '{\"new_status\":\"' + @new_status + '\",\"project\":\"' + REPLACE(ISNULL(@project_name,''),'"','') + '\"}', GETUTCDATE());
END
GO

-- ##### POLITICAS RLS (IF NOT EXISTS + EXEC) #####
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_commercial_activity_log')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_commercial_activity_log] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [commercial].[activity_log]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_commercial_ai_quote_drafts')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_commercial_ai_quote_drafts] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [commercial].[ai_quote_drafts]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_commercial_client_claims')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_commercial_client_claims] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [commercial].[client_claims]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_commercial_client_orders')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_commercial_client_orders] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [commercial].[client_orders]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_commercial_contact_roles')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_commercial_contact_roles] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [commercial].[contact_roles]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_commercial_cost_estimates')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_commercial_cost_estimates] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [commercial].[cost_estimates],
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [commercial].[cost_estimates] AFTER INSERT,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [commercial].[cost_estimates] AFTER UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [commercial].[cost_estimates] BEFORE UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [commercial].[cost_estimates] BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_commercial_customer_contacts')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_commercial_customer_contacts] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [commercial].[customer_contacts]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_commercial_delivery_notes')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_commercial_delivery_notes] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [commercial].[delivery_notes]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_commercial_die_cost_breakdown')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_commercial_die_cost_breakdown] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [commercial].[die_cost_breakdown]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_commercial_dna_match_criteria')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_commercial_dna_match_criteria] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [commercial].[dna_match_criteria]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_commercial_dna_match_results')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_commercial_dna_match_results] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [commercial].[dna_match_results]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_commercial_incidents')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_commercial_incidents] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [commercial].[incidents],
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [commercial].[incidents] AFTER INSERT,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [commercial].[incidents] AFTER UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [commercial].[incidents] BEFORE UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [commercial].[incidents] BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_commercial_internal_invoices')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_commercial_internal_invoices] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [commercial].[internal_invoices]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_commercial_invoices')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_commercial_invoices] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [commercial].[invoices]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_commercial_opportunities')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_commercial_opportunities] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [commercial].[opportunities]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_commercial_orders')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_commercial_orders] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [commercial].[orders]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_commercial_payment_entries')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_commercial_payment_entries] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [commercial].[payment_entries]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_commercial_piece_cost_breakdown')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_commercial_piece_cost_breakdown] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [commercial].[piece_cost_breakdown]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_commercial_profitability_analysis')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_commercial_profitability_analysis] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [commercial].[profitability_analysis]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_commercial_project_milestones')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_commercial_project_milestones] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [commercial].[project_milestones]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_commercial_projects')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_commercial_projects] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [commercial].[projects]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_commercial_quotation_lines')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_commercial_quotation_lines] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [commercial].[quotation_lines]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_commercial_quotations')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_commercial_quotations] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [commercial].[quotations]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_commercial_supplier_milestone_events')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_commercial_supplier_milestone_events] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [commercial].[supplier_milestone_events]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
