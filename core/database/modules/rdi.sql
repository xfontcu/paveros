/* ============================================================================
   MODULO: rdi  —  archivo canonico (enjambre mitocondrial: 1 .sql por modulo)
   Generado FIELMENTE desde [PaverBD_STAGING] (la BD es la fuente de verdad) via SMO + RLS.
   Idempotente: tablas/vistas/funcs/triggers IF NOT EXISTS; procs CREATE OR ALTER;
   RLS IF NOT EXISTS + EXEC. APLICAR: sqlcmd -S localhost -E -d [PaverBD_STAGING] -I -f 65001 -b -i <archivo>
   Tras re-aplicar: re-baselinear dome_sentry de los procs cambiados.
   Inventario: 12 tablas, 4 vistas, 0 funcs, 0 procs, 12 RLS.
   Dependencias cruzadas (otros modulos) NO se crean aqui. Histórico = migration_history.
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO
-- ##### TABLAS (12) — IF NOT EXISTS + DRI/indices/triggers #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[collaborations]') AND type in (N'U'))
BEGIN
CREATE TABLE [rdi].[collaborations](
	[id] [uniqueidentifier] NOT NULL,
	[collaboration_code] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[entity_name] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[entity_type] [varchar](25) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[contact_person] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[contact_email] [varchar](200) COLLATE Modern_Spanish_CI_AS MASKED WITH (FUNCTION = 'email()') NULL,
	[country] [char](2) COLLATE Modern_Spanish_CI_AS NULL,
	[agreement_type] [varchar](25) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[agreement_ref] [varchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[nda_signed] [bit] NOT NULL,
	[nda_expiry_date] [date] NULL,
	[funding_source] [varchar](25) COLLATE Modern_Spanish_CI_AS NULL,
	[total_funding_eur] [decimal](12, 2) NULL,
	[paver_contribution_eur] [decimal](12, 2) NULL,
	[start_date] [date] NOT NULL,
	[end_date] [date] NULL,
	[status] [varchar](15) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[research_project_id] [uniqueidentifier] NULL,
	[created_by] [uniqueidentifier] NULL,
	[created_at] [datetime2](3) NOT NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [PK_rdi_collaborations] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_rdi_collab_code] UNIQUE NONCLUSTERED 
(
	[collaboration_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[collaborations]') AND name = N'idx_FK_collaborations_created_by')
CREATE NONCLUSTERED INDEX [idx_FK_collaborations_created_by] ON [rdi].[collaborations]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[collaborations]') AND name = N'idx_FK_rdi_collaborations_company')
CREATE NONCLUSTERED INDEX [idx_FK_rdi_collaborations_company] ON [rdi].[collaborations]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[collaborations]') AND name = N'IX_rdi_collab_entity')
CREATE NONCLUSTERED INDEX [IX_rdi_collab_entity] ON [rdi].[collaborations]
(
	[entity_type] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[collaborations]') AND name = N'IX_rdi_collab_project')
CREATE NONCLUSTERED INDEX [IX_rdi_collab_project] ON [rdi].[collaborations]
(
	[research_project_id] ASC
)
WHERE ([research_project_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[collaborations]') AND name = N'IX_rdi_collab_status')
CREATE NONCLUSTERED INDEX [IX_rdi_collab_status] ON [rdi].[collaborations]
(
	[status] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__collaboratio__id__1CE7F9F6]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[collaborations] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__collabora__agree__1FC466A1]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[collaborations] ADD  DEFAULT ('collaboration') FOR [agreement_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__collabora__nda_s__21ACAF13]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[collaborations] ADD  DEFAULT ((0)) FOR [nda_signed]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__collabora__statu__2394F785]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[collaborations] ADD  DEFAULT ('active') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__collabora__creat__257D3FF7]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[collaborations] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__collabora__modif__26716430]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[collaborations] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__collabora__is_ac__27658869]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[collaborations] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__collabora__is_de__0B816F85]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[collaborations] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_collaborations_created_by]') AND parent_object_id = OBJECT_ID(N'[rdi].[collaborations]'))
ALTER TABLE [rdi].[collaborations]  WITH CHECK ADD  CONSTRAINT [FK_collaborations_created_by] FOREIGN KEY([created_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_collaborations_created_by]') AND parent_object_id = OBJECT_ID(N'[rdi].[collaborations]'))
ALTER TABLE [rdi].[collaborations] CHECK CONSTRAINT [FK_collaborations_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_collaborations_research_project_id]') AND parent_object_id = OBJECT_ID(N'[rdi].[collaborations]'))
ALTER TABLE [rdi].[collaborations]  WITH CHECK ADD  CONSTRAINT [FK_collaborations_research_project_id] FOREIGN KEY([research_project_id])
REFERENCES [rdi].[research_projects] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_collaborations_research_project_id]') AND parent_object_id = OBJECT_ID(N'[rdi].[collaborations]'))
ALTER TABLE [rdi].[collaborations] CHECK CONSTRAINT [FK_collaborations_research_project_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_rdi_collaborations_company]') AND parent_object_id = OBJECT_ID(N'[rdi].[collaborations]'))
ALTER TABLE [rdi].[collaborations]  WITH CHECK ADD  CONSTRAINT [FK_rdi_collaborations_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_rdi_collaborations_company]') AND parent_object_id = OBJECT_ID(N'[rdi].[collaborations]'))
ALTER TABLE [rdi].[collaborations] CHECK CONSTRAINT [FK_rdi_collaborations_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CHK_rdi_collaborations_total_funding_eur_nn]') AND parent_object_id = OBJECT_ID(N'[rdi].[collaborations]'))
ALTER TABLE [rdi].[collaborations]  WITH CHECK ADD  CONSTRAINT [CHK_rdi_collaborations_total_funding_eur_nn] CHECK  (([total_funding_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CHK_rdi_collaborations_total_funding_eur_nn]') AND parent_object_id = OBJECT_ID(N'[rdi].[collaborations]'))
ALTER TABLE [rdi].[collaborations] CHECK CONSTRAINT [CHK_rdi_collaborations_total_funding_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK__collabora__agree__20B88ADA]') AND parent_object_id = OBJECT_ID(N'[rdi].[collaborations]'))
ALTER TABLE [rdi].[collaborations]  WITH CHECK ADD CHECK  (([agreement_type]='grant' OR [agreement_type]='consortium' OR [agreement_type]='mou' OR [agreement_type]='nda' OR [agreement_type]='joint_venture' OR [agreement_type]='license' OR [agreement_type]='subcontract' OR [agreement_type]='collaboration'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK__collabora__entit__1ED04268]') AND parent_object_id = OBJECT_ID(N'[rdi].[collaborations]'))
ALTER TABLE [rdi].[collaborations]  WITH CHECK ADD CHECK  (([entity_type]='government' OR [entity_type]='consortium' OR [entity_type]='startup' OR [entity_type]='customer' OR [entity_type]='supplier' OR [entity_type]='technology_center' OR [entity_type]='research_center' OR [entity_type]='university'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK__collabora__fundi__22A0D34C]') AND parent_object_id = OBJECT_ID(N'[rdi].[collaborations]'))
ALTER TABLE [rdi].[collaborations]  WITH CHECK ADD CHECK  (([funding_source] IS NULL OR ([funding_source]='other' OR [funding_source]='customer_funded' OR [funding_source]='bilateral' OR [funding_source]='regional' OR [funding_source]='eu_interreg' OR [funding_source]='eu_horizon' OR [funding_source]='mineco' OR [funding_source]='cdti' OR [funding_source]='internal')))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK__collabora__statu__24891BBE]') AND parent_object_id = OBJECT_ID(N'[rdi].[collaborations]'))
ALTER TABLE [rdi].[collaborations]  WITH CHECK ADD CHECK  (([status]='terminated' OR [status]='suspended' OR [status]='completed' OR [status]='active' OR [status]='negotiation'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK_collaborations_paver_contribution_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[rdi].[collaborations]'))
ALTER TABLE [rdi].[collaborations]  WITH CHECK ADD  CONSTRAINT [CK_collaborations_paver_contribution_eur_nonneg] CHECK  (([paver_contribution_eur] IS NULL OR [paver_contribution_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK_collaborations_paver_contribution_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[rdi].[collaborations]'))
ALTER TABLE [rdi].[collaborations] CHECK CONSTRAINT [CK_collaborations_paver_contribution_eur_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rdi].[tr_collaborations_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_collaborations_audit] ON [rdi].[collaborations]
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
        VALUES (''collaborations'', ''rdi'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [rdi].[collaborations] ENABLE TRIGGER [tr_collaborations_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rdi].[TR_collaborations_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rdi].[TR_collaborations_modified_at] ON [rdi].[collaborations] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [rdi].[collaborations] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [rdi].[collaborations] ENABLE TRIGGER [TR_collaborations_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rdi].[trg_audit_rdi_collaborations]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_rdi_collaborations] ON [rdi].[collaborations]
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
                    ''rdi.collaborations'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [rdi].[collaborations] ENABLE TRIGGER [trg_audit_rdi_collaborations]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[experiments]') AND type in (N'U'))
BEGIN
CREATE TABLE [rdi].[experiments](
	[id] [uniqueidentifier] NOT NULL,
	[experiment_code] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[research_project_id] [uniqueidentifier] NOT NULL,
	[title] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[hypothesis] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[methodology] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[variables_input] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[variables_output] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[status] [varchar](15) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[executed_date] [date] NULL,
	[executed_by] [uniqueidentifier] NULL,
	[duration_hours] [decimal](6, 2) NULL,
	[results_data] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[results_summary] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[conclusion] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[hypothesis_confirmed] [bit] NULL,
	[repeatability_score] [decimal](5, 2) NULL,
	[repetitions_count] [int] NOT NULL,
	[test_run_of_id] [uniqueidentifier] NULL,
	[sensor_data_ref] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[ml_model_id] [varchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[automation_script_ref] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[created_by] [uniqueidentifier] NULL,
	[created_at] [datetime2](3) NOT NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [PK_rdi_experiments] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_rdi_experiment_code] UNIQUE NONCLUSTERED 
(
	[experiment_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[experiments]') AND name = N'idx_FK_rdi_experiments_company')
CREATE NONCLUSTERED INDEX [idx_FK_rdi_experiments_company] ON [rdi].[experiments]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[experiments]') AND name = N'IX_experiments_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_experiments_created_by_fk] ON [rdi].[experiments]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[experiments]') AND name = N'IX_experiments_executed_by_fk')
CREATE NONCLUSTERED INDEX [IX_experiments_executed_by_fk] ON [rdi].[experiments]
(
	[executed_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[experiments]') AND name = N'IX_rdi_exp_date')
CREATE NONCLUSTERED INDEX [IX_rdi_exp_date] ON [rdi].[experiments]
(
	[executed_date] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[experiments]') AND name = N'IX_rdi_exp_project')
CREATE NONCLUSTERED INDEX [IX_rdi_exp_project] ON [rdi].[experiments]
(
	[research_project_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[experiments]') AND name = N'IX_rdi_exp_status')
CREATE NONCLUSTERED INDEX [IX_rdi_exp_status] ON [rdi].[experiments]
(
	[status] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__experiments__id__39B942CE]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[experiments] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__experimen__statu__3BA18B40]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[experiments] ADD  DEFAULT ('planned') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__experimen__repet__3E7DF7EB]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[experiments] ADD  DEFAULT ((1)) FOR [repetitions_count]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__experimen__creat__3F721C24]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[experiments] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__experimen__modif__4066405D]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[experiments] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__experimen__is_ac__415A6496]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[experiments] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__experimen__is_de__0C7593BE]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[experiments] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_experiments_created_by]') AND parent_object_id = OBJECT_ID(N'[rdi].[experiments]'))
ALTER TABLE [rdi].[experiments]  WITH CHECK ADD  CONSTRAINT [FK_experiments_created_by] FOREIGN KEY([created_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_experiments_created_by]') AND parent_object_id = OBJECT_ID(N'[rdi].[experiments]'))
ALTER TABLE [rdi].[experiments] CHECK CONSTRAINT [FK_experiments_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_experiments_executed_by]') AND parent_object_id = OBJECT_ID(N'[rdi].[experiments]'))
ALTER TABLE [rdi].[experiments]  WITH CHECK ADD  CONSTRAINT [FK_experiments_executed_by] FOREIGN KEY([executed_by])
REFERENCES [dome_iam].[users] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_experiments_executed_by]') AND parent_object_id = OBJECT_ID(N'[rdi].[experiments]'))
ALTER TABLE [rdi].[experiments] CHECK CONSTRAINT [FK_experiments_executed_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_rdi_exp_project]') AND parent_object_id = OBJECT_ID(N'[rdi].[experiments]'))
ALTER TABLE [rdi].[experiments]  WITH CHECK ADD  CONSTRAINT [FK_rdi_exp_project] FOREIGN KEY([research_project_id])
REFERENCES [rdi].[research_projects] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_rdi_exp_project]') AND parent_object_id = OBJECT_ID(N'[rdi].[experiments]'))
ALTER TABLE [rdi].[experiments] CHECK CONSTRAINT [FK_rdi_exp_project]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_rdi_experiments_company]') AND parent_object_id = OBJECT_ID(N'[rdi].[experiments]'))
ALTER TABLE [rdi].[experiments]  WITH CHECK ADD  CONSTRAINT [FK_rdi_experiments_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_rdi_experiments_company]') AND parent_object_id = OBJECT_ID(N'[rdi].[experiments]'))
ALTER TABLE [rdi].[experiments] CHECK CONSTRAINT [FK_rdi_experiments_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK__experimen__repea__3D89D3B2]') AND parent_object_id = OBJECT_ID(N'[rdi].[experiments]'))
ALTER TABLE [rdi].[experiments]  WITH CHECK ADD CHECK  (([repeatability_score] IS NULL OR [repeatability_score]>=(0) AND [repeatability_score]<=(100)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK__experimen__statu__3C95AF79]') AND parent_object_id = OBJECT_ID(N'[rdi].[experiments]'))
ALTER TABLE [rdi].[experiments]  WITH CHECK ADD CHECK  (([status]='cancelled' OR [status]='failed' OR [status]='completed' OR [status]='in_progress' OR [status]='planned'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK_experiments_duration_hours_nonneg]') AND parent_object_id = OBJECT_ID(N'[rdi].[experiments]'))
ALTER TABLE [rdi].[experiments]  WITH CHECK ADD  CONSTRAINT [CK_experiments_duration_hours_nonneg] CHECK  (([duration_hours] IS NULL OR [duration_hours]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK_experiments_duration_hours_nonneg]') AND parent_object_id = OBJECT_ID(N'[rdi].[experiments]'))
ALTER TABLE [rdi].[experiments] CHECK CONSTRAINT [CK_experiments_duration_hours_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK_experiments_repetitions_count_nonneg]') AND parent_object_id = OBJECT_ID(N'[rdi].[experiments]'))
ALTER TABLE [rdi].[experiments]  WITH CHECK ADD  CONSTRAINT [CK_experiments_repetitions_count_nonneg] CHECK  (([repetitions_count] IS NULL OR [repetitions_count]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK_experiments_repetitions_count_nonneg]') AND parent_object_id = OBJECT_ID(N'[rdi].[experiments]'))
ALTER TABLE [rdi].[experiments] CHECK CONSTRAINT [CK_experiments_repetitions_count_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rdi].[tr_experiments_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_experiments_audit] ON [rdi].[experiments]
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
        VALUES (''experiments'', ''rdi'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [rdi].[experiments] ENABLE TRIGGER [tr_experiments_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rdi].[TR_experiments_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rdi].[TR_experiments_modified_at] ON [rdi].[experiments] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [rdi].[experiments] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [rdi].[experiments] ENABLE TRIGGER [TR_experiments_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rdi].[trg_audit_rdi_experiments]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_rdi_experiments] ON [rdi].[experiments]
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
                    ''rdi.experiments'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [rdi].[experiments] ENABLE TRIGGER [trg_audit_rdi_experiments]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[innovation_initiatives]') AND type in (N'U'))
BEGIN
CREATE TABLE [rdi].[innovation_initiatives](
	[id] [uniqueidentifier] NOT NULL,
	[initiative_code] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[title] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[innovation_type] [varchar](25) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[source] [varchar](25) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[impact_area] [varchar](25) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[expected_roi_pct] [decimal](6, 2) NULL,
	[expected_payback_months] [int] NULL,
	[research_project_id] [uniqueidentifier] NULL,
	[champion_id] [uniqueidentifier] NULL,
	[department_id] [uniqueidentifier] NULL,
	[submitted_date] [date] NOT NULL,
	[evaluation_date] [date] NULL,
	[deployment_date] [date] NULL,
	[created_by] [uniqueidentifier] NULL,
	[created_at] [datetime2](3) NOT NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [PK_rdi_innovation_initiatives] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_rdi_initiative_code] UNIQUE NONCLUSTERED 
(
	[initiative_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[innovation_initiatives]') AND name = N'idx_FK_innovation_initiatives_champion_id')
CREATE NONCLUSTERED INDEX [idx_FK_innovation_initiatives_champion_id] ON [rdi].[innovation_initiatives]
(
	[champion_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[innovation_initiatives]') AND name = N'idx_FK_innovation_initiatives_created_by')
CREATE NONCLUSTERED INDEX [idx_FK_innovation_initiatives_created_by] ON [rdi].[innovation_initiatives]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[innovation_initiatives]') AND name = N'idx_FK_rdi_innovation_initiatives_company')
CREATE NONCLUSTERED INDEX [idx_FK_rdi_innovation_initiatives_company] ON [rdi].[innovation_initiatives]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[innovation_initiatives]') AND name = N'IX_innovation_initiatives_department_id_fk')
CREATE NONCLUSTERED INDEX [IX_innovation_initiatives_department_id_fk] ON [rdi].[innovation_initiatives]
(
	[department_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[innovation_initiatives]') AND name = N'IX_innovation_initiatives_research_project_id_fk')
CREATE NONCLUSTERED INDEX [IX_innovation_initiatives_research_project_id_fk] ON [rdi].[innovation_initiatives]
(
	[research_project_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[innovation_initiatives]') AND name = N'IX_rdi_ii_status')
CREATE NONCLUSTERED INDEX [IX_rdi_ii_status] ON [rdi].[innovation_initiatives]
(
	[status] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[innovation_initiatives]') AND name = N'IX_rdi_ii_type')
CREATE NONCLUSTERED INDEX [IX_rdi_ii_type] ON [rdi].[innovation_initiatives]
(
	[innovation_type] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__innovation_i__id__0AFE53E5]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[innovation_initiatives] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__innovatio__innov__0CE69C57]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[innovation_initiatives] ADD  DEFAULT ('process') FOR [innovation_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__innovatio__sourc__0ECEE4C9]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[innovation_initiatives] ADD  DEFAULT ('internal') FOR [source]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__innovatio__statu__10B72D3B]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[innovation_initiatives] ADD  DEFAULT ('idea') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__innovatio__impac__129F75AD]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[innovation_initiatives] ADD  DEFAULT ('efficiency') FOR [impact_area]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__innovatio__submi__1487BE1F]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[innovation_initiatives] ADD  DEFAULT (CONVERT([date],getdate())) FOR [submitted_date]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__innovatio__creat__157BE258]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[innovation_initiatives] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__innovatio__modif__16700691]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[innovation_initiatives] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__innovatio__is_ac__17642ACA]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[innovation_initiatives] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__innovatio__is_de__0D69B7F7]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[innovation_initiatives] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_innovation_initiatives_champion_id]') AND parent_object_id = OBJECT_ID(N'[rdi].[innovation_initiatives]'))
ALTER TABLE [rdi].[innovation_initiatives]  WITH CHECK ADD  CONSTRAINT [FK_innovation_initiatives_champion_id] FOREIGN KEY([champion_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_innovation_initiatives_champion_id]') AND parent_object_id = OBJECT_ID(N'[rdi].[innovation_initiatives]'))
ALTER TABLE [rdi].[innovation_initiatives] CHECK CONSTRAINT [FK_innovation_initiatives_champion_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_innovation_initiatives_created_by]') AND parent_object_id = OBJECT_ID(N'[rdi].[innovation_initiatives]'))
ALTER TABLE [rdi].[innovation_initiatives]  WITH CHECK ADD  CONSTRAINT [FK_innovation_initiatives_created_by] FOREIGN KEY([created_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_innovation_initiatives_created_by]') AND parent_object_id = OBJECT_ID(N'[rdi].[innovation_initiatives]'))
ALTER TABLE [rdi].[innovation_initiatives] CHECK CONSTRAINT [FK_innovation_initiatives_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_innovation_initiatives_department_id]') AND parent_object_id = OBJECT_ID(N'[rdi].[innovation_initiatives]'))
ALTER TABLE [rdi].[innovation_initiatives]  WITH CHECK ADD  CONSTRAINT [FK_innovation_initiatives_department_id] FOREIGN KEY([department_id])
REFERENCES [master].[departments] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_innovation_initiatives_department_id]') AND parent_object_id = OBJECT_ID(N'[rdi].[innovation_initiatives]'))
ALTER TABLE [rdi].[innovation_initiatives] CHECK CONSTRAINT [FK_innovation_initiatives_department_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_innovation_initiatives_research_project_id]') AND parent_object_id = OBJECT_ID(N'[rdi].[innovation_initiatives]'))
ALTER TABLE [rdi].[innovation_initiatives]  WITH CHECK ADD  CONSTRAINT [FK_innovation_initiatives_research_project_id] FOREIGN KEY([research_project_id])
REFERENCES [rdi].[research_projects] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_innovation_initiatives_research_project_id]') AND parent_object_id = OBJECT_ID(N'[rdi].[innovation_initiatives]'))
ALTER TABLE [rdi].[innovation_initiatives] CHECK CONSTRAINT [FK_innovation_initiatives_research_project_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_rdi_innovation_initiatives_company]') AND parent_object_id = OBJECT_ID(N'[rdi].[innovation_initiatives]'))
ALTER TABLE [rdi].[innovation_initiatives]  WITH CHECK ADD  CONSTRAINT [FK_rdi_innovation_initiatives_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_rdi_innovation_initiatives_company]') AND parent_object_id = OBJECT_ID(N'[rdi].[innovation_initiatives]'))
ALTER TABLE [rdi].[innovation_initiatives] CHECK CONSTRAINT [FK_rdi_innovation_initiatives_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK__innovatio__impac__139399E6]') AND parent_object_id = OBJECT_ID(N'[rdi].[innovation_initiatives]'))
ALTER TABLE [rdi].[innovation_initiatives]  WITH CHECK ADD CHECK  (([impact_area]='flexibility' OR [impact_area]='capacity' OR [impact_area]='environment' OR [impact_area]='safety' OR [impact_area]='cost' OR [impact_area]='quality' OR [impact_area]='efficiency'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK__innovatio__innov__0DDAC090]') AND parent_object_id = OBJECT_ID(N'[rdi].[innovation_initiatives]'))
ALTER TABLE [rdi].[innovation_initiatives]  WITH CHECK ADD CHECK  (([innovation_type]='technology' OR [innovation_type]='marketing' OR [innovation_type]='organization' OR [innovation_type]='process' OR [innovation_type]='product'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK__innovatio__sourc__0FC30902]') AND parent_object_id = OBJECT_ID(N'[rdi].[innovation_initiatives]'))
ALTER TABLE [rdi].[innovation_initiatives]  WITH CHECK ADD CHECK  (([source]='technology_watch' OR [source]='patent_scan' OR [source]='academia' OR [source]='competitor' OR [source]='supplier' OR [source]='customer' OR [source]='internal'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK__innovatio__statu__11AB5174]') AND parent_object_id = OBJECT_ID(N'[rdi].[innovation_initiatives]'))
ALTER TABLE [rdi].[innovation_initiatives]  WITH CHECK ADD CHECK  (([status]='archived' OR [status]='rejected' OR [status]='deployed' OR [status]='implementation' OR [status]='pilot' OR [status]='evaluation' OR [status]='idea'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK_innovation_initiatives_expected_roi_pct_nonneg]') AND parent_object_id = OBJECT_ID(N'[rdi].[innovation_initiatives]'))
ALTER TABLE [rdi].[innovation_initiatives]  WITH CHECK ADD  CONSTRAINT [CK_innovation_initiatives_expected_roi_pct_nonneg] CHECK  (([expected_roi_pct] IS NULL OR [expected_roi_pct]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK_innovation_initiatives_expected_roi_pct_nonneg]') AND parent_object_id = OBJECT_ID(N'[rdi].[innovation_initiatives]'))
ALTER TABLE [rdi].[innovation_initiatives] CHECK CONSTRAINT [CK_innovation_initiatives_expected_roi_pct_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rdi].[tr_innovation_initiatives_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_innovation_initiatives_audit] ON [rdi].[innovation_initiatives]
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
        VALUES (''innovation_initiatives'', ''rdi'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [rdi].[innovation_initiatives] ENABLE TRIGGER [tr_innovation_initiatives_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rdi].[TR_innovation_initiatives_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rdi].[TR_innovation_initiatives_modified_at] ON [rdi].[innovation_initiatives] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [rdi].[innovation_initiatives] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [rdi].[innovation_initiatives] ENABLE TRIGGER [TR_innovation_initiatives_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rdi].[trg_audit_rdi_innovation_initiatives]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_rdi_innovation_initiatives] ON [rdi].[innovation_initiatives]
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
                    ''rdi.innovation_initiatives'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [rdi].[innovation_initiatives] ENABLE TRIGGER [trg_audit_rdi_innovation_initiatives]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[intellectual_property]') AND type in (N'U'))
BEGIN
CREATE TABLE [rdi].[intellectual_property](
	[id] [uniqueidentifier] NOT NULL,
	[ip_code] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[title] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[ip_type] [varchar](25) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[application_number] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[registration_number] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[priority_date] [date] NULL,
	[filing_date] [date] NULL,
	[grant_date] [date] NULL,
	[expiry_date] [date] NULL,
	[countries] [varchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[inventors] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[external_inventors] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[estimated_value_eur] [decimal](12, 2) NULL,
	[annual_maintenance_eur] [decimal](8, 2) NULL,
	[licensing_revenue_eur] [decimal](12, 2) NOT NULL,
	[research_project_id] [uniqueidentifier] NULL,
	[confidentiality] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[patent_agent] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[law_firm] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[created_by] [uniqueidentifier] NULL,
	[created_at] [datetime2](3) NOT NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[is_active] [bit] NOT NULL,
	[classification] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[patent_number] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [PK_rdi_intellectual_property] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_rdi_ip_code] UNIQUE NONCLUSTERED 
(
	[ip_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[intellectual_property]') AND name = N'idx_FK_intellectual_property_created_by')
CREATE NONCLUSTERED INDEX [idx_FK_intellectual_property_created_by] ON [rdi].[intellectual_property]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[intellectual_property]') AND name = N'IX_intellectual_property_research_project_id_fk')
CREATE NONCLUSTERED INDEX [IX_intellectual_property_research_project_id_fk] ON [rdi].[intellectual_property]
(
	[research_project_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[intellectual_property]') AND name = N'IX_rdi_ip_company')
CREATE NONCLUSTERED INDEX [IX_rdi_ip_company] ON [rdi].[intellectual_property]
(
	[company_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[intellectual_property]') AND name = N'IX_rdi_ip_expiry')
CREATE NONCLUSTERED INDEX [IX_rdi_ip_expiry] ON [rdi].[intellectual_property]
(
	[expiry_date] ASC
)
WHERE ([status]='granted')
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[intellectual_property]') AND name = N'IX_rdi_ip_status')
CREATE NONCLUSTERED INDEX [IX_rdi_ip_status] ON [rdi].[intellectual_property]
(
	[status] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[intellectual_property]') AND name = N'IX_rdi_ip_type')
CREATE NONCLUSTERED INDEX [IX_rdi_ip_type] ON [rdi].[intellectual_property]
(
	[ip_type] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__intellectual__id__1B34BBAE]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[intellectual_property] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__intellect__statu__1E112859]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[intellectual_property] ADD  DEFAULT ('idea') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__intellect__licen__1FF970CB]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[intellectual_property] ADD  DEFAULT ((0)) FOR [licensing_revenue_eur]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__intellect__confi__20ED9504]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[intellectual_property] ADD  DEFAULT ('secret') FOR [confidentiality]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__intellect__creat__22D5DD76]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[intellectual_property] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__intellect__modif__23CA01AF]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[intellectual_property] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__intellect__is_ac__24BE25E8]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[intellectual_property] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__intellect__is_de__0E5DDC30]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[intellectual_property] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_intellectual_property_created_by]') AND parent_object_id = OBJECT_ID(N'[rdi].[intellectual_property]'))
ALTER TABLE [rdi].[intellectual_property]  WITH CHECK ADD  CONSTRAINT [FK_intellectual_property_created_by] FOREIGN KEY([created_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_intellectual_property_created_by]') AND parent_object_id = OBJECT_ID(N'[rdi].[intellectual_property]'))
ALTER TABLE [rdi].[intellectual_property] CHECK CONSTRAINT [FK_intellectual_property_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_intellectual_property_research_project_id]') AND parent_object_id = OBJECT_ID(N'[rdi].[intellectual_property]'))
ALTER TABLE [rdi].[intellectual_property]  WITH CHECK ADD  CONSTRAINT [FK_intellectual_property_research_project_id] FOREIGN KEY([research_project_id])
REFERENCES [rdi].[research_projects] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_intellectual_property_research_project_id]') AND parent_object_id = OBJECT_ID(N'[rdi].[intellectual_property]'))
ALTER TABLE [rdi].[intellectual_property] CHECK CONSTRAINT [FK_intellectual_property_research_project_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_rdi_intellectual_property_company]') AND parent_object_id = OBJECT_ID(N'[rdi].[intellectual_property]'))
ALTER TABLE [rdi].[intellectual_property]  WITH CHECK ADD  CONSTRAINT [FK_rdi_intellectual_property_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_rdi_intellectual_property_company]') AND parent_object_id = OBJECT_ID(N'[rdi].[intellectual_property]'))
ALTER TABLE [rdi].[intellectual_property] CHECK CONSTRAINT [FK_rdi_intellectual_property_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK__intellect__confi__21E1B93D]') AND parent_object_id = OBJECT_ID(N'[rdi].[intellectual_property]'))
ALTER TABLE [rdi].[intellectual_property]  WITH CHECK ADD CHECK  (([confidentiality]='secret' OR [confidentiality]='confidential' OR [confidentiality]='internal' OR [confidentiality]='public'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK__intellect__ip_ty__1D1D0420]') AND parent_object_id = OBJECT_ID(N'[rdi].[intellectual_property]'))
ALTER TABLE [rdi].[intellectual_property]  WITH CHECK ADD CHECK  (([ip_type]='trademark' OR [ip_type]='software' OR [ip_type]='know_how' OR [ip_type]='trade_secret' OR [ip_type]='industrial_design' OR [ip_type]='utility_model' OR [ip_type]='patent'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK__intellect__statu__1F054C92]') AND parent_object_id = OBJECT_ID(N'[rdi].[intellectual_property]'))
ALTER TABLE [rdi].[intellectual_property]  WITH CHECK ADD CHECK  (([status]='licensed' OR [status]='abandoned' OR [status]='expired' OR [status]='denied' OR [status]='granted' OR [status]='examination' OR [status]='filed' OR [status]='drafting' OR [status]='prior_search' OR [status]='idea'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK_intellectual_property_annual_maintenance_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[rdi].[intellectual_property]'))
ALTER TABLE [rdi].[intellectual_property]  WITH CHECK ADD  CONSTRAINT [CK_intellectual_property_annual_maintenance_eur_nonneg] CHECK  (([annual_maintenance_eur] IS NULL OR [annual_maintenance_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK_intellectual_property_annual_maintenance_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[rdi].[intellectual_property]'))
ALTER TABLE [rdi].[intellectual_property] CHECK CONSTRAINT [CK_intellectual_property_annual_maintenance_eur_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK_intellectual_property_estimated_value_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[rdi].[intellectual_property]'))
ALTER TABLE [rdi].[intellectual_property]  WITH CHECK ADD  CONSTRAINT [CK_intellectual_property_estimated_value_eur_nonneg] CHECK  (([estimated_value_eur] IS NULL OR [estimated_value_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK_intellectual_property_estimated_value_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[rdi].[intellectual_property]'))
ALTER TABLE [rdi].[intellectual_property] CHECK CONSTRAINT [CK_intellectual_property_estimated_value_eur_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK_intellectual_property_licensing_revenue_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[rdi].[intellectual_property]'))
ALTER TABLE [rdi].[intellectual_property]  WITH CHECK ADD  CONSTRAINT [CK_intellectual_property_licensing_revenue_eur_nonneg] CHECK  (([licensing_revenue_eur] IS NULL OR [licensing_revenue_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK_intellectual_property_licensing_revenue_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[rdi].[intellectual_property]'))
ALTER TABLE [rdi].[intellectual_property] CHECK CONSTRAINT [CK_intellectual_property_licensing_revenue_eur_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rdi].[tr_intellectual_property_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_intellectual_property_audit] ON [rdi].[intellectual_property]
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
        VALUES (''intellectual_property'', ''rdi'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [rdi].[intellectual_property] ENABLE TRIGGER [tr_intellectual_property_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rdi].[TR_intellectual_property_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rdi].[TR_intellectual_property_modified_at] ON [rdi].[intellectual_property] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [rdi].[intellectual_property] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [rdi].[intellectual_property] ENABLE TRIGGER [TR_intellectual_property_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rdi].[trg_audit_rdi_intellectual_property]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_rdi_intellectual_property] ON [rdi].[intellectual_property]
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
                    ''rdi.intellectual_property'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [rdi].[intellectual_property] ENABLE TRIGGER [trg_audit_rdi_intellectual_property]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[knowledge_assets]') AND type in (N'U'))
BEGIN
CREATE TABLE [rdi].[knowledge_assets](
	[id] [uniqueidentifier] NOT NULL,
	[asset_code] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[title] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[summary] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[knowledge_domain] [varchar](25) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[asset_type] [varchar](25) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[research_project_id] [uniqueidentifier] NULL,
	[experiment_id] [uniqueidentifier] NULL,
	[document_path] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[document_hash] [char](64) COLLATE Modern_Spanish_CI_AS NULL,
	[docvault_id] [uniqueidentifier] NULL,
	[maturity_level] [varchar](15) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[retention_policy] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[transfer_sessions] [int] NOT NULL,
	[last_transfer_date] [date] NULL,
	[author_id] [uniqueidentifier] NULL,
	[created_at] [datetime2](3) NOT NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [PK_rdi_knowledge_assets] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_rdi_ka_code] UNIQUE NONCLUSTERED 
(
	[asset_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[knowledge_assets]') AND name = N'idx_FK_knowledge_assets_author_id')
CREATE NONCLUSTERED INDEX [idx_FK_knowledge_assets_author_id] ON [rdi].[knowledge_assets]
(
	[author_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[knowledge_assets]') AND name = N'idx_FK_rdi_knowledge_assets_company')
CREATE NONCLUSTERED INDEX [idx_FK_rdi_knowledge_assets_company] ON [rdi].[knowledge_assets]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[knowledge_assets]') AND name = N'IX_rdi_ka_domain')
CREATE NONCLUSTERED INDEX [IX_rdi_ka_domain] ON [rdi].[knowledge_assets]
(
	[knowledge_domain] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[knowledge_assets]') AND name = N'IX_rdi_ka_project')
CREATE NONCLUSTERED INDEX [IX_rdi_ka_project] ON [rdi].[knowledge_assets]
(
	[research_project_id] ASC
)
WHERE ([research_project_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[knowledge_assets]') AND name = N'IX_rdi_ka_type')
CREATE NONCLUSTERED INDEX [IX_rdi_ka_type] ON [rdi].[knowledge_assets]
(
	[asset_type] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__knowledge_as__id__7E6372D6]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[knowledge_assets] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__knowledge__knowl__004BBB48]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[knowledge_assets] ADD  DEFAULT ('process') FOR [knowledge_domain]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__knowledge__asset__023403BA]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[knowledge_assets] ADD  DEFAULT ('report') FOR [asset_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__knowledge__matur__041C4C2C]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[knowledge_assets] ADD  DEFAULT ('draft') FOR [maturity_level]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__knowledge__reten__0604949E]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[knowledge_assets] ADD  DEFAULT ('permanent') FOR [retention_policy]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__knowledge__trans__07ECDD10]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[knowledge_assets] ADD  DEFAULT ((0)) FOR [transfer_sessions]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__knowledge__creat__08E10149]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[knowledge_assets] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__knowledge__modif__09D52582]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[knowledge_assets] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__knowledge__is_ac__0AC949BB]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[knowledge_assets] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__knowledge__is_de__0F520069]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[knowledge_assets] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_knowledge_assets_author_id]') AND parent_object_id = OBJECT_ID(N'[rdi].[knowledge_assets]'))
ALTER TABLE [rdi].[knowledge_assets]  WITH CHECK ADD  CONSTRAINT [FK_knowledge_assets_author_id] FOREIGN KEY([author_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_knowledge_assets_author_id]') AND parent_object_id = OBJECT_ID(N'[rdi].[knowledge_assets]'))
ALTER TABLE [rdi].[knowledge_assets] CHECK CONSTRAINT [FK_knowledge_assets_author_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_knowledge_assets_research_project_id]') AND parent_object_id = OBJECT_ID(N'[rdi].[knowledge_assets]'))
ALTER TABLE [rdi].[knowledge_assets]  WITH CHECK ADD  CONSTRAINT [FK_knowledge_assets_research_project_id] FOREIGN KEY([research_project_id])
REFERENCES [rdi].[research_projects] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_knowledge_assets_research_project_id]') AND parent_object_id = OBJECT_ID(N'[rdi].[knowledge_assets]'))
ALTER TABLE [rdi].[knowledge_assets] CHECK CONSTRAINT [FK_knowledge_assets_research_project_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_rdi_knowledge_assets_company]') AND parent_object_id = OBJECT_ID(N'[rdi].[knowledge_assets]'))
ALTER TABLE [rdi].[knowledge_assets]  WITH CHECK ADD  CONSTRAINT [FK_rdi_knowledge_assets_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_rdi_knowledge_assets_company]') AND parent_object_id = OBJECT_ID(N'[rdi].[knowledge_assets]'))
ALTER TABLE [rdi].[knowledge_assets] CHECK CONSTRAINT [FK_rdi_knowledge_assets_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK__knowledge__asset__032827F3]') AND parent_object_id = OBJECT_ID(N'[rdi].[knowledge_assets]'))
ALTER TABLE [rdi].[knowledge_assets]  WITH CHECK ADD CHECK  (([asset_type]='standard' OR [asset_type]='database' OR [asset_type]='software' OR [asset_type]='video' OR [asset_type]='training_material' OR [asset_type]='best_practice' OR [asset_type]='procedure' OR [asset_type]='model' OR [asset_type]='dataset' OR [asset_type]='paper' OR [asset_type]='report'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK__knowledge__knowl__013FDF81]') AND parent_object_id = OBJECT_ID(N'[rdi].[knowledge_assets]'))
ALTER TABLE [rdi].[knowledge_assets]  WITH CHECK ADD CHECK  (([knowledge_domain]='maintenance' OR [knowledge_domain]='quality' OR [knowledge_domain]='sustainability' OR [knowledge_domain]='organizational' OR [knowledge_domain]='tooling' OR [knowledge_domain]='digital' OR [knowledge_domain]='product' OR [knowledge_domain]='process' OR [knowledge_domain]='materials'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK__knowledge__matur__05107065]') AND parent_object_id = OBJECT_ID(N'[rdi].[knowledge_assets]'))
ALTER TABLE [rdi].[knowledge_assets]  WITH CHECK ADD CHECK  (([maturity_level]='archived' OR [maturity_level]='published' OR [maturity_level]='validated' OR [maturity_level]='reviewed' OR [maturity_level]='draft'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK__knowledge__reten__06F8B8D7]') AND parent_object_id = OBJECT_ID(N'[rdi].[knowledge_assets]'))
ALTER TABLE [rdi].[knowledge_assets]  WITH CHECK ADD CHECK  (([retention_policy]='review' OR [retention_policy]='3_years' OR [retention_policy]='5_years' OR [retention_policy]='10_years' OR [retention_policy]='permanent'))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rdi].[tr_knowledge_assets_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_knowledge_assets_audit] ON [rdi].[knowledge_assets]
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
        VALUES (''knowledge_assets'', ''rdi'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [rdi].[knowledge_assets] ENABLE TRIGGER [tr_knowledge_assets_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rdi].[TR_knowledge_assets_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rdi].[TR_knowledge_assets_modified_at] ON [rdi].[knowledge_assets] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [rdi].[knowledge_assets] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [rdi].[knowledge_assets] ENABLE TRIGGER [TR_knowledge_assets_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rdi].[trg_audit_rdi_knowledge_assets]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_rdi_knowledge_assets] ON [rdi].[knowledge_assets]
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
                    ''rdi.knowledge_assets'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [rdi].[knowledge_assets] ENABLE TRIGGER [trg_audit_rdi_knowledge_assets]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[lessons_learned]') AND type in (N'U'))
BEGIN
CREATE TABLE [rdi].[lessons_learned](
	[id] [uniqueidentifier] NOT NULL,
	[lesson_code] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[research_project_id] [uniqueidentifier] NOT NULL,
	[title] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[what_happened] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[what_went_well] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[what_went_wrong] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[root_cause] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[recommendation] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[lesson_type] [varchar](15) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[impact_level] [varchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[applicable_to] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[dissemination_status] [varchar](15) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[training_session_date] [date] NULL,
	[attendees_count] [int] NULL,
	[submitted_by] [uniqueidentifier] NULL,
	[reviewed_by] [uniqueidentifier] NULL,
	[created_at] [datetime2](3) NOT NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[is_active] [bit] NOT NULL,
	[category] [varchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[source_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[source_ref_id] [uniqueidentifier] NULL,
	[problem_desc] [nvarchar](2000) COLLATE Modern_Spanish_CI_AS NULL,
	[solution] [nvarchar](2000) COLLATE Modern_Spanish_CI_AS NULL,
	[preventive_action] [nvarchar](2000) COLLATE Modern_Spanish_CI_AS NULL,
	[author_id] [uniqueidentifier] NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[approved_by] [uniqueidentifier] NULL,
	[approved_at] [datetime2](7) NULL,
	[keywords] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[applies_to_dies] [bit] NULL,
	[applies_to_machines] [bit] NULL,
	[applies_to_products] [bit] NULL,
	[view_count] [int] NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [PK_rdi_lessons_learned] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_rdi_ll_code] UNIQUE NONCLUSTERED 
(
	[lesson_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[lessons_learned]') AND name = N'idx_FK_rdi_lessons_learned_company')
CREATE NONCLUSTERED INDEX [idx_FK_rdi_lessons_learned_company] ON [rdi].[lessons_learned]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[lessons_learned]') AND name = N'IX_lessons_learned_approved_by_fk')
CREATE NONCLUSTERED INDEX [IX_lessons_learned_approved_by_fk] ON [rdi].[lessons_learned]
(
	[approved_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[lessons_learned]') AND name = N'IX_lessons_learned_author_id_fk')
CREATE NONCLUSTERED INDEX [IX_lessons_learned_author_id_fk] ON [rdi].[lessons_learned]
(
	[author_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[lessons_learned]') AND name = N'IX_lessons_learned_reviewed_by_fk')
CREATE NONCLUSTERED INDEX [IX_lessons_learned_reviewed_by_fk] ON [rdi].[lessons_learned]
(
	[reviewed_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[lessons_learned]') AND name = N'IX_rdi_ll_project')
CREATE NONCLUSTERED INDEX [IX_rdi_ll_project] ON [rdi].[lessons_learned]
(
	[research_project_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[lessons_learned]') AND name = N'IX_rdi_ll_type')
CREATE NONCLUSTERED INDEX [IX_rdi_ll_type] ON [rdi].[lessons_learned]
(
	[lesson_type] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__lessons_lear__id__0E99DA9F]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[lessons_learned] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__lessons_l__lesso__10822311]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[lessons_learned] ADD  DEFAULT ('technical') FOR [lesson_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__lessons_l__impac__126A6B83]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[lessons_learned] ADD  DEFAULT ('medium') FOR [impact_level]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__lessons_l__disse__1452B3F5]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[lessons_learned] ADD  DEFAULT ('pending') FOR [dissemination_status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__lessons_l__creat__163AFC67]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[lessons_learned] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__lessons_l__modif__172F20A0]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[lessons_learned] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__lessons_l__is_ac__182344D9]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[lessons_learned] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__lessons_l__statu__2C601307]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[lessons_learned] ADD  DEFAULT ('draft') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__lessons_l__appli__2D543740]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[lessons_learned] ADD  DEFAULT ((0)) FOR [applies_to_dies]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__lessons_l__appli__2E485B79]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[lessons_learned] ADD  DEFAULT ((0)) FOR [applies_to_machines]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__lessons_l__appli__2F3C7FB2]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[lessons_learned] ADD  DEFAULT ((0)) FOR [applies_to_products]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__lessons_l__view___3030A3EB]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[lessons_learned] ADD  DEFAULT ((0)) FOR [view_count]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__lessons_l__is_de__104624A2]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[lessons_learned] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_lessons_learned_approved_by]') AND parent_object_id = OBJECT_ID(N'[rdi].[lessons_learned]'))
ALTER TABLE [rdi].[lessons_learned]  WITH CHECK ADD  CONSTRAINT [FK_lessons_learned_approved_by] FOREIGN KEY([approved_by])
REFERENCES [dome_iam].[users] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_lessons_learned_approved_by]') AND parent_object_id = OBJECT_ID(N'[rdi].[lessons_learned]'))
ALTER TABLE [rdi].[lessons_learned] CHECK CONSTRAINT [FK_lessons_learned_approved_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_lessons_learned_author_id]') AND parent_object_id = OBJECT_ID(N'[rdi].[lessons_learned]'))
ALTER TABLE [rdi].[lessons_learned]  WITH CHECK ADD  CONSTRAINT [FK_lessons_learned_author_id] FOREIGN KEY([author_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_lessons_learned_author_id]') AND parent_object_id = OBJECT_ID(N'[rdi].[lessons_learned]'))
ALTER TABLE [rdi].[lessons_learned] CHECK CONSTRAINT [FK_lessons_learned_author_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_lessons_learned_reviewed_by]') AND parent_object_id = OBJECT_ID(N'[rdi].[lessons_learned]'))
ALTER TABLE [rdi].[lessons_learned]  WITH CHECK ADD  CONSTRAINT [FK_lessons_learned_reviewed_by] FOREIGN KEY([reviewed_by])
REFERENCES [dome_iam].[users] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_lessons_learned_reviewed_by]') AND parent_object_id = OBJECT_ID(N'[rdi].[lessons_learned]'))
ALTER TABLE [rdi].[lessons_learned] CHECK CONSTRAINT [FK_lessons_learned_reviewed_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_rdi_lessons_learned_company]') AND parent_object_id = OBJECT_ID(N'[rdi].[lessons_learned]'))
ALTER TABLE [rdi].[lessons_learned]  WITH CHECK ADD  CONSTRAINT [FK_rdi_lessons_learned_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_rdi_lessons_learned_company]') AND parent_object_id = OBJECT_ID(N'[rdi].[lessons_learned]'))
ALTER TABLE [rdi].[lessons_learned] CHECK CONSTRAINT [FK_rdi_lessons_learned_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_rdi_ll_project]') AND parent_object_id = OBJECT_ID(N'[rdi].[lessons_learned]'))
ALTER TABLE [rdi].[lessons_learned]  WITH CHECK ADD  CONSTRAINT [FK_rdi_ll_project] FOREIGN KEY([research_project_id])
REFERENCES [rdi].[research_projects] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_rdi_ll_project]') AND parent_object_id = OBJECT_ID(N'[rdi].[lessons_learned]'))
ALTER TABLE [rdi].[lessons_learned] CHECK CONSTRAINT [FK_rdi_ll_project]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK__lessons_l__disse__1546D82E]') AND parent_object_id = OBJECT_ID(N'[rdi].[lessons_learned]'))
ALTER TABLE [rdi].[lessons_learned]  WITH CHECK ADD CHECK  (([dissemination_status]='group' OR [dissemination_status]='company' OR [dissemination_status]='department' OR [dissemination_status]='internal_team' OR [dissemination_status]='pending'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK__lessons_l__impac__135E8FBC]') AND parent_object_id = OBJECT_ID(N'[rdi].[lessons_learned]'))
ALTER TABLE [rdi].[lessons_learned]  WITH CHECK ADD CHECK  (([impact_level]='critical' OR [impact_level]='high' OR [impact_level]='medium' OR [impact_level]='low'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK__lessons_l__lesso__1176474A]') AND parent_object_id = OBJECT_ID(N'[rdi].[lessons_learned]'))
ALTER TABLE [rdi].[lessons_learned]  WITH CHECK ADD CHECK  (([lesson_type]='schedule' OR [lesson_type]='cost' OR [lesson_type]='safety' OR [lesson_type]='quality' OR [lesson_type]='management' OR [lesson_type]='process' OR [lesson_type]='technical'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK_lessons_learned_attendees_count_nonneg]') AND parent_object_id = OBJECT_ID(N'[rdi].[lessons_learned]'))
ALTER TABLE [rdi].[lessons_learned]  WITH CHECK ADD  CONSTRAINT [CK_lessons_learned_attendees_count_nonneg] CHECK  (([attendees_count] IS NULL OR [attendees_count]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK_lessons_learned_attendees_count_nonneg]') AND parent_object_id = OBJECT_ID(N'[rdi].[lessons_learned]'))
ALTER TABLE [rdi].[lessons_learned] CHECK CONSTRAINT [CK_lessons_learned_attendees_count_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK_lessons_learned_view_count_nonneg]') AND parent_object_id = OBJECT_ID(N'[rdi].[lessons_learned]'))
ALTER TABLE [rdi].[lessons_learned]  WITH CHECK ADD  CONSTRAINT [CK_lessons_learned_view_count_nonneg] CHECK  (([view_count] IS NULL OR [view_count]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK_lessons_learned_view_count_nonneg]') AND parent_object_id = OBJECT_ID(N'[rdi].[lessons_learned]'))
ALTER TABLE [rdi].[lessons_learned] CHECK CONSTRAINT [CK_lessons_learned_view_count_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rdi].[tr_lessons_learned_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_lessons_learned_audit] ON [rdi].[lessons_learned]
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
        VALUES (''lessons_learned'', ''rdi'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [rdi].[lessons_learned] ENABLE TRIGGER [tr_lessons_learned_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rdi].[TR_lessons_learned_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rdi].[TR_lessons_learned_modified_at] ON [rdi].[lessons_learned] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [rdi].[lessons_learned] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [rdi].[lessons_learned] ENABLE TRIGGER [TR_lessons_learned_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rdi].[trg_audit_rdi_lessons_learned]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_rdi_lessons_learned] ON [rdi].[lessons_learned]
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
                    ''rdi.lessons_learned'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [rdi].[lessons_learned] ENABLE TRIGGER [trg_audit_rdi_lessons_learned]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[material_trials]') AND type in (N'U'))
BEGIN
CREATE TABLE [rdi].[material_trials](
	[id] [uniqueidentifier] NOT NULL,
	[trial_code] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[experiment_id] [uniqueidentifier] NOT NULL,
	[material_grade] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[material_supplier] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[heat_number] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[specimen_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[yield_strength_mpa] [decimal](8, 2) NULL,
	[tensile_strength_mpa] [decimal](8, 2) NULL,
	[elongation_pct] [decimal](5, 2) NULL,
	[reduction_area_pct] [decimal](5, 2) NULL,
	[hardness_hv] [decimal](6, 1) NULL,
	[hardness_hrc] [decimal](4, 1) NULL,
	[youngs_modulus_gpa] [decimal](6, 1) NULL,
	[fatigue_cycles] [int] NULL,
	[impact_energy_j] [decimal](6, 1) NULL,
	[grain_size_astm] [decimal](3, 1) NULL,
	[heat_treatment] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[surface_treatment] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[result] [varchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[meets_spec] [bit] NULL,
	[deviation_notes] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[purchase_order_id] [uniqueidentifier] NULL,
	[tested_by] [uniqueidentifier] NULL,
	[tested_date] [date] NULL,
	[created_at] [datetime2](3) NOT NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [PK_rdi_material_trials] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_rdi_mt_code] UNIQUE NONCLUSTERED 
(
	[trial_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[material_trials]') AND name = N'idx_FK_rdi_material_trials_company')
CREATE NONCLUSTERED INDEX [idx_FK_rdi_material_trials_company] ON [rdi].[material_trials]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[material_trials]') AND name = N'IX_material_trials_purchase_order_id_fk')
CREATE NONCLUSTERED INDEX [IX_material_trials_purchase_order_id_fk] ON [rdi].[material_trials]
(
	[purchase_order_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[material_trials]') AND name = N'IX_rdi_mt_experiment')
CREATE NONCLUSTERED INDEX [IX_rdi_mt_experiment] ON [rdi].[material_trials]
(
	[experiment_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[material_trials]') AND name = N'IX_rdi_mt_material')
CREATE NONCLUSTERED INDEX [IX_rdi_mt_material] ON [rdi].[material_trials]
(
	[material_grade] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[material_trials]') AND name = N'IX_rdi_mt_result')
CREATE NONCLUSTERED INDEX [IX_rdi_mt_result] ON [rdi].[material_trials]
(
	[result] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__material_tri__id__546D390A]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[material_trials] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__material___resul__5749A5B5]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[material_trials] ADD  DEFAULT ('pending') FOR [result]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__material___creat__5931EE27]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[material_trials] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__material___modif__5A261260]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[material_trials] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__material___is_ac__5B1A3699]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[material_trials] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__material___is_de__113A48DB]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[material_trials] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_material_trials_purchase_order_id]') AND parent_object_id = OBJECT_ID(N'[rdi].[material_trials]'))
ALTER TABLE [rdi].[material_trials]  WITH CHECK ADD  CONSTRAINT [FK_material_trials_purchase_order_id] FOREIGN KEY([purchase_order_id])
REFERENCES [procurement].[purchase_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_material_trials_purchase_order_id]') AND parent_object_id = OBJECT_ID(N'[rdi].[material_trials]'))
ALTER TABLE [rdi].[material_trials] CHECK CONSTRAINT [FK_material_trials_purchase_order_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_rdi_material_trials_company]') AND parent_object_id = OBJECT_ID(N'[rdi].[material_trials]'))
ALTER TABLE [rdi].[material_trials]  WITH CHECK ADD  CONSTRAINT [FK_rdi_material_trials_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_rdi_material_trials_company]') AND parent_object_id = OBJECT_ID(N'[rdi].[material_trials]'))
ALTER TABLE [rdi].[material_trials] CHECK CONSTRAINT [FK_rdi_material_trials_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_rdi_mt_experiment]') AND parent_object_id = OBJECT_ID(N'[rdi].[material_trials]'))
ALTER TABLE [rdi].[material_trials]  WITH CHECK ADD  CONSTRAINT [FK_rdi_mt_experiment] FOREIGN KEY([experiment_id])
REFERENCES [rdi].[experiments] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_rdi_mt_experiment]') AND parent_object_id = OBJECT_ID(N'[rdi].[material_trials]'))
ALTER TABLE [rdi].[material_trials] CHECK CONSTRAINT [FK_rdi_mt_experiment]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK__material___resul__583DC9EE]') AND parent_object_id = OBJECT_ID(N'[rdi].[material_trials]'))
ALTER TABLE [rdi].[material_trials]  WITH CHECK ADD CHECK  (([result]='marginal' OR [result]='fail' OR [result]='pass' OR [result]='pending'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK__material___speci__5655817C]') AND parent_object_id = OBJECT_ID(N'[rdi].[material_trials]'))
ALTER TABLE [rdi].[material_trials]  WITH CHECK ADD CHECK  (([specimen_type] IS NULL OR ([specimen_type]='metallographic' OR [specimen_type]='hardness' OR [specimen_type]='fatigue' OR [specimen_type]='notched' OR [specimen_type]='round' OR [specimen_type]='flat')))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK_material_trials_elongation_pct_pct]') AND parent_object_id = OBJECT_ID(N'[rdi].[material_trials]'))
ALTER TABLE [rdi].[material_trials]  WITH CHECK ADD  CONSTRAINT [CK_material_trials_elongation_pct_pct] CHECK  (([elongation_pct] IS NULL OR [elongation_pct]>=(0) AND [elongation_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK_material_trials_elongation_pct_pct]') AND parent_object_id = OBJECT_ID(N'[rdi].[material_trials]'))
ALTER TABLE [rdi].[material_trials] CHECK CONSTRAINT [CK_material_trials_elongation_pct_pct]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK_material_trials_reduction_area_pct_pct]') AND parent_object_id = OBJECT_ID(N'[rdi].[material_trials]'))
ALTER TABLE [rdi].[material_trials]  WITH CHECK ADD  CONSTRAINT [CK_material_trials_reduction_area_pct_pct] CHECK  (([reduction_area_pct] IS NULL OR [reduction_area_pct]>=(0) AND [reduction_area_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK_material_trials_reduction_area_pct_pct]') AND parent_object_id = OBJECT_ID(N'[rdi].[material_trials]'))
ALTER TABLE [rdi].[material_trials] CHECK CONSTRAINT [CK_material_trials_reduction_area_pct_pct]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rdi].[tr_material_trials_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_material_trials_audit] ON [rdi].[material_trials]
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
        VALUES (''material_trials'', ''rdi'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [rdi].[material_trials] ENABLE TRIGGER [tr_material_trials_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rdi].[TR_material_trials_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rdi].[TR_material_trials_modified_at] ON [rdi].[material_trials] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [rdi].[material_trials] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [rdi].[material_trials] ENABLE TRIGGER [TR_material_trials_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rdi].[trg_audit_rdi_material_trials]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_rdi_material_trials] ON [rdi].[material_trials]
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
                    ''rdi.material_trials'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [rdi].[material_trials] ENABLE TRIGGER [trg_audit_rdi_material_trials]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[project_budget]') AND type in (N'U'))
BEGIN
CREATE TABLE [rdi].[project_budget](
	[id] [uniqueidentifier] NOT NULL,
	[research_project_id] [uniqueidentifier] NOT NULL,
	[budget_category] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[rdi_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[budget_eur] [decimal](12, 2) NOT NULL,
	[actual_eur] [decimal](12, 2) NOT NULL,
	[committed_eur] [decimal](12, 2) NOT NULL,
	[deviation_eur]  AS ([actual_eur]-[budget_eur]) PERSISTED,
	[deviation_pct]  AS (case when [budget_eur]>(0) then CONVERT([decimal](6,2),(([actual_eur]-[budget_eur])*(100.0))/[budget_eur]) else (0) end) PERSISTED,
	[fiscal_year] [int] NOT NULL,
	[fiscal_quarter] [tinyint] NULL,
	[justification_notes] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[invoice_refs] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[purchase_order_id] [uniqueidentifier] NULL,
	[created_by] [uniqueidentifier] NULL,
	[created_at] [datetime2](3) NOT NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [PK_rdi_project_budget] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[project_budget]') AND name = N'idx_FK_rdi_project_budget_company')
CREATE NONCLUSTERED INDEX [idx_FK_rdi_project_budget_company] ON [rdi].[project_budget]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[project_budget]') AND name = N'IX_project_budget_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_project_budget_created_by_fk] ON [rdi].[project_budget]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[project_budget]') AND name = N'IX_project_budget_purchase_order_id_fk')
CREATE NONCLUSTERED INDEX [IX_project_budget_purchase_order_id_fk] ON [rdi].[project_budget]
(
	[purchase_order_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[project_budget]') AND name = N'IX_rdi_pb_category')
CREATE NONCLUSTERED INDEX [IX_rdi_pb_category] ON [rdi].[project_budget]
(
	[budget_category] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[project_budget]') AND name = N'IX_rdi_pb_project')
CREATE NONCLUSTERED INDEX [IX_rdi_pb_project] ON [rdi].[project_budget]
(
	[research_project_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[project_budget]') AND name = N'IX_rdi_pb_year')
CREATE NONCLUSTERED INDEX [IX_rdi_pb_year] ON [rdi].[project_budget]
(
	[fiscal_year] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__project_budg__id__6E2D0B0D]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[project_budget] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__project_b__rdi_t__710977B8]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[project_budget] ADD  DEFAULT ('development') FOR [rdi_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__project_b__budge__72F1C02A]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[project_budget] ADD  DEFAULT ((0)) FOR [budget_eur]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__project_b__actua__73E5E463]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[project_budget] ADD  DEFAULT ((0)) FOR [actual_eur]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__project_b__commi__74DA089C]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[project_budget] ADD  DEFAULT ((0)) FOR [committed_eur]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__project_b__fisca__75CE2CD5]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[project_budget] ADD  DEFAULT (datepart(year,getdate())) FOR [fiscal_year]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__project_b__creat__77B67547]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[project_budget] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__project_b__modif__78AA9980]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[project_budget] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__project_b__is_ac__799EBDB9]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[project_budget] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__project_b__is_de__122E6D14]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[project_budget] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_project_budget_created_by]') AND parent_object_id = OBJECT_ID(N'[rdi].[project_budget]'))
ALTER TABLE [rdi].[project_budget]  WITH CHECK ADD  CONSTRAINT [FK_project_budget_created_by] FOREIGN KEY([created_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_project_budget_created_by]') AND parent_object_id = OBJECT_ID(N'[rdi].[project_budget]'))
ALTER TABLE [rdi].[project_budget] CHECK CONSTRAINT [FK_project_budget_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_project_budget_purchase_order_id]') AND parent_object_id = OBJECT_ID(N'[rdi].[project_budget]'))
ALTER TABLE [rdi].[project_budget]  WITH CHECK ADD  CONSTRAINT [FK_project_budget_purchase_order_id] FOREIGN KEY([purchase_order_id])
REFERENCES [procurement].[purchase_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_project_budget_purchase_order_id]') AND parent_object_id = OBJECT_ID(N'[rdi].[project_budget]'))
ALTER TABLE [rdi].[project_budget] CHECK CONSTRAINT [FK_project_budget_purchase_order_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_rdi_pb_project]') AND parent_object_id = OBJECT_ID(N'[rdi].[project_budget]'))
ALTER TABLE [rdi].[project_budget]  WITH CHECK ADD  CONSTRAINT [FK_rdi_pb_project] FOREIGN KEY([research_project_id])
REFERENCES [rdi].[research_projects] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_rdi_pb_project]') AND parent_object_id = OBJECT_ID(N'[rdi].[project_budget]'))
ALTER TABLE [rdi].[project_budget] CHECK CONSTRAINT [FK_rdi_pb_project]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_rdi_project_budget_company]') AND parent_object_id = OBJECT_ID(N'[rdi].[project_budget]'))
ALTER TABLE [rdi].[project_budget]  WITH CHECK ADD  CONSTRAINT [FK_rdi_project_budget_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_rdi_project_budget_company]') AND parent_object_id = OBJECT_ID(N'[rdi].[project_budget]'))
ALTER TABLE [rdi].[project_budget] CHECK CONSTRAINT [FK_rdi_project_budget_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK__project_b__budge__7015537F]') AND parent_object_id = OBJECT_ID(N'[rdi].[project_budget]'))
ALTER TABLE [rdi].[project_budget]  WITH CHECK ADD CHECK  (([budget_category]='overhead' OR [budget_category]='collaboration' OR [budget_category]='testing' OR [budget_category]='prototyping' OR [budget_category]='software_licenses' OR [budget_category]='travel' OR [budget_category]='patent_costs' OR [budget_category]='external_services' OR [budget_category]='equipment_amortization' OR [budget_category]='materials' OR [budget_category]='personnel'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK__project_b__fisca__76C2510E]') AND parent_object_id = OBJECT_ID(N'[rdi].[project_budget]'))
ALTER TABLE [rdi].[project_budget]  WITH CHECK ADD CHECK  (([fiscal_quarter] IS NULL OR [fiscal_quarter]>=(1) AND [fiscal_quarter]<=(4)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK__project_b__rdi_t__71FD9BF1]') AND parent_object_id = OBJECT_ID(N'[rdi].[project_budget]'))
ALTER TABLE [rdi].[project_budget]  WITH CHECK ADD CHECK  (([rdi_type]='innovation' OR [rdi_type]='development' OR [rdi_type]='research'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK_project_budget_actual_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[rdi].[project_budget]'))
ALTER TABLE [rdi].[project_budget]  WITH CHECK ADD  CONSTRAINT [CK_project_budget_actual_eur_nonneg] CHECK  (([actual_eur] IS NULL OR [actual_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK_project_budget_actual_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[rdi].[project_budget]'))
ALTER TABLE [rdi].[project_budget] CHECK CONSTRAINT [CK_project_budget_actual_eur_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK_project_budget_committed_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[rdi].[project_budget]'))
ALTER TABLE [rdi].[project_budget]  WITH CHECK ADD  CONSTRAINT [CK_project_budget_committed_eur_nonneg] CHECK  (([committed_eur] IS NULL OR [committed_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK_project_budget_committed_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[rdi].[project_budget]'))
ALTER TABLE [rdi].[project_budget] CHECK CONSTRAINT [CK_project_budget_committed_eur_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK_project_budget_nonneg]') AND parent_object_id = OBJECT_ID(N'[rdi].[project_budget]'))
ALTER TABLE [rdi].[project_budget]  WITH CHECK ADD  CONSTRAINT [CK_project_budget_nonneg] CHECK  (([budget_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK_project_budget_nonneg]') AND parent_object_id = OBJECT_ID(N'[rdi].[project_budget]'))
ALTER TABLE [rdi].[project_budget] CHECK CONSTRAINT [CK_project_budget_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rdi].[tr_project_budget_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_project_budget_audit] ON [rdi].[project_budget]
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
        VALUES (''project_budget'', ''rdi'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [rdi].[project_budget] ENABLE TRIGGER [tr_project_budget_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rdi].[TR_rdi_budget_sync_cost]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rdi].[TR_rdi_budget_sync_cost] ON [rdi].[project_budget] AFTER INSERT, UPDATE, DELETE AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @project_ids TABLE (id UNIQUEIDENTIFIER);
    INSERT INTO @project_ids SELECT DISTINCT research_project_id FROM inserted UNION SELECT DISTINCT research_project_id FROM deleted;
    UPDATE rp SET actual_cost_eur = ISNULL((SELECT SUM(pb.actual_eur) FROM rdi.project_budget pb WHERE pb.research_project_id = rp.id AND pb.is_active = 1), 0), modified_at = SYSDATETIME()
    FROM rdi.research_projects rp WHERE rp.id IN (SELECT id FROM @project_ids);
END;
' 
GO
ALTER TABLE [rdi].[project_budget] ENABLE TRIGGER [TR_rdi_budget_sync_cost]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rdi].[trg_audit_rdi_project_budget]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_rdi_project_budget] ON [rdi].[project_budget]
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
                    ''rdi.project_budget'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [rdi].[project_budget] ENABLE TRIGGER [trg_audit_rdi_project_budget]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[project_team]') AND type in (N'U'))
BEGIN
CREATE TABLE [rdi].[project_team](
	[id] [uniqueidentifier] NOT NULL,
	[research_project_id] [uniqueidentifier] NOT NULL,
	[staff_id] [uniqueidentifier] NOT NULL,
	[team_role] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[dedication_pct] [decimal](5, 2) NOT NULL,
	[hours_planned] [decimal](8, 2) NULL,
	[hours_actual] [decimal](8, 2) NOT NULL,
	[hourly_cost_eur] [decimal](8, 2) NULL,
	[start_date] [date] NOT NULL,
	[end_date] [date] NULL,
	[min_iluo_level] [char](1) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](3) NOT NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [PK_rdi_project_team] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_rdi_pt_staff_project] UNIQUE NONCLUSTERED 
(
	[research_project_id] ASC,
	[staff_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[project_team]') AND name = N'idx_FK_rdi_project_team_company')
CREATE NONCLUSTERED INDEX [idx_FK_rdi_project_team_company] ON [rdi].[project_team]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[project_team]') AND name = N'IX_rdi_pt_role')
CREATE NONCLUSTERED INDEX [IX_rdi_pt_role] ON [rdi].[project_team]
(
	[team_role] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[project_team]') AND name = N'IX_rdi_pt_staff')
CREATE NONCLUSTERED INDEX [IX_rdi_pt_staff] ON [rdi].[project_team]
(
	[staff_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__project_team__id__5FDEEBB6]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[project_team] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__project_t__team___61C73428]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[project_team] ADD  DEFAULT ('researcher') FOR [team_role]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__project_t__dedic__63AF7C9A]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[project_team] ADD  DEFAULT ((100)) FOR [dedication_pct]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__project_t__hours__6597C50C]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[project_team] ADD  DEFAULT ((0)) FOR [hours_actual]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__project_t__start__668BE945]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[project_team] ADD  DEFAULT (CONVERT([date],getdate())) FOR [start_date]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__project_t__creat__687431B7]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[project_team] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__project_t__modif__696855F0]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[project_team] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__project_t__is_ac__6A5C7A29]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[project_team] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__project_t__is_de__1322914D]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[project_team] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_project_team_staff_id]') AND parent_object_id = OBJECT_ID(N'[rdi].[project_team]'))
ALTER TABLE [rdi].[project_team]  WITH CHECK ADD  CONSTRAINT [FK_project_team_staff_id] FOREIGN KEY([staff_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_project_team_staff_id]') AND parent_object_id = OBJECT_ID(N'[rdi].[project_team]'))
ALTER TABLE [rdi].[project_team] CHECK CONSTRAINT [FK_project_team_staff_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_rdi_project_team_company]') AND parent_object_id = OBJECT_ID(N'[rdi].[project_team]'))
ALTER TABLE [rdi].[project_team]  WITH CHECK ADD  CONSTRAINT [FK_rdi_project_team_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_rdi_project_team_company]') AND parent_object_id = OBJECT_ID(N'[rdi].[project_team]'))
ALTER TABLE [rdi].[project_team] CHECK CONSTRAINT [FK_rdi_project_team_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_rdi_pt_project]') AND parent_object_id = OBJECT_ID(N'[rdi].[project_team]'))
ALTER TABLE [rdi].[project_team]  WITH CHECK ADD  CONSTRAINT [FK_rdi_pt_project] FOREIGN KEY([research_project_id])
REFERENCES [rdi].[research_projects] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_rdi_pt_project]') AND parent_object_id = OBJECT_ID(N'[rdi].[project_team]'))
ALTER TABLE [rdi].[project_team] CHECK CONSTRAINT [FK_rdi_pt_project]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CHK_rdi_project_team_hourly_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[rdi].[project_team]'))
ALTER TABLE [rdi].[project_team]  WITH CHECK ADD  CONSTRAINT [CHK_rdi_project_team_hourly_cost_eur_nn] CHECK  (([hourly_cost_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CHK_rdi_project_team_hourly_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[rdi].[project_team]'))
ALTER TABLE [rdi].[project_team] CHECK CONSTRAINT [CHK_rdi_project_team_hourly_cost_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK__project_t__dedic__64A3A0D3]') AND parent_object_id = OBJECT_ID(N'[rdi].[project_team]'))
ALTER TABLE [rdi].[project_team]  WITH CHECK ADD CHECK  (([dedication_pct]>=(0) AND [dedication_pct]<=(100)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK__project_t__min_i__67800D7E]') AND parent_object_id = OBJECT_ID(N'[rdi].[project_team]'))
ALTER TABLE [rdi].[project_team]  WITH CHECK ADD CHECK  (([min_iluo_level] IS NULL OR ([min_iluo_level]='O' OR [min_iluo_level]='U' OR [min_iluo_level]='L' OR [min_iluo_level]='I')))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK__project_t__team___62BB5861]') AND parent_object_id = OBJECT_ID(N'[rdi].[project_team]'))
ALTER TABLE [rdi].[project_team]  WITH CHECK ADD CHECK  (([team_role]='external_collaborator' OR [team_role]='intern' OR [team_role]='technician' OR [team_role]='researcher' OR [team_role]='co_investigator' OR [team_role]='principal_investigator'))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rdi].[tr_project_team_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_project_team_audit] ON [rdi].[project_team]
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
        VALUES (''project_team'', ''rdi'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [rdi].[project_team] ENABLE TRIGGER [tr_project_team_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rdi].[TR_project_team_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rdi].[TR_project_team_modified_at] ON [rdi].[project_team] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [rdi].[project_team] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [rdi].[project_team] ENABLE TRIGGER [TR_project_team_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rdi].[trg_audit_rdi_project_team]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_rdi_project_team] ON [rdi].[project_team]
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
                    ''rdi.project_team'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [rdi].[project_team] ENABLE TRIGGER [trg_audit_rdi_project_team]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[research_projects]') AND type in (N'U'))
BEGIN
CREATE TABLE [rdi].[research_projects](
	[id] [uniqueidentifier] NOT NULL,
	[project_code] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[title] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[rdi_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[trl_current] [tinyint] NOT NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[confidentiality] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[apqp_phase] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[uncertainty_level] [varchar](15) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[expected_co2_reduction_pct] [decimal](5, 2) NULL,
	[expected_scrap_reduction_pct] [decimal](5, 2) NULL,
	[expected_energy_saving_pct] [decimal](5, 2) NULL,
	[human_impact_assessment] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[sdg_tags] [varchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[customer_involvement] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[customer_id] [uniqueidentifier] NULL,
	[proposed_date] [date] NOT NULL,
	[approved_date] [date] NULL,
	[start_date] [date] NULL,
	[target_end_date] [date] NULL,
	[actual_end_date] [date] NULL,
	[budget_total_eur] [decimal](12, 2) NULL,
	[actual_cost_eur] [decimal](12, 2) NOT NULL,
	[budget_consumed_pct]  AS (case when [budget_total_eur]>(0) then CONVERT([decimal](5,1),([actual_cost_eur]*(100.0))/[budget_total_eur]) else (0) end) PERSISTED,
	[commercial_project_id] [uniqueidentifier] NULL,
	[fmea_design_id] [uniqueidentifier] NULL,
	[digital_twin_id] [uniqueidentifier] NULL,
	[vda_audit_required] [bit] NOT NULL,
	[vda_audit_id] [uniqueidentifier] NULL,
	[created_by] [uniqueidentifier] NULL,
	[created_at] [datetime2](3) NOT NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [PK_rdi_research_projects] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_rdi_project_code] UNIQUE NONCLUSTERED 
(
	[project_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[research_projects]') AND name = N'IX_rdi_rp_company')
CREATE NONCLUSTERED INDEX [IX_rdi_rp_company] ON [rdi].[research_projects]
(
	[company_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[research_projects]') AND name = N'IX_rdi_rp_confidentiality')
CREATE NONCLUSTERED INDEX [IX_rdi_rp_confidentiality] ON [rdi].[research_projects]
(
	[confidentiality] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[research_projects]') AND name = N'IX_rdi_rp_status')
CREATE NONCLUSTERED INDEX [IX_rdi_rp_status] ON [rdi].[research_projects]
(
	[status] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[research_projects]') AND name = N'IX_rdi_rp_trl')
CREATE NONCLUSTERED INDEX [IX_rdi_rp_trl] ON [rdi].[research_projects]
(
	[trl_current] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[research_projects]') AND name = N'IX_rdi_rp_type')
CREATE NONCLUSTERED INDEX [IX_rdi_rp_type] ON [rdi].[research_projects]
(
	[rdi_type] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[research_projects]') AND name = N'IX_research_projects_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_research_projects_created_by_fk] ON [rdi].[research_projects]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[research_projects]') AND name = N'IX_research_projects_customer_id_fk')
CREATE NONCLUSTERED INDEX [IX_research_projects_customer_id_fk] ON [rdi].[research_projects]
(
	[customer_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[research_projects]') AND name = N'IX_research_projects_digital_twin_id_fk')
CREATE NONCLUSTERED INDEX [IX_research_projects_digital_twin_id_fk] ON [rdi].[research_projects]
(
	[digital_twin_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__research_pro__id__741AEE8D]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[research_projects] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__research___rdi_t__760336FF]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[research_projects] ADD  DEFAULT ('development') FOR [rdi_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__research___trl_c__77EB7F71]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[research_projects] ADD  DEFAULT ((1)) FOR [trl_current]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__research___statu__79D3C7E3]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[research_projects] ADD  DEFAULT ('proposed') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__research___confi__7BBC1055]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[research_projects] ADD  DEFAULT ('internal') FOR [confidentiality]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__research___uncer__7E987D00]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[research_projects] ADD  DEFAULT ('medium') FOR [uncertainty_level]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__research___custo__0080C572]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[research_projects] ADD  DEFAULT ('none') FOR [customer_involvement]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__research___propo__02690DE4]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[research_projects] ADD  DEFAULT (CONVERT([date],getdate())) FOR [proposed_date]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__research___actua__035D321D]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[research_projects] ADD  DEFAULT ((0)) FOR [actual_cost_eur]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__research___vda_a__04515656]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[research_projects] ADD  DEFAULT ((0)) FOR [vda_audit_required]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__research___creat__05457A8F]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[research_projects] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__research___modif__06399EC8]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[research_projects] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__research___is_ac__072DC301]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[research_projects] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__research___is_de__1416B586]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[research_projects] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_rdi_research_projects_company]') AND parent_object_id = OBJECT_ID(N'[rdi].[research_projects]'))
ALTER TABLE [rdi].[research_projects]  WITH CHECK ADD  CONSTRAINT [FK_rdi_research_projects_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_rdi_research_projects_company]') AND parent_object_id = OBJECT_ID(N'[rdi].[research_projects]'))
ALTER TABLE [rdi].[research_projects] CHECK CONSTRAINT [FK_rdi_research_projects_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_research_projects_created_by]') AND parent_object_id = OBJECT_ID(N'[rdi].[research_projects]'))
ALTER TABLE [rdi].[research_projects]  WITH CHECK ADD  CONSTRAINT [FK_research_projects_created_by] FOREIGN KEY([created_by])
REFERENCES [dome_iam].[users] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_research_projects_created_by]') AND parent_object_id = OBJECT_ID(N'[rdi].[research_projects]'))
ALTER TABLE [rdi].[research_projects] CHECK CONSTRAINT [FK_research_projects_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_research_projects_customer_id]') AND parent_object_id = OBJECT_ID(N'[rdi].[research_projects]'))
ALTER TABLE [rdi].[research_projects]  WITH CHECK ADD  CONSTRAINT [FK_research_projects_customer_id] FOREIGN KEY([customer_id])
REFERENCES [engineering].[customers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_research_projects_customer_id]') AND parent_object_id = OBJECT_ID(N'[rdi].[research_projects]'))
ALTER TABLE [rdi].[research_projects] CHECK CONSTRAINT [FK_research_projects_customer_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_research_projects_digital_twin_id]') AND parent_object_id = OBJECT_ID(N'[rdi].[research_projects]'))
ALTER TABLE [rdi].[research_projects]  WITH CHECK ADD  CONSTRAINT [FK_research_projects_digital_twin_id] FOREIGN KEY([digital_twin_id])
REFERENCES [engineering].[component_instances] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_research_projects_digital_twin_id]') AND parent_object_id = OBJECT_ID(N'[rdi].[research_projects]'))
ALTER TABLE [rdi].[research_projects] CHECK CONSTRAINT [FK_research_projects_digital_twin_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CHK_rdi_research_projects_actual_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[rdi].[research_projects]'))
ALTER TABLE [rdi].[research_projects]  WITH CHECK ADD  CONSTRAINT [CHK_rdi_research_projects_actual_cost_eur_nn] CHECK  (([actual_cost_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CHK_rdi_research_projects_actual_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[rdi].[research_projects]'))
ALTER TABLE [rdi].[research_projects] CHECK CONSTRAINT [CHK_rdi_research_projects_actual_cost_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CHK_rdi_research_projects_budget_total_eur_nn]') AND parent_object_id = OBJECT_ID(N'[rdi].[research_projects]'))
ALTER TABLE [rdi].[research_projects]  WITH CHECK ADD  CONSTRAINT [CHK_rdi_research_projects_budget_total_eur_nn] CHECK  (([budget_total_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CHK_rdi_research_projects_budget_total_eur_nn]') AND parent_object_id = OBJECT_ID(N'[rdi].[research_projects]'))
ALTER TABLE [rdi].[research_projects] CHECK CONSTRAINT [CHK_rdi_research_projects_budget_total_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK__research___apqp___7DA458C7]') AND parent_object_id = OBJECT_ID(N'[rdi].[research_projects]'))
ALTER TABLE [rdi].[research_projects]  WITH CHECK ADD CHECK  (([apqp_phase]='production' OR [apqp_phase]='validation' OR [apqp_phase]='process' OR [apqp_phase]='design' OR [apqp_phase]='plan'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK__research___confi__7CB0348E]') AND parent_object_id = OBJECT_ID(N'[rdi].[research_projects]'))
ALTER TABLE [rdi].[research_projects]  WITH CHECK ADD CHECK  (([confidentiality]='secret' OR [confidentiality]='confidential' OR [confidentiality]='internal' OR [confidentiality]='public'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK__research___custo__0174E9AB]') AND parent_object_id = OBJECT_ID(N'[rdi].[research_projects]'))
ALTER TABLE [rdi].[research_projects]  WITH CHECK ADD CHECK  (([customer_involvement]='customer_led' OR [customer_involvement]='co_development' OR [customer_involvement]='consulted' OR [customer_involvement]='informed' OR [customer_involvement]='none'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK__research___rdi_t__76F75B38]') AND parent_object_id = OBJECT_ID(N'[rdi].[research_projects]'))
ALTER TABLE [rdi].[research_projects]  WITH CHECK ADD CHECK  (([rdi_type]='innovation' OR [rdi_type]='development' OR [rdi_type]='research'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK__research___statu__7AC7EC1C]') AND parent_object_id = OBJECT_ID(N'[rdi].[research_projects]'))
ALTER TABLE [rdi].[research_projects]  WITH CHECK ADD CHECK  (([status]='archived' OR [status]='cancelled' OR [status]='completed_partial' OR [status]='completed_success' OR [status]='on_hold' OR [status]='active' OR [status]='approved' OR [status]='proposed'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK__research___trl_c__78DFA3AA]') AND parent_object_id = OBJECT_ID(N'[rdi].[research_projects]'))
ALTER TABLE [rdi].[research_projects]  WITH CHECK ADD CHECK  (([trl_current]>=(1) AND [trl_current]<=(9)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK__research___uncer__7F8CA139]') AND parent_object_id = OBJECT_ID(N'[rdi].[research_projects]'))
ALTER TABLE [rdi].[research_projects]  WITH CHECK ADD CHECK  (([uncertainty_level]='breakthrough' OR [uncertainty_level]='high' OR [uncertainty_level]='medium' OR [uncertainty_level]='low'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK_research_projects_budget_pct_nonneg]') AND parent_object_id = OBJECT_ID(N'[rdi].[research_projects]'))
ALTER TABLE [rdi].[research_projects]  WITH CHECK ADD  CONSTRAINT [CK_research_projects_budget_pct_nonneg] CHECK  (([budget_consumed_pct]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK_research_projects_budget_pct_nonneg]') AND parent_object_id = OBJECT_ID(N'[rdi].[research_projects]'))
ALTER TABLE [rdi].[research_projects] CHECK CONSTRAINT [CK_research_projects_budget_pct_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK_research_projects_expected_co2_reduction_pct_pct]') AND parent_object_id = OBJECT_ID(N'[rdi].[research_projects]'))
ALTER TABLE [rdi].[research_projects]  WITH CHECK ADD  CONSTRAINT [CK_research_projects_expected_co2_reduction_pct_pct] CHECK  (([expected_co2_reduction_pct] IS NULL OR [expected_co2_reduction_pct]>=(0) AND [expected_co2_reduction_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK_research_projects_expected_co2_reduction_pct_pct]') AND parent_object_id = OBJECT_ID(N'[rdi].[research_projects]'))
ALTER TABLE [rdi].[research_projects] CHECK CONSTRAINT [CK_research_projects_expected_co2_reduction_pct_pct]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK_research_projects_expected_energy_saving_pct_pct]') AND parent_object_id = OBJECT_ID(N'[rdi].[research_projects]'))
ALTER TABLE [rdi].[research_projects]  WITH CHECK ADD  CONSTRAINT [CK_research_projects_expected_energy_saving_pct_pct] CHECK  (([expected_energy_saving_pct] IS NULL OR [expected_energy_saving_pct]>=(0) AND [expected_energy_saving_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK_research_projects_expected_energy_saving_pct_pct]') AND parent_object_id = OBJECT_ID(N'[rdi].[research_projects]'))
ALTER TABLE [rdi].[research_projects] CHECK CONSTRAINT [CK_research_projects_expected_energy_saving_pct_pct]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK_research_projects_expected_scrap_reduction_pct_pct]') AND parent_object_id = OBJECT_ID(N'[rdi].[research_projects]'))
ALTER TABLE [rdi].[research_projects]  WITH CHECK ADD  CONSTRAINT [CK_research_projects_expected_scrap_reduction_pct_pct] CHECK  (([expected_scrap_reduction_pct] IS NULL OR [expected_scrap_reduction_pct]>=(0) AND [expected_scrap_reduction_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK_research_projects_expected_scrap_reduction_pct_pct]') AND parent_object_id = OBJECT_ID(N'[rdi].[research_projects]'))
ALTER TABLE [rdi].[research_projects] CHECK CONSTRAINT [CK_research_projects_expected_scrap_reduction_pct_pct]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rdi].[TR_rdi_rp_modified]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rdi].[TR_rdi_rp_modified] ON [rdi].[research_projects] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at)
    BEGIN
        UPDATE rp SET modified_at = SYSDATETIME() FROM rdi.research_projects rp INNER JOIN inserted i ON rp.id = i.id;
    END
END;
' 
GO
ALTER TABLE [rdi].[research_projects] ENABLE TRIGGER [TR_rdi_rp_modified]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rdi].[TR_rdi_secret_access_aegis]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rdi].[TR_rdi_secret_access_aegis] ON [rdi].[research_projects] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF UPDATE(confidentiality)
    BEGIN
        INSERT INTO dome_sec.aegis_alerts (alert_type, severity, source_table, sql_text, attacker_login, attacker_host, detected_at, is_acknowledged)
        SELECT ''CONFIDENTIALITY_CHANGE'', ''high'', ''rdi.research_projects'',
            N''Cambio confidencialidad proyecto I+D '' + i.project_code + N'': '' + d.confidentiality + N'' -> '' + i.confidentiality,
            SYSTEM_USER, HOST_NAME(), SYSDATETIME(), 0
        FROM inserted i JOIN deleted d ON i.id = d.id
        WHERE d.confidentiality = ''secret'' AND i.confidentiality != ''secret'';
    END
END;
' 
GO
ALTER TABLE [rdi].[research_projects] ENABLE TRIGGER [TR_rdi_secret_access_aegis]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rdi].[TR_rdi_trl_gate]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rdi].[TR_rdi_trl_gate] ON [rdi].[research_projects] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF UPDATE(trl_current)
    BEGIN
        IF EXISTS (
            SELECT 1 FROM inserted i
            JOIN deleted d ON i.id = d.id
            WHERE i.trl_current >= 6 AND d.trl_current < 6 AND i.fmea_design_id IS NULL
        )
        BEGIN
            RAISERROR(''TRL Gate: No se puede avanzar a TRL6+ sin FMEA de diseno asignado (fmea_design_id).'', 16, 1);
            ROLLBACK TRANSACTION;
            RETURN;
        END
        DECLARE @project_id UNIQUEIDENTIFIER, @exp_count INT;
        SELECT TOP 1 @project_id = i.id FROM inserted i JOIN deleted d ON i.id = d.id WHERE i.trl_current >= 6 AND d.trl_current < 6;
        IF @project_id IS NOT NULL
        BEGIN
            SELECT @exp_count = COUNT(*) FROM rdi.experiments e
            WHERE e.research_project_id = @project_id AND e.status = ''completed'' AND e.repeatability_score >= 80 AND e.is_active = 1;
            IF @exp_count < 3
            BEGIN
                RAISERROR(''TRL Gate: Se requieren minimo 3 experimentos completados con repeatability >= 80%% para TRL6+. Actuales: %d.'', 16, 1, @exp_count);
                ROLLBACK TRANSACTION;
                RETURN;
            END
        END
    END
END;
' 
GO
ALTER TABLE [rdi].[research_projects] ENABLE TRIGGER [TR_rdi_trl_gate]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rdi].[tr_research_projects_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_research_projects_audit] ON [rdi].[research_projects]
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
        VALUES (''research_projects'', ''rdi'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [rdi].[research_projects] ENABLE TRIGGER [tr_research_projects_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rdi].[trg_audit_rdi_research_projects]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_rdi_research_projects] ON [rdi].[research_projects]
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
                    ''rdi.research_projects'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [rdi].[research_projects] ENABLE TRIGGER [trg_audit_rdi_research_projects]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[stamping_trials]') AND type in (N'U'))
BEGIN
CREATE TABLE [rdi].[stamping_trials](
	[id] [uniqueidentifier] NOT NULL,
	[trial_code] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[experiment_id] [uniqueidentifier] NOT NULL,
	[material_grade] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[material_thickness_mm] [decimal](5, 3) NOT NULL,
	[material_width_mm] [decimal](7, 2) NULL,
	[material_supplier] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[coating] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[press_id] [uniqueidentifier] NULL,
	[press_tonnage_tn] [decimal](8, 1) NULL,
	[press_speed_spm] [decimal](6, 1) NULL,
	[press_stroke_mm] [decimal](7, 2) NULL,
	[cushion_pressure_bar] [decimal](7, 2) NULL,
	[transfer_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[servo_curve_programmed] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[servo_curve_actual] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[die_id] [uniqueidentifier] NULL,
	[die_concept] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[lubricant_type] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[lubricant_quantity_g_m2] [decimal](6, 2) NULL,
	[result] [varchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[springback_degrees] [decimal](5, 2) NULL,
	[thinning_max_pct] [decimal](5, 2) NULL,
	[wrinkling_detected] [bit] NOT NULL,
	[cracking_detected] [bit] NOT NULL,
	[surface_quality] [varchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[tonnage_measured_tn] [decimal](8, 1) NULL,
	[simulation_result_id] [uniqueidentifier] NULL,
	[simulation_correlation_pct] [decimal](5, 2) NULL,
	[cad_project_ref] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[observations] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[photo_refs] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[executed_by] [uniqueidentifier] NULL,
	[executed_date] [date] NULL,
	[created_at] [datetime2](3) NOT NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
	[lubricant_type_id] [uniqueidentifier] NULL,
 CONSTRAINT [PK_rdi_stamping_trials] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_rdi_trial_code] UNIQUE NONCLUSTERED 
(
	[trial_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[stamping_trials]') AND name = N'idx_FK_rdi_stamping_trials_company')
CREATE NONCLUSTERED INDEX [idx_FK_rdi_stamping_trials_company] ON [rdi].[stamping_trials]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[stamping_trials]') AND name = N'IX_rdi_st_die')
CREATE NONCLUSTERED INDEX [IX_rdi_st_die] ON [rdi].[stamping_trials]
(
	[die_id] ASC
)
WHERE ([die_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[stamping_trials]') AND name = N'IX_rdi_st_experiment')
CREATE NONCLUSTERED INDEX [IX_rdi_st_experiment] ON [rdi].[stamping_trials]
(
	[experiment_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[stamping_trials]') AND name = N'IX_rdi_st_material')
CREATE NONCLUSTERED INDEX [IX_rdi_st_material] ON [rdi].[stamping_trials]
(
	[material_grade] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[stamping_trials]') AND name = N'IX_rdi_st_result')
CREATE NONCLUSTERED INDEX [IX_rdi_st_result] ON [rdi].[stamping_trials]
(
	[result] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[stamping_trials]') AND name = N'IX_stamping_trials_executed_by_fk')
CREATE NONCLUSTERED INDEX [IX_stamping_trials_executed_by_fk] ON [rdi].[stamping_trials]
(
	[executed_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[stamping_trials]') AND name = N'IX_stamping_trials_press_id_fk')
CREATE NONCLUSTERED INDEX [IX_stamping_trials_press_id_fk] ON [rdi].[stamping_trials]
(
	[press_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__stamping_tri__id__461F19B3]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[stamping_trials] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__stamping___resul__48FB865E]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[stamping_trials] ADD  DEFAULT ('pending') FOR [result]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__stamping___wrink__4AE3CED0]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[stamping_trials] ADD  DEFAULT ((0)) FOR [wrinkling_detected]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__stamping___crack__4BD7F309]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[stamping_trials] ADD  DEFAULT ((0)) FOR [cracking_detected]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__stamping___creat__4DC03B7B]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[stamping_trials] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__stamping___modif__4EB45FB4]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[stamping_trials] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__stamping___is_ac__4FA883ED]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[stamping_trials] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__stamping___is_de__150AD9BF]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[stamping_trials] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_rdi_st_experiment]') AND parent_object_id = OBJECT_ID(N'[rdi].[stamping_trials]'))
ALTER TABLE [rdi].[stamping_trials]  WITH CHECK ADD  CONSTRAINT [FK_rdi_st_experiment] FOREIGN KEY([experiment_id])
REFERENCES [rdi].[experiments] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_rdi_st_experiment]') AND parent_object_id = OBJECT_ID(N'[rdi].[stamping_trials]'))
ALTER TABLE [rdi].[stamping_trials] CHECK CONSTRAINT [FK_rdi_st_experiment]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_rdi_stamping_trials_company]') AND parent_object_id = OBJECT_ID(N'[rdi].[stamping_trials]'))
ALTER TABLE [rdi].[stamping_trials]  WITH CHECK ADD  CONSTRAINT [FK_rdi_stamping_trials_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_rdi_stamping_trials_company]') AND parent_object_id = OBJECT_ID(N'[rdi].[stamping_trials]'))
ALTER TABLE [rdi].[stamping_trials] CHECK CONSTRAINT [FK_rdi_stamping_trials_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_stamping_trials_die_id_to_dies]') AND parent_object_id = OBJECT_ID(N'[rdi].[stamping_trials]'))
ALTER TABLE [rdi].[stamping_trials]  WITH CHECK ADD  CONSTRAINT [FK_stamping_trials_die_id_to_dies] FOREIGN KEY([die_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_stamping_trials_die_id_to_dies]') AND parent_object_id = OBJECT_ID(N'[rdi].[stamping_trials]'))
ALTER TABLE [rdi].[stamping_trials] CHECK CONSTRAINT [FK_stamping_trials_die_id_to_dies]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_stamping_trials_executed_by]') AND parent_object_id = OBJECT_ID(N'[rdi].[stamping_trials]'))
ALTER TABLE [rdi].[stamping_trials]  WITH CHECK ADD  CONSTRAINT [FK_stamping_trials_executed_by] FOREIGN KEY([executed_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_stamping_trials_executed_by]') AND parent_object_id = OBJECT_ID(N'[rdi].[stamping_trials]'))
ALTER TABLE [rdi].[stamping_trials] CHECK CONSTRAINT [FK_stamping_trials_executed_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_stamping_trials_press_id]') AND parent_object_id = OBJECT_ID(N'[rdi].[stamping_trials]'))
ALTER TABLE [rdi].[stamping_trials]  WITH CHECK ADD  CONSTRAINT [FK_stamping_trials_press_id] FOREIGN KEY([press_id])
REFERENCES [engineering].[press_lines] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_stamping_trials_press_id]') AND parent_object_id = OBJECT_ID(N'[rdi].[stamping_trials]'))
ALTER TABLE [rdi].[stamping_trials] CHECK CONSTRAINT [FK_stamping_trials_press_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CHK_rdi_stamping_trials_lubricant_quantity_g_m2_nn]') AND parent_object_id = OBJECT_ID(N'[rdi].[stamping_trials]'))
ALTER TABLE [rdi].[stamping_trials]  WITH CHECK ADD  CONSTRAINT [CHK_rdi_stamping_trials_lubricant_quantity_g_m2_nn] CHECK  (([lubricant_quantity_g_m2]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CHK_rdi_stamping_trials_lubricant_quantity_g_m2_nn]') AND parent_object_id = OBJECT_ID(N'[rdi].[stamping_trials]'))
ALTER TABLE [rdi].[stamping_trials] CHECK CONSTRAINT [CHK_rdi_stamping_trials_lubricant_quantity_g_m2_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK__stamping___resul__49EFAA97]') AND parent_object_id = OBJECT_ID(N'[rdi].[stamping_trials]'))
ALTER TABLE [rdi].[stamping_trials]  WITH CHECK ADD CHECK  (([result]='partial' OR [result]='nok' OR [result]='ok' OR [result]='pending'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK__stamping___surfa__4CCC1742]') AND parent_object_id = OBJECT_ID(N'[rdi].[stamping_trials]'))
ALTER TABLE [rdi].[stamping_trials]  WITH CHECK ADD CHECK  (([surface_quality] IS NULL OR ([surface_quality]='reject' OR [surface_quality]='D' OR [surface_quality]='C' OR [surface_quality]='B' OR [surface_quality]='A')))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK__stamping___trans__48076225]') AND parent_object_id = OBJECT_ID(N'[rdi].[stamping_trials]'))
ALTER TABLE [rdi].[stamping_trials]  WITH CHECK ADD CHECK  (([transfer_type] IS NULL OR ([transfer_type]='servo' OR [transfer_type]='progressive' OR [transfer_type]='transfer' OR [transfer_type]='manual')))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK_stamping_trials_material_thickness_mm_nonneg]') AND parent_object_id = OBJECT_ID(N'[rdi].[stamping_trials]'))
ALTER TABLE [rdi].[stamping_trials]  WITH CHECK ADD  CONSTRAINT [CK_stamping_trials_material_thickness_mm_nonneg] CHECK  (([material_thickness_mm] IS NULL OR [material_thickness_mm]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK_stamping_trials_material_thickness_mm_nonneg]') AND parent_object_id = OBJECT_ID(N'[rdi].[stamping_trials]'))
ALTER TABLE [rdi].[stamping_trials] CHECK CONSTRAINT [CK_stamping_trials_material_thickness_mm_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK_stamping_trials_material_width_mm_nonneg]') AND parent_object_id = OBJECT_ID(N'[rdi].[stamping_trials]'))
ALTER TABLE [rdi].[stamping_trials]  WITH CHECK ADD  CONSTRAINT [CK_stamping_trials_material_width_mm_nonneg] CHECK  (([material_width_mm] IS NULL OR [material_width_mm]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK_stamping_trials_material_width_mm_nonneg]') AND parent_object_id = OBJECT_ID(N'[rdi].[stamping_trials]'))
ALTER TABLE [rdi].[stamping_trials] CHECK CONSTRAINT [CK_stamping_trials_material_width_mm_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK_stamping_trials_press_stroke_mm_nonneg]') AND parent_object_id = OBJECT_ID(N'[rdi].[stamping_trials]'))
ALTER TABLE [rdi].[stamping_trials]  WITH CHECK ADD  CONSTRAINT [CK_stamping_trials_press_stroke_mm_nonneg] CHECK  (([press_stroke_mm] IS NULL OR [press_stroke_mm]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK_stamping_trials_press_stroke_mm_nonneg]') AND parent_object_id = OBJECT_ID(N'[rdi].[stamping_trials]'))
ALTER TABLE [rdi].[stamping_trials] CHECK CONSTRAINT [CK_stamping_trials_press_stroke_mm_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK_stamping_trials_simulation_correlation_pct_pct]') AND parent_object_id = OBJECT_ID(N'[rdi].[stamping_trials]'))
ALTER TABLE [rdi].[stamping_trials]  WITH CHECK ADD  CONSTRAINT [CK_stamping_trials_simulation_correlation_pct_pct] CHECK  (([simulation_correlation_pct] IS NULL OR [simulation_correlation_pct]>=(0) AND [simulation_correlation_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK_stamping_trials_simulation_correlation_pct_pct]') AND parent_object_id = OBJECT_ID(N'[rdi].[stamping_trials]'))
ALTER TABLE [rdi].[stamping_trials] CHECK CONSTRAINT [CK_stamping_trials_simulation_correlation_pct_pct]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK_stamping_trials_thinning_max_pct_pct]') AND parent_object_id = OBJECT_ID(N'[rdi].[stamping_trials]'))
ALTER TABLE [rdi].[stamping_trials]  WITH CHECK ADD  CONSTRAINT [CK_stamping_trials_thinning_max_pct_pct] CHECK  (([thinning_max_pct] IS NULL OR [thinning_max_pct]>=(0) AND [thinning_max_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK_stamping_trials_thinning_max_pct_pct]') AND parent_object_id = OBJECT_ID(N'[rdi].[stamping_trials]'))
ALTER TABLE [rdi].[stamping_trials] CHECK CONSTRAINT [CK_stamping_trials_thinning_max_pct_pct]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rdi].[tr_stamping_trials_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_stamping_trials_audit] ON [rdi].[stamping_trials]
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
        VALUES (''stamping_trials'', ''rdi'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [rdi].[stamping_trials] ENABLE TRIGGER [tr_stamping_trials_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rdi].[TR_stamping_trials_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rdi].[TR_stamping_trials_modified_at] ON [rdi].[stamping_trials] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [rdi].[stamping_trials] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [rdi].[stamping_trials] ENABLE TRIGGER [TR_stamping_trials_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rdi].[trg_audit_rdi_stamping_trials]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_rdi_stamping_trials] ON [rdi].[stamping_trials]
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
                    ''rdi.stamping_trials'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [rdi].[stamping_trials] ENABLE TRIGGER [trg_audit_rdi_stamping_trials]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[technology_watch]') AND type in (N'U'))
BEGIN
CREATE TABLE [rdi].[technology_watch](
	[id] [uniqueidentifier] NOT NULL,
	[watch_code] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[title] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[summary] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[domain] [varchar](25) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[source_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[relevance] [varchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[maturity] [varchar](15) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[action_required] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[assigned_to] [uniqueidentifier] NULL,
	[source_reference] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[source_date] [date] NULL,
	[research_project_id] [uniqueidentifier] NULL,
	[created_by] [uniqueidentifier] NULL,
	[created_at] [datetime2](3) NOT NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [PK_rdi_technology_watch] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_rdi_watch_code] UNIQUE NONCLUSTERED 
(
	[watch_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[technology_watch]') AND name = N'idx_FK_rdi_technology_watch_company')
CREATE NONCLUSTERED INDEX [idx_FK_rdi_technology_watch_company] ON [rdi].[technology_watch]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[technology_watch]') AND name = N'idx_FK_technology_watch_assigned_to')
CREATE NONCLUSTERED INDEX [idx_FK_technology_watch_assigned_to] ON [rdi].[technology_watch]
(
	[assigned_to] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[technology_watch]') AND name = N'idx_FK_technology_watch_created_by')
CREATE NONCLUSTERED INDEX [idx_FK_technology_watch_created_by] ON [rdi].[technology_watch]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[technology_watch]') AND name = N'IX_rdi_tw_action')
CREATE NONCLUSTERED INDEX [IX_rdi_tw_action] ON [rdi].[technology_watch]
(
	[action_required] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[technology_watch]') AND name = N'IX_rdi_tw_domain')
CREATE NONCLUSTERED INDEX [IX_rdi_tw_domain] ON [rdi].[technology_watch]
(
	[domain] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[technology_watch]') AND name = N'IX_rdi_tw_relevance')
CREATE NONCLUSTERED INDEX [IX_rdi_tw_relevance] ON [rdi].[technology_watch]
(
	[relevance] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rdi].[technology_watch]') AND name = N'IX_technology_watch_research_project_id_fk')
CREATE NONCLUSTERED INDEX [IX_technology_watch_research_project_id_fk] ON [rdi].[technology_watch]
(
	[research_project_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__technology_w__id__288EB6CC]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[technology_watch] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__technolog__domai__2A76FF3E]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[technology_watch] ADD  DEFAULT ('process') FOR [domain]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__technolog__sourc__2C5F47B0]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[technology_watch] ADD  DEFAULT ('publication') FOR [source_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__technolog__relev__2E479022]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[technology_watch] ADD  DEFAULT ('medium') FOR [relevance]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__technolog__matur__302FD894]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[technology_watch] ADD  DEFAULT ('emerging') FOR [maturity]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__technolog__actio__32182106]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[technology_watch] ADD  DEFAULT ('monitor') FOR [action_required]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__technolog__creat__34006978]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[technology_watch] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__technolog__modif__34F48DB1]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[technology_watch] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__technolog__is_ac__35E8B1EA]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[technology_watch] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rdi].[DF__technolog__is_de__15FEFDF8]') AND type = 'D')
BEGIN
ALTER TABLE [rdi].[technology_watch] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_rdi_technology_watch_company]') AND parent_object_id = OBJECT_ID(N'[rdi].[technology_watch]'))
ALTER TABLE [rdi].[technology_watch]  WITH CHECK ADD  CONSTRAINT [FK_rdi_technology_watch_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_rdi_technology_watch_company]') AND parent_object_id = OBJECT_ID(N'[rdi].[technology_watch]'))
ALTER TABLE [rdi].[technology_watch] CHECK CONSTRAINT [FK_rdi_technology_watch_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_technology_watch_assigned_to]') AND parent_object_id = OBJECT_ID(N'[rdi].[technology_watch]'))
ALTER TABLE [rdi].[technology_watch]  WITH CHECK ADD  CONSTRAINT [FK_technology_watch_assigned_to] FOREIGN KEY([assigned_to])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_technology_watch_assigned_to]') AND parent_object_id = OBJECT_ID(N'[rdi].[technology_watch]'))
ALTER TABLE [rdi].[technology_watch] CHECK CONSTRAINT [FK_technology_watch_assigned_to]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_technology_watch_created_by]') AND parent_object_id = OBJECT_ID(N'[rdi].[technology_watch]'))
ALTER TABLE [rdi].[technology_watch]  WITH CHECK ADD  CONSTRAINT [FK_technology_watch_created_by] FOREIGN KEY([created_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_technology_watch_created_by]') AND parent_object_id = OBJECT_ID(N'[rdi].[technology_watch]'))
ALTER TABLE [rdi].[technology_watch] CHECK CONSTRAINT [FK_technology_watch_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_technology_watch_research_project_id]') AND parent_object_id = OBJECT_ID(N'[rdi].[technology_watch]'))
ALTER TABLE [rdi].[technology_watch]  WITH CHECK ADD  CONSTRAINT [FK_technology_watch_research_project_id] FOREIGN KEY([research_project_id])
REFERENCES [rdi].[research_projects] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rdi].[FK_technology_watch_research_project_id]') AND parent_object_id = OBJECT_ID(N'[rdi].[technology_watch]'))
ALTER TABLE [rdi].[technology_watch] CHECK CONSTRAINT [FK_technology_watch_research_project_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK__technolog__actio__330C453F]') AND parent_object_id = OBJECT_ID(N'[rdi].[technology_watch]'))
ALTER TABLE [rdi].[technology_watch]  WITH CHECK ADD CHECK  (([action_required]='discard' OR [action_required]='adopt' OR [action_required]='pilot' OR [action_required]='evaluate' OR [action_required]='monitor'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK__technolog__domai__2B6B2377]') AND parent_object_id = OBJECT_ID(N'[rdi].[technology_watch]'))
ALTER TABLE [rdi].[technology_watch]  WITH CHECK ADD CHECK  (([domain]='other' OR [domain]='automation' OR [domain]='sustainability' OR [domain]='tooling' OR [domain]='digital' OR [domain]='product' OR [domain]='process' OR [domain]='materials'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK__technolog__matur__3123FCCD]') AND parent_object_id = OBJECT_ID(N'[rdi].[technology_watch]'))
ALTER TABLE [rdi].[technology_watch]  WITH CHECK ADD CHECK  (([maturity]='declining' OR [maturity]='mature' OR [maturity]='growing' OR [maturity]='emerging'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK__technolog__relev__2F3BB45B]') AND parent_object_id = OBJECT_ID(N'[rdi].[technology_watch]'))
ALTER TABLE [rdi].[technology_watch]  WITH CHECK ADD CHECK  (([relevance]='critical' OR [relevance]='high' OR [relevance]='medium' OR [relevance]='low'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rdi].[CK__technolog__sourc__2D536BE9]') AND parent_object_id = OBJECT_ID(N'[rdi].[technology_watch]'))
ALTER TABLE [rdi].[technology_watch]  WITH CHECK ADD CHECK  (([source_type]='internal' OR [source_type]='trade_fair' OR [source_type]='academia' OR [source_type]='supplier' OR [source_type]='competitor' OR [source_type]='patent_scan' OR [source_type]='conference' OR [source_type]='publication'))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rdi].[tr_technology_watch_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_technology_watch_audit] ON [rdi].[technology_watch]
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
        VALUES (''technology_watch'', ''rdi'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [rdi].[technology_watch] ENABLE TRIGGER [tr_technology_watch_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rdi].[TR_technology_watch_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rdi].[TR_technology_watch_modified_at] ON [rdi].[technology_watch] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [rdi].[technology_watch] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [rdi].[technology_watch] ENABLE TRIGGER [TR_technology_watch_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rdi].[trg_audit_rdi_technology_watch]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_rdi_technology_watch] ON [rdi].[technology_watch]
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
                    ''rdi.technology_watch'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [rdi].[technology_watch] ENABLE TRIGGER [trg_audit_rdi_technology_watch]
GO

-- ##### VISTAS (4) — IF NOT EXISTS #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[rdi].[v_fiscal_justification]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW rdi.v_fiscal_justification AS
SELECT
    pb.company_id,
    pb.fiscal_year,
    pb.rdi_type,
    CASE pb.rdi_type
        WHEN ''research'' THEN ''Investigacion (25%)''
        WHEN ''development'' THEN ''Desarrollo (12%)''
        WHEN ''innovation'' THEN ''Innovacion Tecnologica (12%)''
    END AS fiscal_label,
    CASE pb.rdi_type
        WHEN ''research'' THEN 25.0
        WHEN ''development'' THEN 12.0
        WHEN ''innovation'' THEN 12.0
    END AS deduction_pct,
    pb.budget_category,
    COUNT(DISTINCT pb.research_project_id) AS projects_count,
    SUM(pb.budget_eur) AS total_budget_eur,
    SUM(pb.actual_eur) AS total_actual_eur,
    SUM(pb.actual_eur) * CASE pb.rdi_type
        WHEN ''research'' THEN 0.25
        WHEN ''development'' THEN 0.12
        WHEN ''innovation'' THEN 0.12
    END AS estimated_deduction_eur
FROM rdi.project_budget pb
WHERE pb.is_active = 1
GROUP BY pb.company_id, pb.fiscal_year, pb.rdi_type, pb.budget_category;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[rdi].[v_knowledge_map]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW rdi.v_knowledge_map AS
WITH domains AS (
    SELECT v.domain FROM (VALUES
        (''materials''),(''process''),(''product''),(''digital''),(''tooling''),
        (''organizational''),(''sustainability''),(''quality''),(''maintenance'')
    ) v(domain)
),
asset_counts AS (
    SELECT ka.company_id, ka.knowledge_domain,
        COUNT(*) AS assets_count,
        SUM(CASE WHEN ka.maturity_level = ''published'' THEN 1 ELSE 0 END) AS published_count,
        SUM(CASE WHEN ka.maturity_level = ''draft'' THEN 1 ELSE 0 END) AS draft_count,
        MAX(ka.created_at) AS last_asset_date
    FROM rdi.knowledge_assets ka WHERE ka.is_active = 1
    GROUP BY ka.company_id, ka.knowledge_domain
),
experiment_classified AS (
    SELECT e.company_id,
        CASE WHEN st.id IS NOT NULL THEN ''process''
             WHEN mt.id IS NOT NULL THEN ''materials''
             ELSE ''product'' END AS domain
    FROM rdi.experiments e
    LEFT JOIN rdi.stamping_trials st ON st.experiment_id = e.id AND st.is_active = 1
    LEFT JOIN rdi.material_trials mt ON mt.experiment_id = e.id AND mt.is_active = 1
    WHERE e.is_active = 1
),
experiment_counts AS (
    SELECT company_id, domain, COUNT(*) AS experiments_count
    FROM experiment_classified GROUP BY company_id, domain
)
SELECT
    ISNULL(ac.company_id, ec.company_id) AS company_id,
    d.domain AS knowledge_domain,
    ISNULL(ac.assets_count, 0) AS assets_count,
    ISNULL(ac.published_count, 0) AS published_count,
    ISNULL(ac.draft_count, 0) AS draft_count,
    ISNULL(ec.experiments_count, 0) AS experiments_count,
    ac.last_asset_date,
    CASE
        WHEN ISNULL(ac.assets_count, 0) = 0 AND ISNULL(ec.experiments_count, 0) = 0 THEN ''GAP''
        WHEN ISNULL(ac.published_count, 0) = 0 THEN ''DRAFT_ONLY''
        WHEN DATEDIFF(MONTH, ac.last_asset_date, GETDATE()) > 12 THEN ''STALE''
        ELSE ''ACTIVE''
    END AS gap_status
FROM domains d
LEFT JOIN asset_counts ac ON ac.knowledge_domain = d.domain
LEFT JOIN experiment_counts ec ON ec.domain = d.domain AND ec.company_id = ac.company_id;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[rdi].[v_rdi_kpis]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW rdi.v_rdi_kpis AS
SELECT
    rp.company_id,
    -- Total proyectos
    COUNT(*) AS total_projects,
    SUM(CASE WHEN rp.status = ''active'' THEN 1 ELSE 0 END) AS active_projects,
    SUM(CASE WHEN rp.status IN (''completed_success'',''completed_partial'') THEN 1 ELSE 0 END) AS completed_projects,
    SUM(CASE WHEN rp.status = ''cancelled'' THEN 1 ELSE 0 END) AS cancelled_projects,

    -- Tasa de Ã©xito
    CASE WHEN SUM(CASE WHEN rp.status IN (''completed_success'',''completed_partial'',''cancelled'') THEN 1 ELSE 0 END) > 0
         THEN CAST(SUM(CASE WHEN rp.status = ''completed_success'' THEN 1 ELSE 0 END) * 100.0 /
              SUM(CASE WHEN rp.status IN (''completed_success'',''completed_partial'',''cancelled'') THEN 1 ELSE 0 END) AS DECIMAL(5,1))
         ELSE NULL END AS success_rate_pct,

    -- Time-to-market promedio (dÃ­as desde start a TRL9)
    AVG(CASE WHEN rp.trl_current = 9 AND rp.start_date IS NOT NULL AND rp.actual_end_date IS NOT NULL
             THEN DATEDIFF(DAY, rp.start_date, rp.actual_end_date) ELSE NULL END) AS avg_time_to_market_days,

    -- Presupuesto total
    SUM(ISNULL(rp.budget_total_eur, 0)) AS total_budget_eur,
    SUM(rp.actual_cost_eur) AS total_spent_eur,

    -- Por tipo I+D+i
    SUM(CASE WHEN rp.rdi_type = ''research'' THEN rp.actual_cost_eur ELSE 0 END) AS research_spent_eur,
    SUM(CASE WHEN rp.rdi_type = ''development'' THEN rp.actual_cost_eur ELSE 0 END) AS development_spent_eur,
    SUM(CASE WHEN rp.rdi_type = ''innovation'' THEN rp.actual_cost_eur ELSE 0 END) AS innovation_spent_eur,

    -- IP generada
    (SELECT COUNT(*) FROM rdi.intellectual_property ip
     WHERE ip.company_id = rp.company_id AND ip.is_active = 1) AS total_ip_assets,
    (SELECT COUNT(*) FROM rdi.intellectual_property ip
     WHERE ip.company_id = rp.company_id AND ip.status = ''granted'' AND ip.is_active = 1) AS granted_patents,

    -- Colaboraciones activas
    (SELECT COUNT(*) FROM rdi.collaborations c
     WHERE c.company_id = rp.company_id AND c.status = ''active'' AND c.is_active = 1) AS active_collaborations

FROM rdi.research_projects rp
WHERE rp.is_active = 1
GROUP BY rp.company_id;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[rdi].[v_rdi_pipeline]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW rdi.v_rdi_pipeline AS
SELECT
    rp.company_id,
    rp.trl_current,
    CASE rp.trl_current
        WHEN 1 THEN ''TRL1: Principios basicos''
        WHEN 2 THEN ''TRL2: Concepto formulado''
        WHEN 3 THEN ''TRL3: Prueba concepto''
        WHEN 4 THEN ''TRL4: Validacion laboratorio''
        WHEN 5 THEN ''TRL5: Validacion entorno''
        WHEN 6 THEN ''TRL6: Demostracion entorno''
        WHEN 7 THEN ''TRL7: Demo operativo''
        WHEN 8 THEN ''TRL8: Sistema cualificado''
        WHEN 9 THEN ''TRL9: Produccion''
    END AS trl_label,
    COUNT(*) AS projects_count,
    SUM(CASE WHEN rp.status = ''active'' THEN 1 ELSE 0 END) AS active_count,
    SUM(ISNULL(rp.budget_total_eur, 0)) AS total_budget_eur,
    SUM(rp.actual_cost_eur) AS total_actual_eur,
    AVG(rp.budget_consumed_pct) AS avg_budget_consumed_pct
FROM rdi.research_projects rp
WHERE rp.is_active = 1
GROUP BY rp.company_id, rp.trl_current;
' 
GO

-- ##### FUNCIONES (0) — IF NOT EXISTS #####
GO

-- ##### PROCEDIMIENTOS (0) — CREATE OR ALTER #####
GO

-- ##### POLITICAS RLS (IF NOT EXISTS + EXEC) #####
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rdi_collaborations')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rdi_collaborations] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rdi].[collaborations]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rdi_experiments')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rdi_experiments] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rdi].[experiments]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rdi_innovation_initiatives')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rdi_innovation_initiatives] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rdi].[innovation_initiatives]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rdi_intellectual_property')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rdi_intellectual_property] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rdi].[intellectual_property]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rdi_knowledge_assets')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rdi_knowledge_assets] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rdi].[knowledge_assets]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rdi_lessons_learned')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rdi_lessons_learned] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rdi].[lessons_learned]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rdi_material_trials')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rdi_material_trials] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rdi].[material_trials]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rdi_project_budget')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rdi_project_budget] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rdi].[project_budget]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rdi_project_team')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rdi_project_team] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rdi].[project_team]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rdi_research_projects')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rdi_research_projects] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rdi].[research_projects]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rdi_stamping_trials')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rdi_stamping_trials] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rdi].[stamping_trials]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rdi_technology_watch')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rdi_technology_watch] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rdi].[technology_watch]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
