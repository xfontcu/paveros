/* ============================================================================
   MODULO: compliance  —  archivo canonico (enjambre mitocondrial: 1 .sql por modulo)
   Generado FIELMENTE desde [PaverBD_STAGING] (la BD es la fuente de verdad) via SMO + RLS.
   Idempotente: tablas/vistas/funcs/triggers IF NOT EXISTS; procs CREATE OR ALTER;
   RLS IF NOT EXISTS + EXEC. APLICAR: sqlcmd -S localhost -E -d [PaverBD_STAGING] -I -f 65001 -b -i <archivo>
   Tras re-aplicar: re-baselinear dome_sentry de los procs cambiados.
   Inventario: 42 tablas, 12 vistas, 6 funcs, 5 procs, 14 RLS.
   Dependencias cruzadas (otros modulos) NO se crean aqui. Histórico = migration_history.
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO
-- ##### TABLAS (42) — IF NOT EXISTS + DRI/indices/triggers #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[audit_findings]') AND type in (N'U'))
BEGIN
CREATE TABLE [compliance].[audit_findings](
	[id] [uniqueidentifier] NOT NULL,
	[audit_id] [uniqueidentifier] NOT NULL,
	[finding_number] [int] NOT NULL,
	[finding_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[clause_reference] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[process_area] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[description] [nvarchar](2000) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[evidence] [nvarchar](2000) COLLATE Modern_Spanish_CI_AS NULL,
	[root_cause] [nvarchar](2000) COLLATE Modern_Spanish_CI_AS NULL,
	[corrective_action] [nvarchar](2000) COLLATE Modern_Spanish_CI_AS NULL,
	[preventive_action] [nvarchar](2000) COLLATE Modern_Spanish_CI_AS NULL,
	[responsible_id] [uniqueidentifier] NULL,
	[deadline] [date] NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[closed_at] [datetime2](3) NULL,
	[closed_by] [uniqueidentifier] NULL,
	[ncr_id] [uniqueidentifier] NULL,
	[knowhow_id] [uniqueidentifier] NULL,
	[created_at] [datetime2](3) NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [pk_findings] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[audit_findings]') AND name = N'IX_audit_findings_audit_id')
CREATE NONCLUSTERED INDEX [IX_audit_findings_audit_id] ON [compliance].[audit_findings]
(
	[audit_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[audit_findings]') AND name = N'IX_audit_findings_closed_by_fk')
CREATE NONCLUSTERED INDEX [IX_audit_findings_closed_by_fk] ON [compliance].[audit_findings]
(
	[closed_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[audit_findings]') AND name = N'IX_audit_findings_ncr_id_fk')
CREATE NONCLUSTERED INDEX [IX_audit_findings_ncr_id_fk] ON [compliance].[audit_findings]
(
	[ncr_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[audit_findings]') AND name = N'IX_audit_findings_responsible_id_fk')
CREATE NONCLUSTERED INDEX [IX_audit_findings_responsible_id_fk] ON [compliance].[audit_findings]
(
	[responsible_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__audit_findin__id__036753BE]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[audit_findings] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__audit_fin__statu__045B77F7]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[audit_findings] ADD  DEFAULT ('abierto') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__audit_fin__creat__054F9C30]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[audit_findings] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__audit_fin__is_ac__0643C069]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[audit_findings] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__audit_fin__modif__33E2CFEC]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[audit_findings] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_audit_findings_closed_by]') AND parent_object_id = OBJECT_ID(N'[compliance].[audit_findings]'))
ALTER TABLE [compliance].[audit_findings]  WITH CHECK ADD  CONSTRAINT [FK_audit_findings_closed_by] FOREIGN KEY([closed_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_audit_findings_closed_by]') AND parent_object_id = OBJECT_ID(N'[compliance].[audit_findings]'))
ALTER TABLE [compliance].[audit_findings] CHECK CONSTRAINT [FK_audit_findings_closed_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_audit_findings_ncr_id]') AND parent_object_id = OBJECT_ID(N'[compliance].[audit_findings]'))
ALTER TABLE [compliance].[audit_findings]  WITH CHECK ADD  CONSTRAINT [FK_audit_findings_ncr_id] FOREIGN KEY([ncr_id])
REFERENCES [quality].[non_conformances] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_audit_findings_ncr_id]') AND parent_object_id = OBJECT_ID(N'[compliance].[audit_findings]'))
ALTER TABLE [compliance].[audit_findings] CHECK CONSTRAINT [FK_audit_findings_ncr_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_audit_findings_responsible_id]') AND parent_object_id = OBJECT_ID(N'[compliance].[audit_findings]'))
ALTER TABLE [compliance].[audit_findings]  WITH CHECK ADD  CONSTRAINT [FK_audit_findings_responsible_id] FOREIGN KEY([responsible_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_audit_findings_responsible_id]') AND parent_object_id = OBJECT_ID(N'[compliance].[audit_findings]'))
ALTER TABLE [compliance].[audit_findings] CHECK CONSTRAINT [FK_audit_findings_responsible_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[fk_find_audit]') AND parent_object_id = OBJECT_ID(N'[compliance].[audit_findings]'))
ALTER TABLE [compliance].[audit_findings]  WITH CHECK ADD  CONSTRAINT [fk_find_audit] FOREIGN KEY([audit_id])
REFERENCES [compliance].[audits] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[fk_find_audit]') AND parent_object_id = OBJECT_ID(N'[compliance].[audit_findings]'))
ALTER TABLE [compliance].[audit_findings] CHECK CONSTRAINT [fk_find_audit]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK_audit_findings_finding_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[compliance].[audit_findings]'))
ALTER TABLE [compliance].[audit_findings]  WITH CHECK ADD  CONSTRAINT [CK_audit_findings_finding_number_nonneg] CHECK  (([finding_number] IS NULL OR [finding_number]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK_audit_findings_finding_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[compliance].[audit_findings]'))
ALTER TABLE [compliance].[audit_findings] CHECK CONSTRAINT [CK_audit_findings_finding_number_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[ck_find_status2]') AND parent_object_id = OBJECT_ID(N'[compliance].[audit_findings]'))
ALTER TABLE [compliance].[audit_findings]  WITH CHECK ADD  CONSTRAINT [ck_find_status2] CHECK  (([status]='vencido' OR [status]='cerrado' OR [status]='pendiente_verificacion' OR [status]='en_correccion' OR [status]='abierto'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[ck_find_status2]') AND parent_object_id = OBJECT_ID(N'[compliance].[audit_findings]'))
ALTER TABLE [compliance].[audit_findings] CHECK CONSTRAINT [ck_find_status2]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[ck_find_type2]') AND parent_object_id = OBJECT_ID(N'[compliance].[audit_findings]'))
ALTER TABLE [compliance].[audit_findings]  WITH CHECK ADD  CONSTRAINT [ck_find_type2] CHECK  (([finding_type]='buena_practica' OR [finding_type]='oportunidad_mejora' OR [finding_type]='observacion' OR [finding_type]='menor' OR [finding_type]='mayor'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[ck_find_type2]') AND parent_object_id = OBJECT_ID(N'[compliance].[audit_findings]'))
ALTER TABLE [compliance].[audit_findings] CHECK CONSTRAINT [ck_find_type2]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[tr_audit_findings_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_audit_findings_audit] ON [compliance].[audit_findings]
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
        VALUES (''audit_findings'', ''compliance'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [compliance].[audit_findings] ENABLE TRIGGER [tr_audit_findings_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[TR_audit_findings_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [compliance].[TR_audit_findings_modified_at] ON [compliance].[audit_findings] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [compliance].[audit_findings] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [compliance].[audit_findings] ENABLE TRIGGER [TR_audit_findings_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[trg_audit_compliance_audit_findings]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_compliance_audit_findings] ON [compliance].[audit_findings]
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
                ''compliance.audit_findings'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [compliance].[audit_findings] ENABLE TRIGGER [trg_audit_compliance_audit_findings]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[audit_ledger]') AND type in (N'U'))
BEGIN
CREATE TABLE [compliance].[audit_ledger](
	[audit_id] [bigint] IDENTITY(1,1) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[table_name] [nvarchar](128) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[record_id] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[operation_type] [nvarchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[changed_columns] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[new_values] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[old_values] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[user_id] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NULL,
	[created_date] [datetime2](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[audit_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[audit_ledger]') AND name = N'IX_audit_ledger_company_date')
CREATE NONCLUSTERED INDEX [IX_audit_ledger_company_date] ON [compliance].[audit_ledger]
(
	[company_id] ASC,
	[created_date] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, FILLFACTOR = 90, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[audit_ledger]') AND name = N'IX_audit_ledger_table_operation')
CREATE NONCLUSTERED INDEX [IX_audit_ledger_table_operation] ON [compliance].[audit_ledger]
(
	[table_name] ASC,
	[operation_type] ASC,
	[created_date] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, FILLFACTOR = 90, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__audit_led__creat__173182A5]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[audit_ledger] ADD  DEFAULT (getutcdate()) FOR [created_date]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_audit_ledger_company]') AND parent_object_id = OBJECT_ID(N'[compliance].[audit_ledger]'))
ALTER TABLE [compliance].[audit_ledger]  WITH CHECK ADD  CONSTRAINT [FK_audit_ledger_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_audit_ledger_company]') AND parent_object_id = OBJECT_ID(N'[compliance].[audit_ledger]'))
ALTER TABLE [compliance].[audit_ledger] CHECK CONSTRAINT [FK_audit_ledger_company]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[trg_audit_compliance_audit_ledger]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [compliance].[trg_audit_compliance_audit_ledger] ON [compliance].[audit_ledger]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''compliance.audit_ledger'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [compliance].[audit_ledger] ENABLE TRIGGER [trg_audit_compliance_audit_ledger]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[audit_reports]') AND type in (N'U'))
BEGIN
CREATE TABLE [compliance].[audit_reports](
	[id] [int] IDENTITY(1,1) NOT NULL,
	[report_date] [date] NOT NULL,
	[report_type] [varchar](40) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[standard_id] [uniqueidentifier] NULL,
	[standard_code] [varchar](40) COLLATE Modern_Spanish_CI_AS NULL,
	[total_checks] [int] NULL,
	[passed] [int] NULL,
	[gaps] [int] NULL,
	[errors] [int] NULL,
	[real_pct] [decimal](5, 2) NULL,
	[declared_pct] [decimal](5, 2) NULL,
	[total_inv_checked] [int] NULL,
	[violations_count] [int] NULL,
	[coverage_pct] [decimal](5, 2) NULL,
	[risk_score] [decimal](5, 2) NULL,
	[inv_codes_failed] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[director_notified] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NULL,
	[details_json] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](128) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [PK_audit_reports] PRIMARY KEY CLUSTERED 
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
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[audit_reports]') AND name = N'IX_audit_reports_date')
CREATE NONCLUSTERED INDEX [IX_audit_reports_date] ON [compliance].[audit_reports]
(
	[report_date] DESC,
	[report_type] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF_audit_reports_date]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[audit_reports] ADD  CONSTRAINT [DF_audit_reports_date]  DEFAULT (CONVERT([date],sysutcdatetime())) FOR [report_date]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF_audit_reports_notified]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[audit_reports] ADD  CONSTRAINT [DF_audit_reports_notified]  DEFAULT ((0)) FOR [director_notified]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF_audit_reports_created]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[audit_reports] ADD  CONSTRAINT [DF_audit_reports_created]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[trg_audit_compliance_audit_reports]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [compliance].[trg_audit_compliance_audit_reports] ON [compliance].[audit_reports]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''compliance.audit_reports'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [compliance].[audit_reports] ENABLE TRIGGER [trg_audit_compliance_audit_reports]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[audit_results_2026_03_24]') AND type in (N'U'))
BEGIN
CREATE TABLE [compliance].[audit_results_2026_03_24](
	[finding_id] [int] IDENTITY(1,1) NOT NULL,
	[expert_role] [varchar](60) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[expert_name] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[domain] [varchar](60) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[finding_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[finding] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[recommendation] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[audited_at] [datetime2](7) NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
PRIMARY KEY CLUSTERED 
(
	[finding_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[audit_results_2026_03_24]') AND name = N'IX_audit_results_created')
CREATE NONCLUSTERED INDEX [IX_audit_results_created] ON [compliance].[audit_results_2026_03_24]
(
	[created_at] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__audit_res__audit__554C4EAA]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[audit_results_2026_03_24] ADD  DEFAULT (getdate()) FOR [audited_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__audit_res__creat__29ADC38E]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[audit_results_2026_03_24] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__audit_res__modif__69D4CC49]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[audit_results_2026_03_24] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK__audit_res__findi__54582A71]') AND parent_object_id = OBJECT_ID(N'[compliance].[audit_results_2026_03_24]'))
ALTER TABLE [compliance].[audit_results_2026_03_24]  WITH CHECK ADD CHECK  (([finding_type]='ok' OR [finding_type]='observation' OR [finding_type]='minor' OR [finding_type]='major' OR [finding_type]='critical'))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[tr_audit_results_2026_03_24_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_audit_results_2026_03_24_audit] ON [compliance].[audit_results_2026_03_24]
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
        VALUES (''audit_results_2026_03_24'', ''compliance'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [compliance].[audit_results_2026_03_24] ENABLE TRIGGER [tr_audit_results_2026_03_24_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[TR_audit_results_2026_03_24_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [compliance].[TR_audit_results_2026_03_24_modified_at] ON [compliance].[audit_results_2026_03_24] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [compliance].[audit_results_2026_03_24] t
        INNER JOIN inserted i ON i.[finding_id] = t.[finding_id];
    END
END' 
GO
ALTER TABLE [compliance].[audit_results_2026_03_24] ENABLE TRIGGER [TR_audit_results_2026_03_24_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[trg_audit_compliance_audit_results_2026_03_24]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_compliance_audit_results_2026_03_24] ON [compliance].[audit_results_2026_03_24]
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
                ''compliance.audit_results_2026_03_24'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [compliance].[audit_results_2026_03_24] ENABLE TRIGGER [trg_audit_compliance_audit_results_2026_03_24]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[audit_team]') AND type in (N'U'))
BEGIN
CREATE TABLE [compliance].[audit_team](
	[id] [uniqueidentifier] NOT NULL,
	[audit_id] [uniqueidentifier] NOT NULL,
	[auditor_id] [uniqueidentifier] NOT NULL,
	[role] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [pk_audit_team] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[audit_team]') AND name = N'IX_audit_team_audit_id')
CREATE NONCLUSTERED INDEX [IX_audit_team_audit_id] ON [compliance].[audit_team]
(
	[audit_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[audit_team]') AND name = N'IX_audit_team_auditor_id')
CREATE NONCLUSTERED INDEX [IX_audit_team_auditor_id] ON [compliance].[audit_team]
(
	[auditor_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__audit_team__id__0BFC99BF]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[audit_team] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__audit_team__role__0CF0BDF8]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[audit_team] ADD  DEFAULT ('auditor') FOR [role]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__audit_tea__creat__2AA1E7C7]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[audit_team] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__audit_tea__modif__5637E7F0]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[audit_team] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[fk_at_audit2]') AND parent_object_id = OBJECT_ID(N'[compliance].[audit_team]'))
ALTER TABLE [compliance].[audit_team]  WITH CHECK ADD  CONSTRAINT [fk_at_audit2] FOREIGN KEY([audit_id])
REFERENCES [compliance].[audits] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[fk_at_audit2]') AND parent_object_id = OBJECT_ID(N'[compliance].[audit_team]'))
ALTER TABLE [compliance].[audit_team] CHECK CONSTRAINT [fk_at_audit2]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[fk_at_auditor2]') AND parent_object_id = OBJECT_ID(N'[compliance].[audit_team]'))
ALTER TABLE [compliance].[audit_team]  WITH CHECK ADD  CONSTRAINT [fk_at_auditor2] FOREIGN KEY([auditor_id])
REFERENCES [compliance].[auditors] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[fk_at_auditor2]') AND parent_object_id = OBJECT_ID(N'[compliance].[audit_team]'))
ALTER TABLE [compliance].[audit_team] CHECK CONSTRAINT [fk_at_auditor2]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[ck_at_role2]') AND parent_object_id = OBJECT_ID(N'[compliance].[audit_team]'))
ALTER TABLE [compliance].[audit_team]  WITH CHECK ADD  CONSTRAINT [ck_at_role2] CHECK  (([role]='acompanante' OR [role]='observador' OR [role]='auditor' OR [role]='lead'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[ck_at_role2]') AND parent_object_id = OBJECT_ID(N'[compliance].[audit_team]'))
ALTER TABLE [compliance].[audit_team] CHECK CONSTRAINT [ck_at_role2]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[tr_audit_team_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_audit_team_audit] ON [compliance].[audit_team]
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
        VALUES (''audit_team'', ''compliance'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [compliance].[audit_team] ENABLE TRIGGER [tr_audit_team_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[TR_audit_team_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [compliance].[TR_audit_team_modified_at] ON [compliance].[audit_team] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [compliance].[audit_team] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [compliance].[audit_team] ENABLE TRIGGER [TR_audit_team_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[trg_audit_compliance_audit_team]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_compliance_audit_team] ON [compliance].[audit_team]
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
                ''compliance.audit_team'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [compliance].[audit_team] ENABLE TRIGGER [trg_audit_compliance_audit_team]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[auditors]') AND type in (N'U'))
BEGIN
CREATE TABLE [compliance].[auditors](
	[id] [uniqueidentifier] NOT NULL,
	[auditor_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[staff_id] [uniqueidentifier] NULL,
	[external_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[external_company] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[external_email] [nvarchar](200) COLLATE Modern_Spanish_CI_AS MASKED WITH (FUNCTION = 'email()') NULL,
	[certification_number] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[certified_standards] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[certification_expiry] [date] NULL,
	[is_lead_auditor] [bit] NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [pk_auditors] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[auditors]') AND name = N'ix_aud_staff')
CREATE NONCLUSTERED INDEX [ix_aud_staff] ON [compliance].[auditors]
(
	[staff_id] ASC
)
WHERE ([staff_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__auditors__id__0E19EC5B]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[auditors] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__auditors__is_lea__0F0E1094]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[auditors] ADD  DEFAULT ((0)) FOR [is_lead_auditor]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__auditors__is_act__100234CD]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[auditors] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__auditors__create__10F65906]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[auditors] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__auditors__modifi__60B57663]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[auditors] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[fk_aud_staff]') AND parent_object_id = OBJECT_ID(N'[compliance].[auditors]'))
ALTER TABLE [compliance].[auditors]  WITH CHECK ADD  CONSTRAINT [fk_aud_staff] FOREIGN KEY([staff_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[fk_aud_staff]') AND parent_object_id = OBJECT_ID(N'[compliance].[auditors]'))
ALTER TABLE [compliance].[auditors] CHECK CONSTRAINT [fk_aud_staff]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[ck_aud_identity]') AND parent_object_id = OBJECT_ID(N'[compliance].[auditors]'))
ALTER TABLE [compliance].[auditors]  WITH CHECK ADD  CONSTRAINT [ck_aud_identity] CHECK  (([staff_id] IS NOT NULL OR [external_name] IS NOT NULL))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[ck_aud_identity]') AND parent_object_id = OBJECT_ID(N'[compliance].[auditors]'))
ALTER TABLE [compliance].[auditors] CHECK CONSTRAINT [ck_aud_identity]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[ck_aud_type]') AND parent_object_id = OBJECT_ID(N'[compliance].[auditors]'))
ALTER TABLE [compliance].[auditors]  WITH CHECK ADD  CONSTRAINT [ck_aud_type] CHECK  (([auditor_type]='organismo' OR [auditor_type]='cliente' OR [auditor_type]='externo' OR [auditor_type]='interno'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[ck_aud_type]') AND parent_object_id = OBJECT_ID(N'[compliance].[auditors]'))
ALTER TABLE [compliance].[auditors] CHECK CONSTRAINT [ck_aud_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[tr_auditors_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_auditors_audit] ON [compliance].[auditors]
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
        VALUES (''auditors'', ''compliance'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [compliance].[auditors] ENABLE TRIGGER [tr_auditors_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[TR_auditors_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [compliance].[TR_auditors_modified_at] ON [compliance].[auditors] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [compliance].[auditors] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [compliance].[auditors] ENABLE TRIGGER [TR_auditors_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[trg_audit_compliance_auditors]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_compliance_auditors] ON [compliance].[auditors]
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
                ''compliance.auditors'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [compliance].[auditors] ENABLE TRIGGER [trg_audit_compliance_auditors]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[audits]') AND type in (N'U'))
BEGIN
CREATE TABLE [compliance].[audits](
	[id] [uniqueidentifier] NOT NULL,
	[audit_number] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[standard_id] [uniqueidentifier] NOT NULL,
	[audit_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[audit_scope] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[lead_auditor_id] [uniqueidentifier] NOT NULL,
	[planned_date] [date] NOT NULL,
	[actual_date] [date] NULL,
	[duration_days] [int] NULL,
	[departments_audited] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[overall_result] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[overall_score] [decimal](5, 2) NULL,
	[total_findings] [int] NOT NULL,
	[major_findings] [int] NOT NULL,
	[minor_findings] [int] NOT NULL,
	[observations] [int] NOT NULL,
	[report_file_path] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[next_audit_date] [date] NULL,
	[notes] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [uniqueidentifier] NOT NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [pk_audits] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_audit_number] UNIQUE NONCLUSTERED 
(
	[audit_number] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[audits]') AND name = N'IX_audits_company_id')
CREATE NONCLUSTERED INDEX [IX_audits_company_id] ON [compliance].[audits]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[audits]') AND name = N'IX_audits_created_by')
CREATE NONCLUSTERED INDEX [IX_audits_created_by] ON [compliance].[audits]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[audits]') AND name = N'IX_audits_lead_auditor_id')
CREATE NONCLUSTERED INDEX [IX_audits_lead_auditor_id] ON [compliance].[audits]
(
	[lead_auditor_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[audits]') AND name = N'IX_audits_standard_id')
CREATE NONCLUSTERED INDEX [IX_audits_standard_id] ON [compliance].[audits]
(
	[standard_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__audits__id__723CC7BC]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[audits] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__audits__status__7330EBF5]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[audits] ADD  DEFAULT ('planificada') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__audits__duration__7425102E]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[audits] ADD  DEFAULT ((1)) FOR [duration_days]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__audits__total_fi__75193467]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[audits] ADD  DEFAULT ((0)) FOR [total_findings]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__audits__major_fi__760D58A0]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[audits] ADD  DEFAULT ((0)) FOR [major_findings]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__audits__minor_fi__77017CD9]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[audits] ADD  DEFAULT ((0)) FOR [minor_findings]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__audits__observat__77F5A112]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[audits] ADD  DEFAULT ((0)) FOR [observations]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__audits__created___78E9C54B]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[audits] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__audits__is_activ__79DDE984]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[audits] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__audits__modified__4EEBCBE3]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[audits] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[fk_audit_created]') AND parent_object_id = OBJECT_ID(N'[compliance].[audits]'))
ALTER TABLE [compliance].[audits]  WITH CHECK ADD  CONSTRAINT [fk_audit_created] FOREIGN KEY([created_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[fk_audit_created]') AND parent_object_id = OBJECT_ID(N'[compliance].[audits]'))
ALTER TABLE [compliance].[audits] CHECK CONSTRAINT [fk_audit_created]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[fk_audit_lead]') AND parent_object_id = OBJECT_ID(N'[compliance].[audits]'))
ALTER TABLE [compliance].[audits]  WITH CHECK ADD  CONSTRAINT [fk_audit_lead] FOREIGN KEY([lead_auditor_id])
REFERENCES [compliance].[auditors] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[fk_audit_lead]') AND parent_object_id = OBJECT_ID(N'[compliance].[audits]'))
ALTER TABLE [compliance].[audits] CHECK CONSTRAINT [fk_audit_lead]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[fk_audit_standard]') AND parent_object_id = OBJECT_ID(N'[compliance].[audits]'))
ALTER TABLE [compliance].[audits]  WITH CHECK ADD  CONSTRAINT [fk_audit_standard] FOREIGN KEY([standard_id])
REFERENCES [compliance].[standards] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[fk_audit_standard]') AND parent_object_id = OBJECT_ID(N'[compliance].[audits]'))
ALTER TABLE [compliance].[audits] CHECK CONSTRAINT [fk_audit_standard]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_compliance_audits_company]') AND parent_object_id = OBJECT_ID(N'[compliance].[audits]'))
ALTER TABLE [compliance].[audits]  WITH CHECK ADD  CONSTRAINT [FK_compliance_audits_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_compliance_audits_company]') AND parent_object_id = OBJECT_ID(N'[compliance].[audits]'))
ALTER TABLE [compliance].[audits] CHECK CONSTRAINT [FK_compliance_audits_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CHK_compliance_audits_total_findings_nn]') AND parent_object_id = OBJECT_ID(N'[compliance].[audits]'))
ALTER TABLE [compliance].[audits]  WITH CHECK ADD  CONSTRAINT [CHK_compliance_audits_total_findings_nn] CHECK  (([total_findings]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CHK_compliance_audits_total_findings_nn]') AND parent_object_id = OBJECT_ID(N'[compliance].[audits]'))
ALTER TABLE [compliance].[audits] CHECK CONSTRAINT [CHK_compliance_audits_total_findings_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[ck_audit_result]') AND parent_object_id = OBJECT_ID(N'[compliance].[audits]'))
ALTER TABLE [compliance].[audits]  WITH CHECK ADD  CONSTRAINT [ck_audit_result] CHECK  (([overall_result] IS NULL OR ([overall_result]='suspendido' OR [overall_result]='critico' OR [overall_result]='mayor' OR [overall_result]='menor' OR [overall_result]='conforme')))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[ck_audit_result]') AND parent_object_id = OBJECT_ID(N'[compliance].[audits]'))
ALTER TABLE [compliance].[audits] CHECK CONSTRAINT [ck_audit_result]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[ck_audit_status]') AND parent_object_id = OBJECT_ID(N'[compliance].[audits]'))
ALTER TABLE [compliance].[audits]  WITH CHECK ADD  CONSTRAINT [ck_audit_status] CHECK  (([status]='pospuesta' OR [status]='cancelada' OR [status]='completada' OR [status]='en_curso' OR [status]='planificada'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[ck_audit_status]') AND parent_object_id = OBJECT_ID(N'[compliance].[audits]'))
ALTER TABLE [compliance].[audits] CHECK CONSTRAINT [ck_audit_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[ck_audit_type]') AND parent_object_id = OBJECT_ID(N'[compliance].[audits]'))
ALTER TABLE [compliance].[audits]  WITH CHECK ADD  CONSTRAINT [ck_audit_type] CHECK  (([audit_type]='especial' OR [audit_type]='seguimiento' OR [audit_type]='certificacion' OR [audit_type]='cliente' OR [audit_type]='externa' OR [audit_type]='interna'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[ck_audit_type]') AND parent_object_id = OBJECT_ID(N'[compliance].[audits]'))
ALTER TABLE [compliance].[audits] CHECK CONSTRAINT [ck_audit_type]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK_audits_duration_days_nonneg]') AND parent_object_id = OBJECT_ID(N'[compliance].[audits]'))
ALTER TABLE [compliance].[audits]  WITH CHECK ADD  CONSTRAINT [CK_audits_duration_days_nonneg] CHECK  (([duration_days] IS NULL OR [duration_days]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK_audits_duration_days_nonneg]') AND parent_object_id = OBJECT_ID(N'[compliance].[audits]'))
ALTER TABLE [compliance].[audits] CHECK CONSTRAINT [CK_audits_duration_days_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[tr_audits_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_audits_audit] ON [compliance].[audits]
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
        VALUES (''audits'', ''compliance'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [compliance].[audits] ENABLE TRIGGER [tr_audits_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[TR_audits_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [compliance].[TR_audits_modified_at] ON [compliance].[audits] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [compliance].[audits] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [compliance].[audits] ENABLE TRIGGER [TR_audits_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[trg_audit_compliance_audits]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_compliance_audits] ON [compliance].[audits]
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
                ''compliance.audits'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [compliance].[audits] ENABLE TRIGGER [trg_audit_compliance_audits]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[compliance_matrix]') AND type in (N'U'))
BEGIN
CREATE TABLE [compliance].[compliance_matrix](
	[id] [uniqueidentifier] NOT NULL,
	[standard_id] [uniqueidentifier] NOT NULL,
	[clause_number] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[clause_title] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[responsible_role] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[department_id] [uniqueidentifier] NULL,
	[compliance_level] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[evidence_description] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[last_review_date] [date] NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [pk_comp_matrix] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[compliance_matrix]') AND name = N'IX_compliance_matrix_department_id_fk')
CREATE NONCLUSTERED INDEX [IX_compliance_matrix_department_id_fk] ON [compliance].[compliance_matrix]
(
	[department_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[compliance_matrix]') AND name = N'IX_compliance_matrix_standard_id')
CREATE NONCLUSTERED INDEX [IX_compliance_matrix_standard_id] ON [compliance].[compliance_matrix]
(
	[standard_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__compliance_m__id__12A9974E]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[compliance_matrix] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__complianc__compl__139DBB87]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[compliance_matrix] ADD  DEFAULT ('pendiente') FOR [compliance_level]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__complianc__is_ac__1491DFC0]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[compliance_matrix] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__complianc__creat__2B960C00]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[compliance_matrix] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__complianc__modif__72D4269E]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[compliance_matrix] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[fk_cm_standard2]') AND parent_object_id = OBJECT_ID(N'[compliance].[compliance_matrix]'))
ALTER TABLE [compliance].[compliance_matrix]  WITH CHECK ADD  CONSTRAINT [fk_cm_standard2] FOREIGN KEY([standard_id])
REFERENCES [compliance].[standards] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[fk_cm_standard2]') AND parent_object_id = OBJECT_ID(N'[compliance].[compliance_matrix]'))
ALTER TABLE [compliance].[compliance_matrix] CHECK CONSTRAINT [fk_cm_standard2]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_compliance_matrix_department_id]') AND parent_object_id = OBJECT_ID(N'[compliance].[compliance_matrix]'))
ALTER TABLE [compliance].[compliance_matrix]  WITH CHECK ADD  CONSTRAINT [FK_compliance_matrix_department_id] FOREIGN KEY([department_id])
REFERENCES [master].[departments] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_compliance_matrix_department_id]') AND parent_object_id = OBJECT_ID(N'[compliance].[compliance_matrix]'))
ALTER TABLE [compliance].[compliance_matrix] CHECK CONSTRAINT [FK_compliance_matrix_department_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[ck_cm_level2]') AND parent_object_id = OBJECT_ID(N'[compliance].[compliance_matrix]'))
ALTER TABLE [compliance].[compliance_matrix]  WITH CHECK ADD  CONSTRAINT [ck_cm_level2] CHECK  (([compliance_level]='pendiente' OR [compliance_level]='no_aplica' OR [compliance_level]='no_conforme' OR [compliance_level]='parcial' OR [compliance_level]='conforme'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[ck_cm_level2]') AND parent_object_id = OBJECT_ID(N'[compliance].[compliance_matrix]'))
ALTER TABLE [compliance].[compliance_matrix] CHECK CONSTRAINT [ck_cm_level2]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[tr_compliance_matrix_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_compliance_matrix_audit] ON [compliance].[compliance_matrix]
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
        VALUES (''compliance_matrix'', ''compliance'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [compliance].[compliance_matrix] ENABLE TRIGGER [tr_compliance_matrix_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[TR_compliance_matrix_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [compliance].[TR_compliance_matrix_modified_at] ON [compliance].[compliance_matrix] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [compliance].[compliance_matrix] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [compliance].[compliance_matrix] ENABLE TRIGGER [TR_compliance_matrix_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[trg_audit_compliance_compliance_matrix]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_compliance_compliance_matrix] ON [compliance].[compliance_matrix]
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
                ''compliance.compliance_matrix'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [compliance].[compliance_matrix] ENABLE TRIGGER [trg_audit_compliance_compliance_matrix]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[data_breaches]') AND type in (N'U'))
BEGIN
CREATE TABLE [compliance].[data_breaches](
	[id] [uniqueidentifier] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[breach_ref] [varchar](40) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[detected_at] [datetime2](7) NOT NULL,
	[occurred_at] [datetime2](7) NULL,
	[description] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[breach_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[affected_data] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[affected_count] [int] NULL,
	[risk_level] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[notified_aepd] [bit] NOT NULL,
	[notified_aepd_at] [datetime2](7) NULL,
	[aepd_reference] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[notified_subjects] [bit] NOT NULL,
	[notified_subjects_at] [datetime2](7) NULL,
	[within_72h]  AS (case when [notified_aepd_at] IS NOT NULL AND datediff(hour,[detected_at],[notified_aepd_at])<=(72) then (1) else (0) end) PERSISTED NOT NULL,
	[containment_measures] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[breach_state] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[approved_by] [uniqueidentifier] NULL,
	[approved_at] [datetime2](7) NULL,
	[is_demo_data] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [uniqueidentifier] NULL,
 CONSTRAINT [PK_breach] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_breach_ref] UNIQUE NONCLUSTERED 
(
	[company_id] ASC,
	[breach_ref] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[data_breaches]') AND name = N'IX_breach_company')
CREATE NONCLUSTERED INDEX [IX_breach_company] ON [compliance].[data_breaches]
(
	[company_id] ASC,
	[breach_state] ASC,
	[detected_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF_breach_id]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[data_breaches] ADD  CONSTRAINT [DF_breach_id]  DEFAULT (newid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF_breach_risk]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[data_breaches] ADD  CONSTRAINT [DF_breach_risk]  DEFAULT ('medio') FOR [risk_level]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF_breach_naepd]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[data_breaches] ADD  CONSTRAINT [DF_breach_naepd]  DEFAULT ((0)) FOR [notified_aepd]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF_breach_nsubj]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[data_breaches] ADD  CONSTRAINT [DF_breach_nsubj]  DEFAULT ((0)) FOR [notified_subjects]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF_breach_state]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[data_breaches] ADD  CONSTRAINT [DF_breach_state]  DEFAULT ('abierta') FOR [breach_state]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF_breach_status]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[data_breaches] ADD  CONSTRAINT [DF_breach_status]  DEFAULT ('draft') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF_breach_demo]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[data_breaches] ADD  CONSTRAINT [DF_breach_demo]  DEFAULT ((0)) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF_breach_created]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[data_breaches] ADD  CONSTRAINT [DF_breach_created]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK_breach_risk]') AND parent_object_id = OBJECT_ID(N'[compliance].[data_breaches]'))
ALTER TABLE [compliance].[data_breaches]  WITH CHECK ADD  CONSTRAINT [CK_breach_risk] CHECK  (([risk_level]='alto' OR [risk_level]='medio' OR [risk_level]='bajo'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK_breach_risk]') AND parent_object_id = OBJECT_ID(N'[compliance].[data_breaches]'))
ALTER TABLE [compliance].[data_breaches] CHECK CONSTRAINT [CK_breach_risk]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK_breach_state]') AND parent_object_id = OBJECT_ID(N'[compliance].[data_breaches]'))
ALTER TABLE [compliance].[data_breaches]  WITH CHECK ADD  CONSTRAINT [CK_breach_state] CHECK  (([breach_state]='cerrada' OR [breach_state]='contenida' OR [breach_state]='abierta'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK_breach_state]') AND parent_object_id = OBJECT_ID(N'[compliance].[data_breaches]'))
ALTER TABLE [compliance].[data_breaches] CHECK CONSTRAINT [CK_breach_state]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK_breach_status]') AND parent_object_id = OBJECT_ID(N'[compliance].[data_breaches]'))
ALTER TABLE [compliance].[data_breaches]  WITH CHECK ADD  CONSTRAINT [CK_breach_status] CHECK  (([status]='closed' OR [status]='approved' OR [status]='draft'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK_breach_status]') AND parent_object_id = OBJECT_ID(N'[compliance].[data_breaches]'))
ALTER TABLE [compliance].[data_breaches] CHECK CONSTRAINT [CK_breach_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK_breach_type]') AND parent_object_id = OBJECT_ID(N'[compliance].[data_breaches]'))
ALTER TABLE [compliance].[data_breaches]  WITH CHECK ADD  CONSTRAINT [CK_breach_type] CHECK  (([breach_type]='mixta' OR [breach_type]='disponibilidad' OR [breach_type]='integridad' OR [breach_type]='confidencialidad'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK_breach_type]') AND parent_object_id = OBJECT_ID(N'[compliance].[data_breaches]'))
ALTER TABLE [compliance].[data_breaches] CHECK CONSTRAINT [CK_breach_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[trg_audit_compliance_data_breaches]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [compliance].[trg_audit_compliance_data_breaches] ON [compliance].[data_breaches]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''compliance.data_breaches'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [compliance].[data_breaches] ENABLE TRIGGER [trg_audit_compliance_data_breaches]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[data_consents]') AND type in (N'U'))
BEGIN
CREATE TABLE [compliance].[data_consents](
	[id] [uniqueidentifier] NOT NULL,
	[staff_id] [uniqueidentifier] NOT NULL,
	[consent_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[consent_given] [bit] NOT NULL,
	[consent_date] [datetime2](3) NULL,
	[consent_method] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[document_signed_path] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[revoked] [bit] NOT NULL,
	[revoked_date] [datetime2](3) NULL,
	[revoked_reason] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NULL,
	[legal_basis] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[retention_period_months] [int] NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [pk_consents] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[data_consents]') AND name = N'ix_consent_staff')
CREATE NONCLUSTERED INDEX [ix_consent_staff] ON [compliance].[data_consents]
(
	[staff_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[data_consents]') AND name = N'ix_consent_type')
CREATE NONCLUSTERED INDEX [ix_consent_type] ON [compliance].[data_consents]
(
	[consent_type] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__data_consent__id__0AD36B5C]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[data_consents] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__data_cons__conse__0BC78F95]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[data_consents] ADD  DEFAULT ((0)) FOR [consent_given]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__data_cons__revok__0CBBB3CE]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[data_consents] ADD  DEFAULT ((0)) FOR [revoked]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__data_cons__creat__0DAFD807]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[data_consents] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__data_cons__modif__507F0E9A]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[data_consents] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[fk_consent_staff]') AND parent_object_id = OBJECT_ID(N'[compliance].[data_consents]'))
ALTER TABLE [compliance].[data_consents]  WITH CHECK ADD  CONSTRAINT [fk_consent_staff] FOREIGN KEY([staff_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[fk_consent_staff]') AND parent_object_id = OBJECT_ID(N'[compliance].[data_consents]'))
ALTER TABLE [compliance].[data_consents] CHECK CONSTRAINT [fk_consent_staff]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[ck_consent_basis]') AND parent_object_id = OBJECT_ID(N'[compliance].[data_consents]'))
ALTER TABLE [compliance].[data_consents]  WITH CHECK ADD  CONSTRAINT [ck_consent_basis] CHECK  (([legal_basis]='interes_publico' OR [legal_basis]='interes_vital' OR [legal_basis]='interes_legitimo' OR [legal_basis]='obligacion_legal' OR [legal_basis]='contrato' OR [legal_basis]='consentimiento'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[ck_consent_basis]') AND parent_object_id = OBJECT_ID(N'[compliance].[data_consents]'))
ALTER TABLE [compliance].[data_consents] CHECK CONSTRAINT [ck_consent_basis]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[ck_consent_method]') AND parent_object_id = OBJECT_ID(N'[compliance].[data_consents]'))
ALTER TABLE [compliance].[data_consents]  WITH CHECK ADD  CONSTRAINT [ck_consent_method] CHECK  (([consent_method] IS NULL OR ([consent_method]='verbal' OR [consent_method]='portal_web' OR [consent_method]='email' OR [consent_method]='firma_papel' OR [consent_method]='firma_digital')))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[ck_consent_method]') AND parent_object_id = OBJECT_ID(N'[compliance].[data_consents]'))
ALTER TABLE [compliance].[data_consents] CHECK CONSTRAINT [ck_consent_method]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[ck_consent_type]') AND parent_object_id = OBJECT_ID(N'[compliance].[data_consents]'))
ALTER TABLE [compliance].[data_consents]  WITH CHECK ADD  CONSTRAINT [ck_consent_type] CHECK  (([consent_type]='otro' OR [consent_type]='comunicaciones' OR [consent_type]='datos_salud' OR [consent_type]='evaluacion_rendimiento' OR [consent_type]='geolocalizacion' OR [consent_type]='imagen' OR [consent_type]='biometria' OR [consent_type]='datos_personales'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[ck_consent_type]') AND parent_object_id = OBJECT_ID(N'[compliance].[data_consents]'))
ALTER TABLE [compliance].[data_consents] CHECK CONSTRAINT [ck_consent_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[tr_data_consents_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_data_consents_audit] ON [compliance].[data_consents]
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
        VALUES (''data_consents'', ''compliance'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [compliance].[data_consents] ENABLE TRIGGER [tr_data_consents_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[TR_data_consents_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [compliance].[TR_data_consents_modified_at] ON [compliance].[data_consents] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [compliance].[data_consents] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [compliance].[data_consents] ENABLE TRIGGER [TR_data_consents_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[trg_audit_compliance_data_consents]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_compliance_data_consents] ON [compliance].[data_consents]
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
                ''compliance.data_consents'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [compliance].[data_consents] ENABLE TRIGGER [trg_audit_compliance_data_consents]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[data_processing_registry]') AND type in (N'U'))
BEGIN
CREATE TABLE [compliance].[data_processing_registry](
	[id] [uniqueidentifier] NOT NULL,
	[activity_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[purpose] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[legal_basis] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[data_categories] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[data_subjects] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[recipients] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[international_transfers] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NULL,
	[retention_period] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[security_measures] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[dpia_required] [bit] NOT NULL,
	[dpia_completed] [bit] NOT NULL,
	[dpia_date] [date] NULL,
	[responsible_id] [uniqueidentifier] NULL,
	[last_review_date] [date] NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [pk_dpr] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[data_processing_registry]') AND name = N'IX_data_processing_registry_responsible_id')
CREATE NONCLUSTERED INDEX [IX_data_processing_registry_responsible_id] ON [compliance].[data_processing_registry]
(
	[responsible_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__data_process__id__1DE63FD0]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[data_processing_registry] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__data_proc__dpia___1EDA6409]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[data_processing_registry] ADD  DEFAULT ((0)) FOR [dpia_required]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__data_proc__dpia___1FCE8842]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[data_processing_registry] ADD  DEFAULT ((0)) FOR [dpia_completed]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__data_proc__is_ac__20C2AC7B]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[data_processing_registry] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__data_proc__creat__21B6D0B4]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[data_processing_registry] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__data_proc__modif__209AF14E]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[data_processing_registry] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[fk_dpr_responsible]') AND parent_object_id = OBJECT_ID(N'[compliance].[data_processing_registry]'))
ALTER TABLE [compliance].[data_processing_registry]  WITH CHECK ADD  CONSTRAINT [fk_dpr_responsible] FOREIGN KEY([responsible_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[fk_dpr_responsible]') AND parent_object_id = OBJECT_ID(N'[compliance].[data_processing_registry]'))
ALTER TABLE [compliance].[data_processing_registry] CHECK CONSTRAINT [fk_dpr_responsible]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[ck_dpr_basis]') AND parent_object_id = OBJECT_ID(N'[compliance].[data_processing_registry]'))
ALTER TABLE [compliance].[data_processing_registry]  WITH CHECK ADD  CONSTRAINT [ck_dpr_basis] CHECK  (([legal_basis]='interes_publico' OR [legal_basis]='interes_vital' OR [legal_basis]='interes_legitimo' OR [legal_basis]='obligacion_legal' OR [legal_basis]='contrato' OR [legal_basis]='consentimiento'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[ck_dpr_basis]') AND parent_object_id = OBJECT_ID(N'[compliance].[data_processing_registry]'))
ALTER TABLE [compliance].[data_processing_registry] CHECK CONSTRAINT [ck_dpr_basis]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[tr_data_processing_registry_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_data_processing_registry_audit] ON [compliance].[data_processing_registry]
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
        VALUES (''data_processing_registry'', ''compliance'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [compliance].[data_processing_registry] ENABLE TRIGGER [tr_data_processing_registry_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[TR_data_processing_registry_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [compliance].[TR_data_processing_registry_modified_at] ON [compliance].[data_processing_registry] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [compliance].[data_processing_registry] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [compliance].[data_processing_registry] ENABLE TRIGGER [TR_data_processing_registry_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[trg_audit_compliance_data_processing_registry]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_compliance_data_processing_registry] ON [compliance].[data_processing_registry]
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
                ''compliance.data_processing_registry'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [compliance].[data_processing_registry] ENABLE TRIGGER [trg_audit_compliance_data_processing_registry]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[data_retention_policies]') AND type in (N'U'))
BEGIN
CREATE TABLE [compliance].[data_retention_policies](
	[id] [int] IDENTITY(1,1) NOT NULL,
	[policy_code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[policy_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[data_category] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[schema_name] [nvarchar](128) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[table_pattern] [nvarchar](128) COLLATE Modern_Spanish_CI_AS NULL,
	[retention_months] [int] NOT NULL,
	[legal_basis] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[action_on_expiry] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[review_frequency_months] [int] NOT NULL,
	[last_review_date] [date] NULL,
	[next_review_date]  AS (dateadd(month,[review_frequency_months],isnull([last_review_date],getdate()))),
	[responsible_role] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[notes] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[table_name] [nvarchar](128) COLLATE Modern_Spanish_CI_AS NULL,
	[date_column] [nvarchar](128) COLLATE Modern_Spanish_CI_AS NULL,
	[retention_days] [int] NULL,
	[archive_strategy] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[priority] [varchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[last_purge_at] [datetime2](7) NULL,
	[rows_purged_last] [bigint] NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[policy_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__data_rete__actio__2240E099]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[data_retention_policies] ADD  DEFAULT ('anonymize') FOR [action_on_expiry]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__data_rete__revie__2429290B]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[data_retention_policies] ADD  DEFAULT ((12)) FOR [review_frequency_months]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__data_rete__respo__251D4D44]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[data_retention_policies] ADD  DEFAULT ('DPO') FOR [responsible_role]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__data_rete__is_ac__2611717D]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[data_retention_policies] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__data_rete__creat__255FA66B]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[data_retention_policies] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__data_rete__archi__3124C824]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[data_retention_policies] ADD  DEFAULT ('delete') FOR [archive_strategy]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__data_rete__prior__3218EC5D]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[data_retention_policies] ADD  DEFAULT ('medium') FOR [priority]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__data_rete__modif__2653CAA4]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[data_retention_policies] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK__data_rete__actio__233504D2]') AND parent_object_id = OBJECT_ID(N'[compliance].[data_retention_policies]'))
ALTER TABLE [compliance].[data_retention_policies]  WITH CHECK ADD CHECK  (([action_on_expiry]='retain' OR [action_on_expiry]='delete' OR [action_on_expiry]='archive' OR [action_on_expiry]='anonymize'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK__data_rete__data___214CBC60]') AND parent_object_id = OBJECT_ID(N'[compliance].[data_retention_policies]'))
ALTER TABLE [compliance].[data_retention_policies]  WITH CHECK ADD CHECK  (([data_category]='medical' OR [data_category]='legal' OR [data_category]='audit' OR [data_category]='telemetry' OR [data_category]='quality' OR [data_category]='financial' OR [data_category]='operational' OR [data_category]='personal'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK_data_retention_policies_retention_days_nonneg]') AND parent_object_id = OBJECT_ID(N'[compliance].[data_retention_policies]'))
ALTER TABLE [compliance].[data_retention_policies]  WITH CHECK ADD  CONSTRAINT [CK_data_retention_policies_retention_days_nonneg] CHECK  (([retention_days] IS NULL OR [retention_days]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK_data_retention_policies_retention_days_nonneg]') AND parent_object_id = OBJECT_ID(N'[compliance].[data_retention_policies]'))
ALTER TABLE [compliance].[data_retention_policies] CHECK CONSTRAINT [CK_data_retention_policies_retention_days_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[tr_data_retention_policies_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_data_retention_policies_audit] ON [compliance].[data_retention_policies]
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
        VALUES (''data_retention_policies'', ''compliance'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [compliance].[data_retention_policies] ENABLE TRIGGER [tr_data_retention_policies_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[TR_data_retention_policies_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [compliance].[TR_data_retention_policies_modified_at] ON [compliance].[data_retention_policies] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [compliance].[data_retention_policies] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [compliance].[data_retention_policies] ENABLE TRIGGER [TR_data_retention_policies_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[trg_audit_compliance_data_retention_policies]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_compliance_data_retention_policies] ON [compliance].[data_retention_policies]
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
                ''compliance.data_retention_policies'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [compliance].[data_retention_policies] ENABLE TRIGGER [trg_audit_compliance_data_retention_policies]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[data_rights_requests]') AND type in (N'U'))
BEGIN
CREATE TABLE [compliance].[data_rights_requests](
	[id] [uniqueidentifier] NOT NULL,
	[staff_id] [uniqueidentifier] NULL,
	[requester_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[requester_email] [nvarchar](200) COLLATE Modern_Spanish_CI_AS MASKED WITH (FUNCTION = 'email()') NULL,
	[right_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[request_date] [date] NOT NULL,
	[response_deadline] [date] NOT NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[response_date] [date] NULL,
	[response_notes] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[handled_by] [uniqueidentifier] NULL,
	[actions_taken] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [pk_rights] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[data_rights_requests]') AND name = N'IX_data_rights_requests_handled_by')
CREATE NONCLUSTERED INDEX [IX_data_rights_requests_handled_by] ON [compliance].[data_rights_requests]
(
	[handled_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[data_rights_requests]') AND name = N'IX_data_rights_requests_staff_id')
CREATE NONCLUSTERED INDEX [IX_data_rights_requests_staff_id] ON [compliance].[data_rights_requests]
(
	[staff_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[data_rights_requests]') AND name = N'ix_rights_status')
CREATE NONCLUSTERED INDEX [ix_rights_status] ON [compliance].[data_rights_requests]
(
	[status] ASC
)
WHERE ([status]<>'archivada')
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__data_rights___id__145CD596]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[data_rights_requests] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__data_righ__reque__1550F9CF]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[data_rights_requests] ADD  DEFAULT (CONVERT([date],getdate())) FOR [request_date]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__data_righ__statu__16451E08]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[data_rights_requests] ADD  DEFAULT ('recibida') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__data_righ__creat__17394241]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[data_rights_requests] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__data_righ__modif__7E45D94A]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[data_rights_requests] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[fk_rights_handled]') AND parent_object_id = OBJECT_ID(N'[compliance].[data_rights_requests]'))
ALTER TABLE [compliance].[data_rights_requests]  WITH CHECK ADD  CONSTRAINT [fk_rights_handled] FOREIGN KEY([handled_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[fk_rights_handled]') AND parent_object_id = OBJECT_ID(N'[compliance].[data_rights_requests]'))
ALTER TABLE [compliance].[data_rights_requests] CHECK CONSTRAINT [fk_rights_handled]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[fk_rights_staff]') AND parent_object_id = OBJECT_ID(N'[compliance].[data_rights_requests]'))
ALTER TABLE [compliance].[data_rights_requests]  WITH CHECK ADD  CONSTRAINT [fk_rights_staff] FOREIGN KEY([staff_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[fk_rights_staff]') AND parent_object_id = OBJECT_ID(N'[compliance].[data_rights_requests]'))
ALTER TABLE [compliance].[data_rights_requests] CHECK CONSTRAINT [fk_rights_staff]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[ck_rights_status]') AND parent_object_id = OBJECT_ID(N'[compliance].[data_rights_requests]'))
ALTER TABLE [compliance].[data_rights_requests]  WITH CHECK ADD  CONSTRAINT [ck_rights_status] CHECK  (([status]='rechazada' OR [status]='archivada' OR [status]='respondida' OR [status]='en_proceso' OR [status]='recibida'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[ck_rights_status]') AND parent_object_id = OBJECT_ID(N'[compliance].[data_rights_requests]'))
ALTER TABLE [compliance].[data_rights_requests] CHECK CONSTRAINT [ck_rights_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[ck_rights_type]') AND parent_object_id = OBJECT_ID(N'[compliance].[data_rights_requests]'))
ALTER TABLE [compliance].[data_rights_requests]  WITH CHECK ADD  CONSTRAINT [ck_rights_type] CHECK  (([right_type]='limitacion' OR [right_type]='olvido' OR [right_type]='portabilidad' OR [right_type]='oposicion' OR [right_type]='cancelacion' OR [right_type]='rectificacion' OR [right_type]='acceso'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[ck_rights_type]') AND parent_object_id = OBJECT_ID(N'[compliance].[data_rights_requests]'))
ALTER TABLE [compliance].[data_rights_requests] CHECK CONSTRAINT [ck_rights_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[tr_data_rights_requests_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_data_rights_requests_audit] ON [compliance].[data_rights_requests]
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
        VALUES (''data_rights_requests'', ''compliance'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [compliance].[data_rights_requests] ENABLE TRIGGER [tr_data_rights_requests_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[TR_data_rights_requests_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [compliance].[TR_data_rights_requests_modified_at] ON [compliance].[data_rights_requests] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [compliance].[data_rights_requests] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [compliance].[data_rights_requests] ENABLE TRIGGER [TR_data_rights_requests_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[trg_audit_compliance_data_rights_requests]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_compliance_data_rights_requests] ON [compliance].[data_rights_requests]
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
                ''compliance.data_rights_requests'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [compliance].[data_rights_requests] ENABLE TRIGGER [trg_audit_compliance_data_rights_requests]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[dpia_assessments]') AND type in (N'U'))
BEGIN
CREATE TABLE [compliance].[dpia_assessments](
	[id] [uniqueidentifier] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[dpia_ref] [varchar](40) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[processing_activity_id] [uniqueidentifier] NULL,
	[title] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[necessity_assessment] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[risks_identified] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[mitigation_measures] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[residual_risk] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[prior_consultation] [bit] NOT NULL,
	[prior_consultation_at] [datetime2](7) NULL,
	[dpo_opinion] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[dpo_approved_by] [uniqueidentifier] NULL,
	[dpo_approved_at] [datetime2](7) NULL,
	[review_date] [date] NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[approved_by] [uniqueidentifier] NULL,
	[approved_at] [datetime2](7) NULL,
	[is_demo_data] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [uniqueidentifier] NULL,
 CONSTRAINT [PK_dpia] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_dpia_ref] UNIQUE NONCLUSTERED 
(
	[company_id] ASC,
	[dpia_ref] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[dpia_assessments]') AND name = N'IX_dpia_company')
CREATE NONCLUSTERED INDEX [IX_dpia_company] ON [compliance].[dpia_assessments]
(
	[company_id] ASC,
	[status] ASC,
	[residual_risk] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF_dpia_id]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[dpia_assessments] ADD  CONSTRAINT [DF_dpia_id]  DEFAULT (newid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF_dpia_residual]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[dpia_assessments] ADD  CONSTRAINT [DF_dpia_residual]  DEFAULT ('medio') FOR [residual_risk]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF_dpia_prior]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[dpia_assessments] ADD  CONSTRAINT [DF_dpia_prior]  DEFAULT ((0)) FOR [prior_consultation]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF_dpia_status]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[dpia_assessments] ADD  CONSTRAINT [DF_dpia_status]  DEFAULT ('draft') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF_dpia_demo]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[dpia_assessments] ADD  CONSTRAINT [DF_dpia_demo]  DEFAULT ((0)) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF_dpia_created]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[dpia_assessments] ADD  CONSTRAINT [DF_dpia_created]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_dpia_activity]') AND parent_object_id = OBJECT_ID(N'[compliance].[dpia_assessments]'))
ALTER TABLE [compliance].[dpia_assessments]  WITH CHECK ADD  CONSTRAINT [FK_dpia_activity] FOREIGN KEY([processing_activity_id])
REFERENCES [compliance].[processing_activities] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_dpia_activity]') AND parent_object_id = OBJECT_ID(N'[compliance].[dpia_assessments]'))
ALTER TABLE [compliance].[dpia_assessments] CHECK CONSTRAINT [FK_dpia_activity]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK_dpia_residual]') AND parent_object_id = OBJECT_ID(N'[compliance].[dpia_assessments]'))
ALTER TABLE [compliance].[dpia_assessments]  WITH CHECK ADD  CONSTRAINT [CK_dpia_residual] CHECK  (([residual_risk]='alto' OR [residual_risk]='medio' OR [residual_risk]='bajo'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK_dpia_residual]') AND parent_object_id = OBJECT_ID(N'[compliance].[dpia_assessments]'))
ALTER TABLE [compliance].[dpia_assessments] CHECK CONSTRAINT [CK_dpia_residual]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK_dpia_status]') AND parent_object_id = OBJECT_ID(N'[compliance].[dpia_assessments]'))
ALTER TABLE [compliance].[dpia_assessments]  WITH CHECK ADD  CONSTRAINT [CK_dpia_status] CHECK  (([status]='closed' OR [status]='approved' OR [status]='draft'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK_dpia_status]') AND parent_object_id = OBJECT_ID(N'[compliance].[dpia_assessments]'))
ALTER TABLE [compliance].[dpia_assessments] CHECK CONSTRAINT [CK_dpia_status]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[trg_audit_compliance_dpia_assessments]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [compliance].[trg_audit_compliance_dpia_assessments] ON [compliance].[dpia_assessments]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''compliance.dpia_assessments'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [compliance].[dpia_assessments] ENABLE TRIGGER [trg_audit_compliance_dpia_assessments]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[dr_drills]') AND type in (N'U'))
BEGIN
CREATE TABLE [compliance].[dr_drills](
	[drill_id] [uniqueidentifier] NOT NULL,
	[drill_type] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[scope_description] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[scheduled_at] [datetime2](7) NOT NULL,
	[executed_at] [datetime2](7) NULL,
	[executed_by_staff_id] [uniqueidentifier] NULL,
	[director_present] [bit] NOT NULL,
	[director_signature] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[success] [bit] NULL,
	[rto_minutes_actual] [int] NULL,
	[rto_minutes_target] [int] NOT NULL,
	[rpo_minutes_actual] [int] NULL,
	[rpo_minutes_target] [int] NOT NULL,
	[verdict] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[observations] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[lessons_learned] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[evidence_path] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[evidence_sha256] [nvarchar](64) COLLATE Modern_Spanish_CI_AS NULL,
	[next_drill_due] [datetime2](7) NULL,
	[is_active] [bit] NOT NULL,
	[notes] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[drill_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[dr_drills]') AND name = N'IX_dr_drills_next_due')
CREATE NONCLUSTERED INDEX [IX_dr_drills_next_due] ON [compliance].[dr_drills]
(
	[next_drill_due] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[dr_drills]') AND name = N'IX_dr_drills_type_executed')
CREATE NONCLUSTERED INDEX [IX_dr_drills_type_executed] ON [compliance].[dr_drills]
(
	[drill_type] ASC,
	[executed_at] ASC
)
WHERE ([is_active]=(1) AND [success]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__dr_drills__drill__2749858B]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[dr_drills] ADD  DEFAULT (newid()) FOR [drill_id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__dr_drills__direc__283DA9C4]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[dr_drills] ADD  DEFAULT ((0)) FOR [director_present]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__dr_drills__rto_m__2931CDFD]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[dr_drills] ADD  DEFAULT ((60)) FOR [rto_minutes_target]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__dr_drills__rpo_m__2A25F236]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[dr_drills] ADD  DEFAULT ((0)) FOR [rpo_minutes_target]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__dr_drills__is_ac__2B1A166F]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[dr_drills] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__dr_drills__creat__2C0E3AA8]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[dr_drills] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__dr_drills__modif__2D025EE1]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[dr_drills] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__dr_drills__is_de__2DF6831A]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[dr_drills] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK__dr_drills__drill__6719F1DD]') AND parent_object_id = OBJECT_ID(N'[compliance].[dr_drills]'))
ALTER TABLE [compliance].[dr_drills]  WITH CHECK ADD CHECK  (([drill_type]='BCP_FORMULARIOS_PAPEL' OR [drill_type]='CYBER_TABLETOP' OR [drill_type]='GDPR_SUBJECT_RIGHTS' OR [drill_type]='IOC_PROPAGATION' OR [drill_type]='NETWORK_MESH_SPLIT' OR [drill_type]='CAJA_FAILOVER_GEMELA' OR [drill_type]='HUB_FAILOVER' OR [drill_type]='DB_BACKUP_RESTORE'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK__dr_drills__verdi__680E1616]') AND parent_object_id = OBJECT_ID(N'[compliance].[dr_drills]'))
ALTER TABLE [compliance].[dr_drills]  WITH CHECK ADD CHECK  (([verdict]='PARTIAL' OR [verdict]='FAIL' OR [verdict]='PASS_WITH_OBS' OR [verdict]='PASS' OR [verdict]=NULL))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[environment_records]') AND type in (N'U'))
BEGIN
CREATE TABLE [compliance].[environment_records](
	[id] [uniqueidentifier] NOT NULL,
	[zone_name] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[machine_id] [uniqueidentifier] NULL,
	[temperature_c] [decimal](5, 1) NULL,
	[humidity_pct] [decimal](5, 1) NULL,
	[particle_count_m3] [int] NULL,
	[vibration_mm_s] [decimal](6, 2) NULL,
	[noise_db] [decimal](5, 1) NULL,
	[lighting_lux] [int] NULL,
	[air_pressure_hpa] [decimal](6, 1) NULL,
	[oil_mist_mg_m3] [decimal](6, 2) NULL,
	[source] [varchar](15) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[recorded_at] [datetime2](3) NOT NULL,
	[recorded_by] [uniqueidentifier] NULL,
	[shift_code] [varchar](5) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [pk_environment_records] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[environment_records]') AND name = N'IX_environment_records_company_id')
CREATE NONCLUSTERED INDEX [IX_environment_records_company_id] ON [compliance].[environment_records]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[environment_records]') AND name = N'ix_er_machine')
CREATE NONCLUSTERED INDEX [ix_er_machine] ON [compliance].[environment_records]
(
	[machine_id] ASC,
	[recorded_at] DESC
)
WHERE ([machine_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[environment_records]') AND name = N'ix_er_zone_time')
CREATE NONCLUSTERED INDEX [ix_er_zone_time] ON [compliance].[environment_records]
(
	[zone_name] ASC,
	[recorded_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__environment___id__19025A79]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[environment_records] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__environme__sourc__19F67EB2]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[environment_records] ADD  DEFAULT ('manual') FOR [source]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__environme__recor__1BDEC724]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[environment_records] ADD  DEFAULT (sysdatetime()) FOR [recorded_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__environme__creat__2C8A3039]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[environment_records] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__environme__modif__0D881CDA]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[environment_records] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_compliance_environment_records_company]') AND parent_object_id = OBJECT_ID(N'[compliance].[environment_records]'))
ALTER TABLE [compliance].[environment_records]  WITH CHECK ADD  CONSTRAINT [FK_compliance_environment_records_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_compliance_environment_records_company]') AND parent_object_id = OBJECT_ID(N'[compliance].[environment_records]'))
ALTER TABLE [compliance].[environment_records] CHECK CONSTRAINT [FK_compliance_environment_records_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_environment_records_machine_id_to_machines]') AND parent_object_id = OBJECT_ID(N'[compliance].[environment_records]'))
ALTER TABLE [compliance].[environment_records]  WITH CHECK ADD  CONSTRAINT [FK_environment_records_machine_id_to_machines] FOREIGN KEY([machine_id])
REFERENCES [master].[machines] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_environment_records_machine_id_to_machines]') AND parent_object_id = OBJECT_ID(N'[compliance].[environment_records]'))
ALTER TABLE [compliance].[environment_records] CHECK CONSTRAINT [FK_environment_records_machine_id_to_machines]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK_environment_records_humidity_pct_pct]') AND parent_object_id = OBJECT_ID(N'[compliance].[environment_records]'))
ALTER TABLE [compliance].[environment_records]  WITH CHECK ADD  CONSTRAINT [CK_environment_records_humidity_pct_pct] CHECK  (([humidity_pct] IS NULL OR [humidity_pct]>=(0) AND [humidity_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK_environment_records_humidity_pct_pct]') AND parent_object_id = OBJECT_ID(N'[compliance].[environment_records]'))
ALTER TABLE [compliance].[environment_records] CHECK CONSTRAINT [CK_environment_records_humidity_pct_pct]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[ck_er_source]') AND parent_object_id = OBJECT_ID(N'[compliance].[environment_records]'))
ALTER TABLE [compliance].[environment_records]  WITH CHECK ADD  CONSTRAINT [ck_er_source] CHECK  (([source]='scheduled' OR [source]='plc' OR [source]='sensor_iot' OR [source]='manual'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[ck_er_source]') AND parent_object_id = OBJECT_ID(N'[compliance].[environment_records]'))
ALTER TABLE [compliance].[environment_records] CHECK CONSTRAINT [ck_er_source]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[tr_environment_records_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_environment_records_audit] ON [compliance].[environment_records]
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
        VALUES (''environment_records'', ''compliance'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [compliance].[environment_records] ENABLE TRIGGER [tr_environment_records_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[TR_environment_records_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [compliance].[TR_environment_records_modified_at] ON [compliance].[environment_records] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [compliance].[environment_records] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [compliance].[environment_records] ENABLE TRIGGER [TR_environment_records_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[trg_audit_compliance_environment_records]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_compliance_environment_records] ON [compliance].[environment_records]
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
                ''compliance.environment_records'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [compliance].[environment_records] ENABLE TRIGGER [trg_audit_compliance_environment_records]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[gdpr_consent_log]') AND type in (N'U'))
BEGIN
CREATE TABLE [compliance].[gdpr_consent_log](
	[id] [uniqueidentifier] NOT NULL,
	[staff_id] [uniqueidentifier] NOT NULL,
	[consent_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[granted] [bit] NOT NULL,
	[granted_at] [datetime2](7) NULL,
	[revoked_at] [datetime2](7) NULL,
	[ip_address] [varchar](45) COLLATE Modern_Spanish_CI_AS NULL,
	[user_agent] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[consent_version] [int] NULL,
	[legal_text_hash] [varchar](64) COLLATE Modern_Spanish_CI_AS NULL,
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
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[gdpr_consent_log]') AND name = N'IX_gdpr_consent_staff')
CREATE NONCLUSTERED INDEX [IX_gdpr_consent_staff] ON [compliance].[gdpr_consent_log]
(
	[staff_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[gdpr_consent_log]') AND name = N'IX_gdpr_consent_type')
CREATE NONCLUSTERED INDEX [IX_gdpr_consent_type] ON [compliance].[gdpr_consent_log]
(
	[consent_type] ASC,
	[granted] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__gdpr_consent__id__40D12008]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[gdpr_consent_log] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__gdpr_cons__conse__42B9687A]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[gdpr_consent_log] ADD  DEFAULT ((1)) FOR [consent_version]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__gdpr_cons__is_ac__43AD8CB3]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[gdpr_consent_log] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__gdpr_cons__creat__44A1B0EC]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[gdpr_consent_log] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__gdpr_cons__modif__1D897A79]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[gdpr_consent_log] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_gdpr_consent_log_staff_id]') AND parent_object_id = OBJECT_ID(N'[compliance].[gdpr_consent_log]'))
ALTER TABLE [compliance].[gdpr_consent_log]  WITH CHECK ADD  CONSTRAINT [FK_gdpr_consent_log_staff_id] FOREIGN KEY([staff_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_gdpr_consent_log_staff_id]') AND parent_object_id = OBJECT_ID(N'[compliance].[gdpr_consent_log]'))
ALTER TABLE [compliance].[gdpr_consent_log] CHECK CONSTRAINT [FK_gdpr_consent_log_staff_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK__gdpr_cons__conse__41C54441]') AND parent_object_id = OBJECT_ID(N'[compliance].[gdpr_consent_log]'))
ALTER TABLE [compliance].[gdpr_consent_log]  WITH CHECK ADD CHECK  (([consent_type]='videovigilancia' OR [consent_type]='cookies' OR [consent_type]='perfilado' OR [consent_type]='cesion_terceros' OR [consent_type]='comunicaciones' OR [consent_type]='geolocalizacion' OR [consent_type]='biometria' OR [consent_type]='datos_personales'))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[tr_gdpr_consent_log_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_gdpr_consent_log_audit] ON [compliance].[gdpr_consent_log]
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
        VALUES (''gdpr_consent_log'', ''compliance'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [compliance].[gdpr_consent_log] ENABLE TRIGGER [tr_gdpr_consent_log_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[TR_gdpr_consent_log_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [compliance].[TR_gdpr_consent_log_modified_at] ON [compliance].[gdpr_consent_log] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [compliance].[gdpr_consent_log] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [compliance].[gdpr_consent_log] ENABLE TRIGGER [TR_gdpr_consent_log_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[trg_audit_compliance_gdpr_consent_log]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_compliance_gdpr_consent_log] ON [compliance].[gdpr_consent_log]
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
                ''compliance.gdpr_consent_log'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [compliance].[gdpr_consent_log] ENABLE TRIGGER [trg_audit_compliance_gdpr_consent_log]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[gdpr_consents]') AND type in (N'U'))
BEGIN
CREATE TABLE [compliance].[gdpr_consents](
	[id] [int] IDENTITY(1,1) NOT NULL,
	[staff_id] [uniqueidentifier] NOT NULL,
	[consent_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[fecha_otorgamiento] [datetime2](7) NOT NULL,
	[fecha_revocacion] [datetime2](7) NULL,
	[evidence_url] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[notes] [nvarchar](2000) COLLATE Modern_Spanish_CI_AS NULL,
	[valid_until] [date] NULL,
	[granted_by] [uniqueidentifier] NULL,
	[revoked_by] [uniqueidentifier] NULL,
	[revocation_reason] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
 CONSTRAINT [PK_gdpr_consents] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF_gdpr_consents_otorg]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[gdpr_consents] ADD  CONSTRAINT [DF_gdpr_consents_otorg]  DEFAULT (sysutcdatetime()) FOR [fecha_otorgamiento]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF_gdpr_consents_active]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[gdpr_consents] ADD  CONSTRAINT [DF_gdpr_consents_active]  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK_gdpr_consent_type]') AND parent_object_id = OBJECT_ID(N'[compliance].[gdpr_consents]'))
ALTER TABLE [compliance].[gdpr_consents]  WITH CHECK ADD  CONSTRAINT [CK_gdpr_consent_type] CHECK  (([consent_type]='GENERAL' OR [consent_type]='ANALYTICS' OR [consent_type]='EMAIL_MARKETING' OR [consent_type]='LOCATION' OR [consent_type]='HEALTH' OR [consent_type]='BIOMETRIC'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK_gdpr_consent_type]') AND parent_object_id = OBJECT_ID(N'[compliance].[gdpr_consents]'))
ALTER TABLE [compliance].[gdpr_consents] CHECK CONSTRAINT [CK_gdpr_consent_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[gdpr_dpia]') AND type in (N'U'))
BEGIN
CREATE TABLE [compliance].[gdpr_dpia](
	[id] [uniqueidentifier] NOT NULL,
	[dpia_code] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[processing_registry_id] [uniqueidentifier] NULL,
	[title] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[necessity_assessment] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NULL,
	[risk_assessment] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NULL,
	[risk_level] [varchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[mitigation_measures] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NULL,
	[dpo_opinion] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NULL,
	[consultation_authority] [bit] NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[approved_by] [uniqueidentifier] NULL,
	[approved_at] [datetime2](7) NULL,
	[review_date] [datetime2](7) NULL,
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
	[dpia_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[gdpr_dpia]') AND name = N'IX_gdpr_dpia_approved_by_fk')
CREATE NONCLUSTERED INDEX [IX_gdpr_dpia_approved_by_fk] ON [compliance].[gdpr_dpia]
(
	[approved_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[gdpr_dpia]') AND name = N'IX_gdpr_dpia_status')
CREATE NONCLUSTERED INDEX [IX_gdpr_dpia_status] ON [compliance].[gdpr_dpia]
(
	[status] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__gdpr_dpia__id__487241D0]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[gdpr_dpia] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__gdpr_dpia__risk___49666609]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[gdpr_dpia] ADD  DEFAULT ('medio') FOR [risk_level]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__gdpr_dpia__consu__4B4EAE7B]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[gdpr_dpia] ADD  DEFAULT ((0)) FOR [consultation_authority]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__gdpr_dpia__statu__4C42D2B4]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[gdpr_dpia] ADD  DEFAULT ('borrador') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__gdpr_dpia__is_ac__4E2B1B26]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[gdpr_dpia] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__gdpr_dpia__creat__4F1F3F5F]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[gdpr_dpia] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__gdpr_dpia__modif__37494C7C]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[gdpr_dpia] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_gdpr_dpia_approved_by]') AND parent_object_id = OBJECT_ID(N'[compliance].[gdpr_dpia]'))
ALTER TABLE [compliance].[gdpr_dpia]  WITH CHECK ADD  CONSTRAINT [FK_gdpr_dpia_approved_by] FOREIGN KEY([approved_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_gdpr_dpia_approved_by]') AND parent_object_id = OBJECT_ID(N'[compliance].[gdpr_dpia]'))
ALTER TABLE [compliance].[gdpr_dpia] CHECK CONSTRAINT [FK_gdpr_dpia_approved_by]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK__gdpr_dpia__risk___4A5A8A42]') AND parent_object_id = OBJECT_ID(N'[compliance].[gdpr_dpia]'))
ALTER TABLE [compliance].[gdpr_dpia]  WITH CHECK ADD CHECK  (([risk_level]='muy_alto' OR [risk_level]='alto' OR [risk_level]='medio' OR [risk_level]='bajo'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK__gdpr_dpia__statu__4D36F6ED]') AND parent_object_id = OBJECT_ID(N'[compliance].[gdpr_dpia]'))
ALTER TABLE [compliance].[gdpr_dpia]  WITH CHECK ADD CHECK  (([status]='requiere_consulta' OR [status]='completada' OR [status]='en_curso' OR [status]='borrador'))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[tr_gdpr_dpia_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_gdpr_dpia_audit] ON [compliance].[gdpr_dpia]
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
        VALUES (''gdpr_dpia'', ''compliance'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [compliance].[gdpr_dpia] ENABLE TRIGGER [tr_gdpr_dpia_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[TR_gdpr_dpia_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [compliance].[TR_gdpr_dpia_modified_at] ON [compliance].[gdpr_dpia] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [compliance].[gdpr_dpia] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [compliance].[gdpr_dpia] ENABLE TRIGGER [TR_gdpr_dpia_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[trg_audit_compliance_gdpr_dpia]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_compliance_gdpr_dpia] ON [compliance].[gdpr_dpia]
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
                ''compliance.gdpr_dpia'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [compliance].[gdpr_dpia] ENABLE TRIGGER [trg_audit_compliance_gdpr_dpia]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[gdpr_erasure_requests]') AND type in (N'U'))
BEGIN
CREATE TABLE [compliance].[gdpr_erasure_requests](
	[id] [int] IDENTITY(1,1) NOT NULL,
	[staff_id] [uniqueidentifier] NOT NULL,
	[reason] [nvarchar](2000) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[requested_at] [datetime2](7) NOT NULL,
	[requested_by] [uniqueidentifier] NULL,
	[processed_at] [datetime2](7) NULL,
	[processed_by] [uniqueidentifier] NULL,
	[notes] [nvarchar](2000) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NOT NULL,
 CONSTRAINT [PK_gdpr_erasure_requests] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF_gdpr_erasure_status]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[gdpr_erasure_requests] ADD  CONSTRAINT [DF_gdpr_erasure_status]  DEFAULT ('pending') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF_gdpr_erasure_reqat]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[gdpr_erasure_requests] ADD  CONSTRAINT [DF_gdpr_erasure_reqat]  DEFAULT (sysutcdatetime()) FOR [requested_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK_gdpr_erasure_status]') AND parent_object_id = OBJECT_ID(N'[compliance].[gdpr_erasure_requests]'))
ALTER TABLE [compliance].[gdpr_erasure_requests]  WITH CHECK ADD  CONSTRAINT [CK_gdpr_erasure_status] CHECK  (([status]='rejected' OR [status]='completed' OR [status]='in_progress' OR [status]='pending'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK_gdpr_erasure_status]') AND parent_object_id = OBJECT_ID(N'[compliance].[gdpr_erasure_requests]'))
ALTER TABLE [compliance].[gdpr_erasure_requests] CHECK CONSTRAINT [CK_gdpr_erasure_status]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[trg_audit_compliance_gdpr_erasure_requests]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [compliance].[trg_audit_compliance_gdpr_erasure_requests] ON [compliance].[gdpr_erasure_requests]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''compliance.gdpr_erasure_requests'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [compliance].[gdpr_erasure_requests] ENABLE TRIGGER [trg_audit_compliance_gdpr_erasure_requests]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[iocs]') AND type in (N'U'))
BEGIN
CREATE TABLE [compliance].[iocs](
	[ioc_id] [uniqueidentifier] NOT NULL,
	[ioc_type] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[ioc_value] [nvarchar](2000) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[source_box_id] [uniqueidentifier] NULL,
	[severity] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[confidence_score] [decimal](3, 2) NOT NULL,
	[propagated] [bit] NOT NULL,
	[propagated_at] [datetime2](7) NULL,
	[boxes_notified] [int] NOT NULL,
	[quarantine_active] [bit] NOT NULL,
	[action_taken] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[notes] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[detected_at] [datetime2](7) NOT NULL,
	[expires_at] [datetime2](7) NULL,
	[is_active] [bit] NOT NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[ioc_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[iocs]') AND name = N'IX_iocs_pending_propagation_v675')
CREATE NONCLUSTERED INDEX [IX_iocs_pending_propagation_v675] ON [compliance].[iocs]
(
	[propagated] ASC,
	[detected_at] DESC
)
INCLUDE([ioc_id],[ioc_type],[ioc_value],[source_box_id],[severity],[confidence_score]) 
WHERE ([is_active]=(1) AND [propagated]=(0))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[iocs]') AND name = N'IX_iocs_propagated')
CREATE NONCLUSTERED INDEX [IX_iocs_propagated] ON [compliance].[iocs]
(
	[propagated] ASC,
	[severity] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[iocs]') AND name = N'IX_iocs_source_box')
CREATE NONCLUSTERED INDEX [IX_iocs_source_box] ON [compliance].[iocs]
(
	[source_box_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[iocs]') AND name = N'IX_iocs_type_value')
CREATE NONCLUSTERED INDEX [IX_iocs_type_value] ON [compliance].[iocs]
(
	[ioc_type] ASC,
	[ioc_value] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__iocs__ioc_id__2EEAA753]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[iocs] ADD  DEFAULT (newid()) FOR [ioc_id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__iocs__severity__2FDECB8C]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[iocs] ADD  DEFAULT ('MEDIUM') FOR [severity]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__iocs__confidence__30D2EFC5]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[iocs] ADD  DEFAULT ((0.80)) FOR [confidence_score]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__iocs__propagated__31C713FE]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[iocs] ADD  DEFAULT ((0)) FOR [propagated]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__iocs__boxes_noti__32BB3837]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[iocs] ADD  DEFAULT ((0)) FOR [boxes_notified]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__iocs__quarantine__33AF5C70]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[iocs] ADD  DEFAULT ((0)) FOR [quarantine_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__iocs__detected_a__34A380A9]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[iocs] ADD  DEFAULT (sysutcdatetime()) FOR [detected_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__iocs__is_active__3597A4E2]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[iocs] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__iocs__is_demo_da__368BC91B]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[iocs] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK__iocs__confidence__69023A4F]') AND parent_object_id = OBJECT_ID(N'[compliance].[iocs]'))
ALTER TABLE [compliance].[iocs]  WITH CHECK ADD CHECK  (([confidence_score]>=(0) AND [confidence_score]<=(1)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK__iocs__ioc_type__69F65E88]') AND parent_object_id = OBJECT_ID(N'[compliance].[iocs]'))
ALTER TABLE [compliance].[iocs]  WITH CHECK ADD CHECK  (([ioc_type]='YARA_RULE_MATCH' OR [ioc_type]='CREDENTIAL_LEAK' OR [ioc_type]='BEHAVIOR_ANOMALY' OR [ioc_type]='SIGNATURE_CVE' OR [ioc_type]='PATTERN_ATTACK' OR [ioc_type]='IP_SUSPICIOUS' OR [ioc_type]='HASH_MALICIOUS'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK__iocs__severity__6AEA82C1]') AND parent_object_id = OBJECT_ID(N'[compliance].[iocs]'))
ALTER TABLE [compliance].[iocs]  WITH CHECK ADD CHECK  (([severity]='CRITICAL' OR [severity]='HIGH' OR [severity]='MEDIUM' OR [severity]='LOW'))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[is_incidents]') AND type in (N'U'))
BEGIN
CREATE TABLE [compliance].[is_incidents](
	[id] [uniqueidentifier] NOT NULL,
	[incident_code] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[title] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[severity] [varchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[incident_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[affected_data] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[affected_systems] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[affected_persons] [int] NULL,
	[detected_at] [datetime2](7) NOT NULL,
	[detected_by] [uniqueidentifier] NULL,
	[notification_deadline] [datetime2](7) NULL,
	[notified_authorities] [bit] NULL,
	[notified_at] [datetime2](7) NULL,
	[notification_reference] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[containment_action] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NULL,
	[containment_at] [datetime2](7) NULL,
	[root_cause] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NULL,
	[corrective_action] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NULL,
	[preventive_action] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NULL,
	[lessons_learned] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[priority] [int] NULL,
	[responsible_id] [uniqueidentifier] NULL,
	[closed_at] [datetime2](7) NULL,
	[closed_by] [uniqueidentifier] NULL,
	[company_id] [uniqueidentifier] NULL,
	[is_active] [bit] NULL,
	[created_at] [datetime2](3) NOT NULL,
	[modified_at] [datetime2](7) NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[incident_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[is_incidents]') AND name = N'IX_is_incidents_closed_by_fk')
CREATE NONCLUSTERED INDEX [IX_is_incidents_closed_by_fk] ON [compliance].[is_incidents]
(
	[closed_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[is_incidents]') AND name = N'IX_is_incidents_company')
CREATE NONCLUSTERED INDEX [IX_is_incidents_company] ON [compliance].[is_incidents]
(
	[company_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[is_incidents]') AND name = N'IX_is_incidents_deadline')
CREATE NONCLUSTERED INDEX [IX_is_incidents_deadline] ON [compliance].[is_incidents]
(
	[notification_deadline] ASC
)
WHERE ([is_active]=(1) AND [notified_authorities]=(0))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[is_incidents]') AND name = N'IX_is_incidents_responsible_id_fk')
CREATE NONCLUSTERED INDEX [IX_is_incidents_responsible_id_fk] ON [compliance].[is_incidents]
(
	[responsible_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[is_incidents]') AND name = N'IX_is_incidents_severity')
CREATE NONCLUSTERED INDEX [IX_is_incidents_severity] ON [compliance].[is_incidents]
(
	[severity] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[is_incidents]') AND name = N'IX_is_incidents_status')
CREATE NONCLUSTERED INDEX [IX_is_incidents_status] ON [compliance].[is_incidents]
(
	[status] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__is_incidents__id__309AB83F]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[is_incidents] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__is_incide__sever__318EDC78]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[is_incidents] ADD  DEFAULT ('media') FOR [severity]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__is_incide__incid__337724EA]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[is_incidents] ADD  DEFAULT ('other') FOR [incident_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__is_incide__affec__355F6D5C]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[is_incidents] ADD  DEFAULT ((0)) FOR [affected_persons]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__is_incide__notif__36539195]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[is_incidents] ADD  DEFAULT ((0)) FOR [notified_authorities]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__is_incide__statu__3747B5CE]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[is_incidents] ADD  DEFAULT ('detectado') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__is_incide__prior__392FFE40]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[is_incidents] ADD  DEFAULT ((2)) FOR [priority]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__is_incide__is_ac__3B1846B2]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[is_incidents] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__is_incide__creat__3C0C6AEB]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[is_incidents] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__is_incide__modif__3D008F24]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[is_incidents] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_is_incidents_closed_by]') AND parent_object_id = OBJECT_ID(N'[compliance].[is_incidents]'))
ALTER TABLE [compliance].[is_incidents]  WITH CHECK ADD  CONSTRAINT [FK_is_incidents_closed_by] FOREIGN KEY([closed_by])
REFERENCES [dome_iam].[users] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_is_incidents_closed_by]') AND parent_object_id = OBJECT_ID(N'[compliance].[is_incidents]'))
ALTER TABLE [compliance].[is_incidents] CHECK CONSTRAINT [FK_is_incidents_closed_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_is_incidents_company_id]') AND parent_object_id = OBJECT_ID(N'[compliance].[is_incidents]'))
ALTER TABLE [compliance].[is_incidents]  WITH CHECK ADD  CONSTRAINT [FK_is_incidents_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_is_incidents_company_id]') AND parent_object_id = OBJECT_ID(N'[compliance].[is_incidents]'))
ALTER TABLE [compliance].[is_incidents] CHECK CONSTRAINT [FK_is_incidents_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_is_incidents_responsible_id]') AND parent_object_id = OBJECT_ID(N'[compliance].[is_incidents]'))
ALTER TABLE [compliance].[is_incidents]  WITH CHECK ADD  CONSTRAINT [FK_is_incidents_responsible_id] FOREIGN KEY([responsible_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_is_incidents_responsible_id]') AND parent_object_id = OBJECT_ID(N'[compliance].[is_incidents]'))
ALTER TABLE [compliance].[is_incidents] CHECK CONSTRAINT [FK_is_incidents_responsible_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK__is_incide__incid__346B4923]') AND parent_object_id = OBJECT_ID(N'[compliance].[is_incidents]'))
ALTER TABLE [compliance].[is_incidents]  WITH CHECK ADD CHECK  (([incident_type]='other' OR [incident_type]='supply_chain' OR [incident_type]='dos' OR [incident_type]='insider' OR [incident_type]='physical' OR [incident_type]='phishing' OR [incident_type]='malware' OR [incident_type]='unauthorized_access' OR [incident_type]='data_breach'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK__is_incide__prior__3A242279]') AND parent_object_id = OBJECT_ID(N'[compliance].[is_incidents]'))
ALTER TABLE [compliance].[is_incidents]  WITH CHECK ADD CHECK  (([priority]>=(1) AND [priority]<=(5)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK__is_incide__sever__328300B1]') AND parent_object_id = OBJECT_ID(N'[compliance].[is_incidents]'))
ALTER TABLE [compliance].[is_incidents]  WITH CHECK ADD CHECK  (([severity]='critica' OR [severity]='alta' OR [severity]='media' OR [severity]='baja'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK__is_incide__statu__383BDA07]') AND parent_object_id = OBJECT_ID(N'[compliance].[is_incidents]'))
ALTER TABLE [compliance].[is_incidents]  WITH CHECK ADD CHECK  (([status]='cerrado' OR [status]='notificado' OR [status]='investigando' OR [status]='contenido' OR [status]='detectado'))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[tr_is_incidents_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_is_incidents_audit] ON [compliance].[is_incidents]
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
        VALUES (''is_incidents'', ''compliance'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [compliance].[is_incidents] ENABLE TRIGGER [tr_is_incidents_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[TR_is_incidents_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [compliance].[TR_is_incidents_modified_at] ON [compliance].[is_incidents] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [compliance].[is_incidents] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [compliance].[is_incidents] ENABLE TRIGGER [TR_is_incidents_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[trg_audit_compliance_is_incidents]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_compliance_is_incidents] ON [compliance].[is_incidents]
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
                ''compliance.is_incidents'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [compliance].[is_incidents] ENABLE TRIGGER [trg_audit_compliance_is_incidents]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[trg_is_incidents_72h_deadline]'))
EXEC dbo.sp_executesql @statement = N'
    CREATE TRIGGER [compliance].[trg_is_incidents_72h_deadline]
    ON [compliance].[is_incidents]
    AFTER INSERT
    AS
    BEGIN
        SET NOCOUNT ON;
        UPDATE t
        SET notification_deadline = DATEADD(HOUR, 72, i.detected_at)
        FROM compliance.is_incidents t
        JOIN inserted i ON t.id = i.id
        WHERE t.notification_deadline IS NULL;
    END
    ' 
GO
ALTER TABLE [compliance].[is_incidents] ENABLE TRIGGER [trg_is_incidents_72h_deadline]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[is_policies]') AND type in (N'U'))
BEGIN
CREATE TABLE [compliance].[is_policies](
	[id] [uniqueidentifier] NOT NULL,
	[policy_code] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[title] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[version] [int] NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[category] [varchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[scope] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[approved_by] [uniqueidentifier] NULL,
	[approved_at] [datetime2](7) NULL,
	[review_date] [datetime2](7) NULL,
	[review_frequency_months] [int] NULL,
	[document_path] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NULL,
	[created_at] [datetime2](3) NOT NULL,
	[modified_at] [datetime2](7) NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[policy_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[is_policies]') AND name = N'IX_is_policies_approved_by_fk')
CREATE NONCLUSTERED INDEX [IX_is_policies_approved_by_fk] ON [compliance].[is_policies]
(
	[approved_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[is_policies]') AND name = N'IX_is_policies_review')
CREATE NONCLUSTERED INDEX [IX_is_policies_review] ON [compliance].[is_policies]
(
	[review_date] ASC
)
WHERE ([is_active]=(1) AND [status]='aprobada')
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[is_policies]') AND name = N'IX_is_policies_status')
CREATE NONCLUSTERED INDEX [IX_is_policies_status] ON [compliance].[is_policies]
(
	[status] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__is_policies__id__2434E15A]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[is_policies] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__is_polici__versi__25290593]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[is_policies] ADD  DEFAULT ((1)) FOR [version]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__is_polici__statu__261D29CC]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[is_policies] ADD  DEFAULT ('borrador') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__is_polici__categ__2805723E]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[is_policies] ADD  DEFAULT ('general') FOR [category]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__is_polici__revie__29EDBAB0]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[is_policies] ADD  DEFAULT ((12)) FOR [review_frequency_months]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__is_polici__is_ac__2AE1DEE9]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[is_policies] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__is_polici__creat__2BD60322]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[is_policies] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__is_polici__modif__2CCA275B]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[is_policies] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_is_policies_approved_by]') AND parent_object_id = OBJECT_ID(N'[compliance].[is_policies]'))
ALTER TABLE [compliance].[is_policies]  WITH CHECK ADD  CONSTRAINT [FK_is_policies_approved_by] FOREIGN KEY([approved_by])
REFERENCES [dome_iam].[users] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_is_policies_approved_by]') AND parent_object_id = OBJECT_ID(N'[compliance].[is_policies]'))
ALTER TABLE [compliance].[is_policies] CHECK CONSTRAINT [FK_is_policies_approved_by]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK__is_polici__categ__28F99677]') AND parent_object_id = OBJECT_ID(N'[compliance].[is_policies]'))
ALTER TABLE [compliance].[is_policies]  WITH CHECK ADD CHECK  (([category]='rrhh' OR [category]='fisico' OR [category]='criptografia' OR [category]='proveedores' OR [category]='continuidad' OR [category]='incidentes' OR [category]='datos' OR [category]='acceso' OR [category]='general'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK__is_polici__statu__27114E05]') AND parent_object_id = OBJECT_ID(N'[compliance].[is_policies]'))
ALTER TABLE [compliance].[is_policies]  WITH CHECK ADD CHECK  (([status]='obsoleta' OR [status]='aprobada' OR [status]='revision' OR [status]='borrador'))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[tr_is_policies_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_is_policies_audit] ON [compliance].[is_policies]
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
        VALUES (''is_policies'', ''compliance'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [compliance].[is_policies] ENABLE TRIGGER [tr_is_policies_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[TR_is_policies_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [compliance].[TR_is_policies_modified_at] ON [compliance].[is_policies] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [compliance].[is_policies] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [compliance].[is_policies] ENABLE TRIGGER [TR_is_policies_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[trg_audit_compliance_is_policies]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_compliance_is_policies] ON [compliance].[is_policies]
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
                ''compliance.is_policies'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [compliance].[is_policies] ENABLE TRIGGER [trg_audit_compliance_is_policies]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[is_training_plan]') AND type in (N'U'))
BEGIN
CREATE TABLE [compliance].[is_training_plan](
	[id] [uniqueidentifier] NOT NULL,
	[plan_code] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[title] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[target_audience] [varchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[frequency] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[mandatory] [bit] NULL,
	[content_topics] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NULL,
	[min_passing_score] [decimal](5, 2) NULL,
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
	[plan_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__is_training___id__6AC759D4]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[is_training_plan] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__is_traini__targe__6BBB7E0D]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[is_training_plan] ADD  DEFAULT ('all') FOR [target_audience]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__is_traini__frequ__6DA3C67F]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[is_training_plan] ADD  DEFAULT ('annual') FOR [frequency]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__is_traini__manda__6F8C0EF1]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[is_training_plan] ADD  DEFAULT ((1)) FOR [mandatory]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__is_traini__min_p__7080332A]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[is_training_plan] ADD  DEFAULT ((70.00)) FOR [min_passing_score]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__is_traini__is_ac__71745763]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[is_training_plan] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__is_traini__creat__72687B9C]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[is_training_plan] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__is_traini__modif__36201E19]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[is_training_plan] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK__is_traini__frequ__6E97EAB8]') AND parent_object_id = OBJECT_ID(N'[compliance].[is_training_plan]'))
ALTER TABLE [compliance].[is_training_plan]  WITH CHECK ADD CHECK  (([frequency]='on_change' OR [frequency]='annual' OR [frequency]='biannual' OR [frequency]='quarterly' OR [frequency]='onboarding'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK__is_traini__targe__6CAFA246]') AND parent_object_id = OBJECT_ID(N'[compliance].[is_training_plan]'))
ALTER TABLE [compliance].[is_training_plan]  WITH CHECK ADD CHECK  (([target_audience]='contractors' OR [target_audience]='new_hires' OR [target_audience]='production' OR [target_audience]='engineering' OR [target_audience]='it' OR [target_audience]='management' OR [target_audience]='all'))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[tr_is_training_plan_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_is_training_plan_audit] ON [compliance].[is_training_plan]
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
        VALUES (''is_training_plan'', ''compliance'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [compliance].[is_training_plan] ENABLE TRIGGER [tr_is_training_plan_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[TR_is_training_plan_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [compliance].[TR_is_training_plan_modified_at] ON [compliance].[is_training_plan] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [compliance].[is_training_plan] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [compliance].[is_training_plan] ENABLE TRIGGER [TR_is_training_plan_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[trg_audit_compliance_is_training_plan]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_compliance_is_training_plan] ON [compliance].[is_training_plan]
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
                ''compliance.is_training_plan'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [compliance].[is_training_plan] ENABLE TRIGGER [trg_audit_compliance_is_training_plan]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[it_health_log]') AND type in (N'U'))
BEGIN
CREATE TABLE [compliance].[it_health_log](
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[check_name] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[status] [varchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[detail] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[auto_fix] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NULL,
	[checked_at] [datetime2](3) NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [pk_it_health_log] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF, DATA_COMPRESSION = PAGE) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[it_health_log]') AND name = N'IX_compliance_it_health_log_created_at_part')
CREATE NONCLUSTERED INDEX [IX_compliance_it_health_log_created_at_part] ON [compliance].[it_health_log]
(
	[created_at] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PS_monthly_primary]([created_at])
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[it_health_log]') AND name = N'ix_ihl_status')
CREATE NONCLUSTERED INDEX [ix_ihl_status] ON [compliance].[it_health_log]
(
	[status] ASC,
	[checked_at] DESC
)
WHERE ([status] IN ('warning', 'critical'))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, FILLFACTOR = 90, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[it_health_log]') AND name = N'ix_ihl_time')
CREATE NONCLUSTERED INDEX [ix_ihl_time] ON [compliance].[it_health_log]
(
	[checked_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__it_health__check__3D3FBAEF]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[it_health_log] ADD  DEFAULT (sysdatetime()) FOR [checked_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__it_health__creat__2D7E5472]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[it_health_log] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__it_health__modif__1123A394]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[it_health_log] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[ck_ihl_status]') AND parent_object_id = OBJECT_ID(N'[compliance].[it_health_log]'))
ALTER TABLE [compliance].[it_health_log]  WITH CHECK ADD  CONSTRAINT [ck_ihl_status] CHECK  (([status]='critical' OR [status]='warning' OR [status]='info'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[ck_ihl_status]') AND parent_object_id = OBJECT_ID(N'[compliance].[it_health_log]'))
ALTER TABLE [compliance].[it_health_log] CHECK CONSTRAINT [ck_ihl_status]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[tr_it_health_log_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_it_health_log_audit] ON [compliance].[it_health_log]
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
        VALUES (''it_health_log'', ''compliance'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [compliance].[it_health_log] ENABLE TRIGGER [tr_it_health_log_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[TR_it_health_log_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [compliance].[TR_it_health_log_modified_at] ON [compliance].[it_health_log] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [compliance].[it_health_log] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [compliance].[it_health_log] ENABLE TRIGGER [TR_it_health_log_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[trg_audit_compliance_it_health_log]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_compliance_it_health_log] ON [compliance].[it_health_log]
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
                ''compliance.it_health_log'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [compliance].[it_health_log] ENABLE TRIGGER [trg_audit_compliance_it_health_log]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[key_management]') AND type in (N'U'))
BEGIN
CREATE TABLE [compliance].[key_management](
	[id] [uniqueidentifier] NOT NULL,
	[key_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[key_identifier] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[algorithm] [varchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[key_length_bits] [int] NULL,
	[created_date] [datetime2](7) NOT NULL,
	[expiry_date] [datetime2](7) NULL,
	[rotated_date] [datetime2](7) NULL,
	[rotated_by] [uniqueidentifier] NULL,
	[previous_key_id] [uniqueidentifier] NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[protection_method] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[backup_location] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[last_audit_date] [datetime2](7) NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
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
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[key_management]') AND name = N'IX_key_mgmt_expiry')
CREATE NONCLUSTERED INDEX [IX_key_mgmt_expiry] ON [compliance].[key_management]
(
	[expiry_date] ASC
)
WHERE ([is_active]=(1) AND [status]='active')
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[key_management]') AND name = N'IX_key_mgmt_type')
CREATE NONCLUSTERED INDEX [IX_key_mgmt_type] ON [compliance].[key_management]
(
	[key_type] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__key_manageme__id__5A90F20B]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[key_management] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__key_manag__statu__5C793A7D]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[key_management] ADD  DEFAULT ('active') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__key_manag__is_ac__5E6182EF]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[key_management] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__key_manag__creat__5F55A728]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[key_management] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__key_manag__modif__02A07A13]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[key_management] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK__key_manag__key_t__5B851644]') AND parent_object_id = OBJECT_ID(N'[compliance].[key_management]'))
ALTER TABLE [compliance].[key_management]  WITH CHECK ADD CHECK  (([key_type]='encryption_key' OR [key_type]='api_key' OR [key_type]='backup_key' OR [key_type]='tls_certificate' OR [key_type]='jwt_secret' OR [key_type]='tde_dek' OR [key_type]='tde_certificate'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK__key_manag__statu__5D6D5EB6]') AND parent_object_id = OBJECT_ID(N'[compliance].[key_management]'))
ALTER TABLE [compliance].[key_management]  WITH CHECK ADD CHECK  (([status]='compromised' OR [status]='revoked' OR [status]='expired' OR [status]='rotated' OR [status]='active'))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[tr_key_management_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_key_management_audit] ON [compliance].[key_management]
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
        VALUES (''key_management'', ''compliance'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [compliance].[key_management] ENABLE TRIGGER [tr_key_management_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[TR_key_management_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [compliance].[TR_key_management_modified_at] ON [compliance].[key_management] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [compliance].[key_management] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [compliance].[key_management] ENABLE TRIGGER [TR_key_management_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[trg_audit_compliance_key_management]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_compliance_key_management] ON [compliance].[key_management]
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
                ''compliance.key_management'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [compliance].[key_management] ENABLE TRIGGER [trg_audit_compliance_key_management]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[material_batches]') AND type in (N'U'))
BEGIN
CREATE TABLE [compliance].[material_batches](
	[batch_id] [bigint] IDENTITY(1,1) NOT NULL,
	[batch_code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[supplier_id] [uniqueidentifier] NOT NULL,
	[material_type] [varchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[batch_date] [date] NOT NULL,
	[quantity_kg] [decimal](12, 2) NOT NULL,
	[lot_number] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[traceability_code] [varchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[creation_date] [datetime2](7) NULL,
	[created_by] [varchar](128) COLLATE Modern_Spanish_CI_AS NULL,
	[last_modified] [datetime2](7) NULL,
	[modified_by] [varchar](128) COLLATE Modern_Spanish_CI_AS NULL,
	[material_type_id] [uniqueidentifier] NULL,
PRIMARY KEY CLUSTERED 
(
	[batch_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[traceability_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[batch_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[material_batches]') AND name = N'idx_batch_certificate_status')
CREATE NONCLUSTERED INDEX [idx_batch_certificate_status] ON [compliance].[material_batches]
(
	[supplier_id] ASC,
	[batch_date] ASC
)
INCLUDE([quantity_kg],[traceability_code]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[material_batches]') AND name = N'idx_material_batches_date')
CREATE NONCLUSTERED INDEX [idx_material_batches_date] ON [compliance].[material_batches]
(
	[batch_date] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[material_batches]') AND name = N'idx_material_batches_supplier')
CREATE NONCLUSTERED INDEX [idx_material_batches_supplier] ON [compliance].[material_batches]
(
	[supplier_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__material___creat__090D8080]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[material_batches] ADD  DEFAULT (getutcdate()) FOR [creation_date]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK__material___suppl__0A01A4B9]') AND parent_object_id = OBJECT_ID(N'[compliance].[material_batches]'))
ALTER TABLE [compliance].[material_batches]  WITH CHECK ADD FOREIGN KEY([supplier_id])
REFERENCES [master].[suppliers] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK_material_batches_material_type_valid]') AND parent_object_id = OBJECT_ID(N'[compliance].[material_batches]'))
ALTER TABLE [compliance].[material_batches]  WITH CHECK ADD  CONSTRAINT [CK_material_batches_material_type_valid] CHECK  (([material_type] IS NULL OR [material_type]='Steel Test'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK_material_batches_material_type_valid]') AND parent_object_id = OBJECT_ID(N'[compliance].[material_batches]'))
ALTER TABLE [compliance].[material_batches] CHECK CONSTRAINT [CK_material_batches_material_type_valid]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK_material_batches_quantity_kg_nonneg]') AND parent_object_id = OBJECT_ID(N'[compliance].[material_batches]'))
ALTER TABLE [compliance].[material_batches]  WITH CHECK ADD  CONSTRAINT [CK_material_batches_quantity_kg_nonneg] CHECK  (([quantity_kg] IS NULL OR [quantity_kg]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK_material_batches_quantity_kg_nonneg]') AND parent_object_id = OBJECT_ID(N'[compliance].[material_batches]'))
ALTER TABLE [compliance].[material_batches] CHECK CONSTRAINT [CK_material_batches_quantity_kg_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[TR_audit_material_batch_changes]'))
EXEC dbo.sp_executesql @statement = N'
CREATE TRIGGER [compliance].[TR_audit_material_batch_changes]
ON [compliance].[material_batches]
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON

    UPDATE compliance.material_batches
    SET last_modified = GETUTCDATE(),
        modified_by = SYSTEM_USER
    WHERE batch_id IN (SELECT batch_id FROM inserted)

    PRINT ''[âœ“] Audit trigger executed for material_batches''
END
' 
GO
ALTER TABLE [compliance].[material_batches] ENABLE TRIGGER [TR_audit_material_batch_changes]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[processing_activities]') AND type in (N'U'))
BEGIN
CREATE TABLE [compliance].[processing_activities](
	[id] [uniqueidentifier] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[activity_code] [varchar](40) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[activity_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[purpose] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[legal_basis] [varchar](40) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[legal_basis_detail] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[data_subject_cats] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[data_categories] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[special_categories] [bit] NOT NULL,
	[recipients] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[intl_transfers] [bit] NOT NULL,
	[intl_transfer_detail] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[retention_period] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[security_measures] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[controller_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[dpo_contact] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[review_date] [date] NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[approved_by] [uniqueidentifier] NULL,
	[approved_at] [datetime2](7) NULL,
	[is_demo_data] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [uniqueidentifier] NULL,
 CONSTRAINT [PK_rat] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_rat_code] UNIQUE NONCLUSTERED 
(
	[company_id] ASC,
	[activity_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[processing_activities]') AND name = N'IX_rat_company')
CREATE NONCLUSTERED INDEX [IX_rat_company] ON [compliance].[processing_activities]
(
	[company_id] ASC,
	[status] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF_rat_id]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[processing_activities] ADD  CONSTRAINT [DF_rat_id]  DEFAULT (newid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF_rat_special]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[processing_activities] ADD  CONSTRAINT [DF_rat_special]  DEFAULT ((0)) FOR [special_categories]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF_rat_intl]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[processing_activities] ADD  CONSTRAINT [DF_rat_intl]  DEFAULT ((0)) FOR [intl_transfers]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF_rat_status]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[processing_activities] ADD  CONSTRAINT [DF_rat_status]  DEFAULT ('draft') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF_rat_demo]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[processing_activities] ADD  CONSTRAINT [DF_rat_demo]  DEFAULT ((0)) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF_rat_created]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[processing_activities] ADD  CONSTRAINT [DF_rat_created]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK_rat_basis]') AND parent_object_id = OBJECT_ID(N'[compliance].[processing_activities]'))
ALTER TABLE [compliance].[processing_activities]  WITH CHECK ADD  CONSTRAINT [CK_rat_basis] CHECK  (([legal_basis]='interes_legitimo' OR [legal_basis]='interes_publico' OR [legal_basis]='interes_vital' OR [legal_basis]='obligacion_legal' OR [legal_basis]='contrato' OR [legal_basis]='consentimiento'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK_rat_basis]') AND parent_object_id = OBJECT_ID(N'[compliance].[processing_activities]'))
ALTER TABLE [compliance].[processing_activities] CHECK CONSTRAINT [CK_rat_basis]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK_rat_status]') AND parent_object_id = OBJECT_ID(N'[compliance].[processing_activities]'))
ALTER TABLE [compliance].[processing_activities]  WITH CHECK ADD  CONSTRAINT [CK_rat_status] CHECK  (([status]='closed' OR [status]='approved' OR [status]='draft'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK_rat_status]') AND parent_object_id = OBJECT_ID(N'[compliance].[processing_activities]'))
ALTER TABLE [compliance].[processing_activities] CHECK CONSTRAINT [CK_rat_status]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[trg_audit_compliance_processing_activities]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [compliance].[trg_audit_compliance_processing_activities] ON [compliance].[processing_activities]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''compliance.processing_activities'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [compliance].[processing_activities] ENABLE TRIGGER [trg_audit_compliance_processing_activities]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[processor_agreements]') AND type in (N'U'))
BEGIN
CREATE TABLE [compliance].[processor_agreements](
	[id] [uniqueidentifier] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[dpa_ref] [varchar](40) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[processor_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[processor_country] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[subject_matter] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[data_processed] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[processing_duration] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[subprocessors] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[guarantees] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[intl_transfer] [bit] NOT NULL,
	[transfer_safeguard] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[signed_date] [date] NULL,
	[expiry_date] [date] NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[approved_by] [uniqueidentifier] NULL,
	[approved_at] [datetime2](7) NULL,
	[is_demo_data] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [uniqueidentifier] NULL,
 CONSTRAINT [PK_dpa] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_dpa_ref] UNIQUE NONCLUSTERED 
(
	[company_id] ASC,
	[dpa_ref] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[processor_agreements]') AND name = N'IX_dpa_company')
CREATE NONCLUSTERED INDEX [IX_dpa_company] ON [compliance].[processor_agreements]
(
	[company_id] ASC,
	[status] ASC,
	[expiry_date] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF_dpa_id]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[processor_agreements] ADD  CONSTRAINT [DF_dpa_id]  DEFAULT (newid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF_dpa_intl]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[processor_agreements] ADD  CONSTRAINT [DF_dpa_intl]  DEFAULT ((0)) FOR [intl_transfer]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF_dpa_status]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[processor_agreements] ADD  CONSTRAINT [DF_dpa_status]  DEFAULT ('draft') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF_dpa_demo]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[processor_agreements] ADD  CONSTRAINT [DF_dpa_demo]  DEFAULT ((0)) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF_dpa_created]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[processor_agreements] ADD  CONSTRAINT [DF_dpa_created]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK_dpa_status]') AND parent_object_id = OBJECT_ID(N'[compliance].[processor_agreements]'))
ALTER TABLE [compliance].[processor_agreements]  WITH CHECK ADD  CONSTRAINT [CK_dpa_status] CHECK  (([status]='closed' OR [status]='approved' OR [status]='draft'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK_dpa_status]') AND parent_object_id = OBJECT_ID(N'[compliance].[processor_agreements]'))
ALTER TABLE [compliance].[processor_agreements] CHECK CONSTRAINT [CK_dpa_status]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[trg_audit_compliance_processor_agreements]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [compliance].[trg_audit_compliance_processor_agreements] ON [compliance].[processor_agreements]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''compliance.processor_agreements'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [compliance].[processor_agreements] ENABLE TRIGGER [trg_audit_compliance_processor_agreements]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[reach_rohs_declarations]') AND type in (N'U'))
BEGIN
CREATE TABLE [compliance].[reach_rohs_declarations](
	[id] [uniqueidentifier] NOT NULL,
	[declaration_code] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[supplier_id] [uniqueidentifier] NULL,
	[product_id] [uniqueidentifier] NULL,
	[raw_material_id] [uniqueidentifier] NULL,
	[declaration_type] [varchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[declaration_date] [datetime2](7) NOT NULL,
	[valid_until] [datetime2](7) NULL,
	[compliant] [bit] NULL,
	[svhc_present] [bit] NULL,
	[svhc_threshold_exceeded] [bit] NULL,
	[lead_free] [bit] NULL,
	[cadmium_free] [bit] NULL,
	[mercury_free] [bit] NULL,
	[hex_chromium_free] [bit] NULL,
	[pbb_free] [bit] NULL,
	[pbde_free] [bit] NULL,
	[declaration_file_path] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[sds_file_path] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NULL,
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
	[declaration_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[reach_rohs_declarations]') AND name = N'idx_FK_compliance_reach_rohs_declarations_company')
CREATE NONCLUSTERED INDEX [idx_FK_compliance_reach_rohs_declarations_company] ON [compliance].[reach_rohs_declarations]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[reach_rohs_declarations]') AND name = N'IX_reach_rohs_declarations_raw_material_id_fk')
CREATE NONCLUSTERED INDEX [IX_reach_rohs_declarations_raw_material_id_fk] ON [compliance].[reach_rohs_declarations]
(
	[raw_material_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[reach_rohs_declarations]') AND name = N'IX_reach_rohs_product')
CREATE NONCLUSTERED INDEX [IX_reach_rohs_product] ON [compliance].[reach_rohs_declarations]
(
	[product_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[reach_rohs_declarations]') AND name = N'IX_reach_rohs_supplier')
CREATE NONCLUSTERED INDEX [IX_reach_rohs_supplier] ON [compliance].[reach_rohs_declarations]
(
	[supplier_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[reach_rohs_declarations]') AND name = N'IX_reach_rohs_valid')
CREATE NONCLUSTERED INDEX [IX_reach_rohs_valid] ON [compliance].[reach_rohs_declarations]
(
	[valid_until] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__reach_rohs_d__id__58739F6F]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[reach_rohs_declarations] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__reach_roh__compl__5A5BE7E1]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[reach_rohs_declarations] ADD  DEFAULT ((1)) FOR [compliant]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__reach_roh__svhc___5B500C1A]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[reach_rohs_declarations] ADD  DEFAULT ((0)) FOR [svhc_present]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__reach_roh__svhc___5C443053]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[reach_rohs_declarations] ADD  DEFAULT ((0)) FOR [svhc_threshold_exceeded]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__reach_roh__lead___5D38548C]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[reach_rohs_declarations] ADD  DEFAULT ((1)) FOR [lead_free]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__reach_roh__cadmi__5E2C78C5]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[reach_rohs_declarations] ADD  DEFAULT ((1)) FOR [cadmium_free]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__reach_roh__mercu__5F209CFE]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[reach_rohs_declarations] ADD  DEFAULT ((1)) FOR [mercury_free]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__reach_roh__hex_c__6014C137]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[reach_rohs_declarations] ADD  DEFAULT ((1)) FOR [hex_chromium_free]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__reach_roh__pbb_f__6108E570]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[reach_rohs_declarations] ADD  DEFAULT ((1)) FOR [pbb_free]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__reach_roh__pbde___61FD09A9]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[reach_rohs_declarations] ADD  DEFAULT ((1)) FOR [pbde_free]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__reach_roh__is_ac__62F12DE2]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[reach_rohs_declarations] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__reach_roh__creat__63E5521B]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[reach_rohs_declarations] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__reach_roh__modif__7822EBA0]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[reach_rohs_declarations] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_compliance_reach_rohs_declarations_company]') AND parent_object_id = OBJECT_ID(N'[compliance].[reach_rohs_declarations]'))
ALTER TABLE [compliance].[reach_rohs_declarations]  WITH CHECK ADD  CONSTRAINT [FK_compliance_reach_rohs_declarations_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_compliance_reach_rohs_declarations_company]') AND parent_object_id = OBJECT_ID(N'[compliance].[reach_rohs_declarations]'))
ALTER TABLE [compliance].[reach_rohs_declarations] CHECK CONSTRAINT [FK_compliance_reach_rohs_declarations_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_reach_rohs_declarations_product_id]') AND parent_object_id = OBJECT_ID(N'[compliance].[reach_rohs_declarations]'))
ALTER TABLE [compliance].[reach_rohs_declarations]  WITH CHECK ADD  CONSTRAINT [FK_reach_rohs_declarations_product_id] FOREIGN KEY([product_id])
REFERENCES [engineering].[products] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_reach_rohs_declarations_product_id]') AND parent_object_id = OBJECT_ID(N'[compliance].[reach_rohs_declarations]'))
ALTER TABLE [compliance].[reach_rohs_declarations] CHECK CONSTRAINT [FK_reach_rohs_declarations_product_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_reach_rohs_declarations_raw_material_id]') AND parent_object_id = OBJECT_ID(N'[compliance].[reach_rohs_declarations]'))
ALTER TABLE [compliance].[reach_rohs_declarations]  WITH CHECK ADD  CONSTRAINT [FK_reach_rohs_declarations_raw_material_id] FOREIGN KEY([raw_material_id])
REFERENCES [engineering].[raw_materials] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_reach_rohs_declarations_raw_material_id]') AND parent_object_id = OBJECT_ID(N'[compliance].[reach_rohs_declarations]'))
ALTER TABLE [compliance].[reach_rohs_declarations] CHECK CONSTRAINT [FK_reach_rohs_declarations_raw_material_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_reach_rohs_declarations_supplier_id_to_suppliers]') AND parent_object_id = OBJECT_ID(N'[compliance].[reach_rohs_declarations]'))
ALTER TABLE [compliance].[reach_rohs_declarations]  WITH CHECK ADD  CONSTRAINT [FK_reach_rohs_declarations_supplier_id_to_suppliers] FOREIGN KEY([supplier_id])
REFERENCES [master].[suppliers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_reach_rohs_declarations_supplier_id_to_suppliers]') AND parent_object_id = OBJECT_ID(N'[compliance].[reach_rohs_declarations]'))
ALTER TABLE [compliance].[reach_rohs_declarations] CHECK CONSTRAINT [FK_reach_rohs_declarations_supplier_id_to_suppliers]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK__reach_roh__decla__5967C3A8]') AND parent_object_id = OBJECT_ID(N'[compliance].[reach_rohs_declarations]'))
ALTER TABLE [compliance].[reach_rohs_declarations]  WITH CHECK ADD CHECK  (([declaration_type]='both' OR [declaration_type]='rohs' OR [declaration_type]='reach'))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[tr_reach_rohs_declarations_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_reach_rohs_declarations_audit] ON [compliance].[reach_rohs_declarations]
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
        VALUES (''reach_rohs_declarations'', ''compliance'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [compliance].[reach_rohs_declarations] ENABLE TRIGGER [tr_reach_rohs_declarations_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[TR_reach_rohs_declarations_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [compliance].[TR_reach_rohs_declarations_modified_at] ON [compliance].[reach_rohs_declarations] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [compliance].[reach_rohs_declarations] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [compliance].[reach_rohs_declarations] ENABLE TRIGGER [TR_reach_rohs_declarations_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[trg_audit_compliance_reach_rohs_declarations]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_compliance_reach_rohs_declarations] ON [compliance].[reach_rohs_declarations]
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
                ''compliance.reach_rohs_declarations'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [compliance].[reach_rohs_declarations] ENABLE TRIGGER [trg_audit_compliance_reach_rohs_declarations]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[restricted_substances]') AND type in (N'U'))
BEGIN
CREATE TABLE [compliance].[restricted_substances](
	[id] [uniqueidentifier] NOT NULL,
	[cas_number] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[substance_name] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[regulation] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[category] [varchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[threshold_ppm] [decimal](10, 2) NULL,
	[threshold_weight_pct] [decimal](8, 4) NULL,
	[added_date] [datetime2](7) NULL,
	[sunset_date] [datetime2](7) NULL,
	[authorization_required] [bit] NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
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
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[restricted_substances]') AND name = N'IX_restricted_cas')
CREATE NONCLUSTERED INDEX [IX_restricted_cas] ON [compliance].[restricted_substances]
(
	[cas_number] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[restricted_substances]') AND name = N'IX_restricted_reg')
CREATE NONCLUSTERED INDEX [IX_restricted_reg] ON [compliance].[restricted_substances]
(
	[regulation] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__restricted_s__id__66C1BEC6]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[restricted_substances] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__restricte__autho__699E2B71]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[restricted_substances] ADD  DEFAULT ((0)) FOR [authorization_required]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__restricte__is_ac__6A924FAA]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[restricted_substances] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__restricte__creat__6B8673E3]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[restricted_substances] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__restricte__modif__2BA28FA6]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[restricted_substances] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK__restricte__categ__68AA0738]') AND parent_object_id = OBJECT_ID(N'[compliance].[restricted_substances]'))
ALTER TABLE [compliance].[restricted_substances]  WITH CHECK ADD CHECK  (([category]='other' OR [category]='persistent_organic' OR [category]='endocrine_disruptor' OR [category]='carcinogen' OR [category]='solvent' OR [category]='phthalate' OR [category]='flame_retardant' OR [category]='heavy_metal' OR [category]=NULL))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK__restricte__regul__67B5E2FF]') AND parent_object_id = OBJECT_ID(N'[compliance].[restricted_substances]'))
ALTER TABLE [compliance].[restricted_substances]  WITH CHECK ADD CHECK  (([regulation]='california_prop65' OR [regulation]='imds' OR [regulation]='gadsl' OR [regulation]='rohs' OR [regulation]='reach_annex_xvii' OR [regulation]='reach_annex_xiv' OR [regulation]='reach_svhc'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK_restricted_substances_threshold_weight_pct_pct]') AND parent_object_id = OBJECT_ID(N'[compliance].[restricted_substances]'))
ALTER TABLE [compliance].[restricted_substances]  WITH CHECK ADD  CONSTRAINT [CK_restricted_substances_threshold_weight_pct_pct] CHECK  (([threshold_weight_pct] IS NULL OR [threshold_weight_pct]>=(0) AND [threshold_weight_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK_restricted_substances_threshold_weight_pct_pct]') AND parent_object_id = OBJECT_ID(N'[compliance].[restricted_substances]'))
ALTER TABLE [compliance].[restricted_substances] CHECK CONSTRAINT [CK_restricted_substances_threshold_weight_pct_pct]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[tr_restricted_substances_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_restricted_substances_audit] ON [compliance].[restricted_substances]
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
        VALUES (''restricted_substances'', ''compliance'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [compliance].[restricted_substances] ENABLE TRIGGER [tr_restricted_substances_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[TR_restricted_substances_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [compliance].[TR_restricted_substances_modified_at] ON [compliance].[restricted_substances] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [compliance].[restricted_substances] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [compliance].[restricted_substances] ENABLE TRIGGER [TR_restricted_substances_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[trg_audit_compliance_restricted_substances]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_compliance_restricted_substances] ON [compliance].[restricted_substances]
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
                ''compliance.restricted_substances'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [compliance].[restricted_substances] ENABLE TRIGGER [trg_audit_compliance_restricted_substances]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[rls_audit_log]') AND type in (N'U'))
BEGIN
CREATE TABLE [compliance].[rls_audit_log](
	[log_id] [bigint] IDENTITY(1,1) NOT NULL,
	[event_type] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[table_name] [nvarchar](128) COLLATE Modern_Spanish_CI_AS NULL,
	[user_id] [nvarchar](128) COLLATE Modern_Spanish_CI_AS NULL,
	[record_count] [int] NULL,
	[blocked_count] [int] NULL,
	[allowed_count] [int] NULL,
	[reason] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[event_date] [datetime] NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NULL,
PRIMARY KEY CLUSTERED 
(
	[log_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[rls_audit_log]') AND name = N'idx_rls_audit_user')
CREATE NONCLUSTERED INDEX [idx_rls_audit_user] ON [compliance].[rls_audit_log]
(
	[user_id] ASC,
	[event_date] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[rls_audit_log]') AND name = N'IX_rls_audit_log_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_rls_audit_log_company_id_fk] ON [compliance].[rls_audit_log]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__rls_audit__event__15FC9BF3]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[rls_audit_log] ADD  DEFAULT (getdate()) FOR [event_date]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__rls_audit__creat__08C367BD]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[rls_audit_log] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__rls_audit__modif__09B78BF6]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[rls_audit_log] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_rls_audit_log_company_id]') AND parent_object_id = OBJECT_ID(N'[compliance].[rls_audit_log]'))
ALTER TABLE [compliance].[rls_audit_log]  WITH CHECK ADD  CONSTRAINT [FK_rls_audit_log_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_rls_audit_log_company_id]') AND parent_object_id = OBJECT_ID(N'[compliance].[rls_audit_log]'))
ALTER TABLE [compliance].[rls_audit_log] CHECK CONSTRAINT [FK_rls_audit_log_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK_rls_audit_log_allowed_count_nonneg]') AND parent_object_id = OBJECT_ID(N'[compliance].[rls_audit_log]'))
ALTER TABLE [compliance].[rls_audit_log]  WITH CHECK ADD  CONSTRAINT [CK_rls_audit_log_allowed_count_nonneg] CHECK  (([allowed_count] IS NULL OR [allowed_count]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK_rls_audit_log_allowed_count_nonneg]') AND parent_object_id = OBJECT_ID(N'[compliance].[rls_audit_log]'))
ALTER TABLE [compliance].[rls_audit_log] CHECK CONSTRAINT [CK_rls_audit_log_allowed_count_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK_rls_audit_log_blocked_count_nonneg]') AND parent_object_id = OBJECT_ID(N'[compliance].[rls_audit_log]'))
ALTER TABLE [compliance].[rls_audit_log]  WITH CHECK ADD  CONSTRAINT [CK_rls_audit_log_blocked_count_nonneg] CHECK  (([blocked_count] IS NULL OR [blocked_count]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK_rls_audit_log_blocked_count_nonneg]') AND parent_object_id = OBJECT_ID(N'[compliance].[rls_audit_log]'))
ALTER TABLE [compliance].[rls_audit_log] CHECK CONSTRAINT [CK_rls_audit_log_blocked_count_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK_rls_audit_log_record_count_nonneg]') AND parent_object_id = OBJECT_ID(N'[compliance].[rls_audit_log]'))
ALTER TABLE [compliance].[rls_audit_log]  WITH CHECK ADD  CONSTRAINT [CK_rls_audit_log_record_count_nonneg] CHECK  (([record_count] IS NULL OR [record_count]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK_rls_audit_log_record_count_nonneg]') AND parent_object_id = OBJECT_ID(N'[compliance].[rls_audit_log]'))
ALTER TABLE [compliance].[rls_audit_log] CHECK CONSTRAINT [CK_rls_audit_log_record_count_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[tr_rls_audit_log_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_rls_audit_log_audit] ON [compliance].[rls_audit_log]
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
        VALUES (''rls_audit_log'', ''compliance'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [compliance].[rls_audit_log] ENABLE TRIGGER [tr_rls_audit_log_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[TR_rls_audit_log_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [compliance].[TR_rls_audit_log_modified_at] ON [compliance].[rls_audit_log] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [compliance].[rls_audit_log] t
        INNER JOIN inserted i ON i.[log_id] = t.[log_id];
    END
END' 
GO
ALTER TABLE [compliance].[rls_audit_log] ENABLE TRIGGER [TR_rls_audit_log_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[trg_audit_compliance_rls_audit_log]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_compliance_rls_audit_log] ON [compliance].[rls_audit_log]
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
                ''compliance.rls_audit_log'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [compliance].[rls_audit_log] ENABLE TRIGGER [trg_audit_compliance_rls_audit_log]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[rls_policies]') AND type in (N'U'))
BEGIN
CREATE TABLE [compliance].[rls_policies](
	[policy_id] [int] IDENTITY(1,1) NOT NULL,
	[table_name] [nvarchar](128) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[policy_name] [nvarchar](128) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[filter_predicate] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[enforcement_type] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[enabled] [bit] NULL,
	[created_date] [datetime] NULL,
	[created_by] [nvarchar](128) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[enforcement_type_id] [uniqueidentifier] NULL,
PRIMARY KEY CLUSTERED 
(
	[policy_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[table_name] ASC,
	[policy_name] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__rls_polic__enfor__0E5B7A2B]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[rls_policies] ADD  DEFAULT ('ALL') FOR [enforcement_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__rls_polic__enabl__0F4F9E64]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[rls_policies] ADD  DEFAULT ((1)) FOR [enabled]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__rls_polic__creat__1043C29D]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[rls_policies] ADD  DEFAULT (getdate()) FOR [created_date]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__rls_polic__creat__5CE4E57F]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[rls_policies] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__rls_polic__modif__5DD909B8]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[rls_policies] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK_rls_policies_enforcement_type_valid]') AND parent_object_id = OBJECT_ID(N'[compliance].[rls_policies]'))
ALTER TABLE [compliance].[rls_policies]  WITH CHECK ADD  CONSTRAINT [CK_rls_policies_enforcement_type_valid] CHECK  (([enforcement_type] IS NULL OR [enforcement_type]='ALL'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK_rls_policies_enforcement_type_valid]') AND parent_object_id = OBJECT_ID(N'[compliance].[rls_policies]'))
ALTER TABLE [compliance].[rls_policies] CHECK CONSTRAINT [CK_rls_policies_enforcement_type_valid]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[tr_rls_policies_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_rls_policies_audit] ON [compliance].[rls_policies]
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
        VALUES (''rls_policies'', ''compliance'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [compliance].[rls_policies] ENABLE TRIGGER [tr_rls_policies_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[TR_rls_policies_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [compliance].[TR_rls_policies_modified_at] ON [compliance].[rls_policies] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [compliance].[rls_policies] t
        INNER JOIN inserted i ON i.[policy_id] = t.[policy_id];
    END
END' 
GO
ALTER TABLE [compliance].[rls_policies] ENABLE TRIGGER [TR_rls_policies_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[trg_audit_compliance_rls_policies]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_compliance_rls_policies] ON [compliance].[rls_policies]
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
                ''compliance.rls_policies'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [compliance].[rls_policies] ENABLE TRIGGER [trg_audit_compliance_rls_policies]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[rls_session_context]') AND type in (N'U'))
BEGIN
CREATE TABLE [compliance].[rls_session_context](
	[context_id] [int] IDENTITY(1,1) NOT NULL,
	[session_id] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[user_id] [nvarchar](128) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[access_level] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[set_date] [datetime] NULL,
	[expired_date] [datetime] NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NULL,
	[department_id] [uniqueidentifier] NULL,
PRIMARY KEY CLUSTERED 
(
	[context_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[rls_session_context]') AND name = N'idx_session_id')
CREATE NONCLUSTERED INDEX [idx_session_id] ON [compliance].[rls_session_context]
(
	[session_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[rls_session_context]') AND name = N'IX_rls_session_context_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_rls_session_context_company_id_fk] ON [compliance].[rls_session_context]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[rls_session_context]') AND name = N'IX_rls_session_context_department_id_fk')
CREATE NONCLUSTERED INDEX [IX_rls_session_context_department_id_fk] ON [compliance].[rls_session_context]
(
	[department_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__rls_sessi__set_d__13202F48]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[rls_session_context] ADD  DEFAULT (getdate()) FOR [set_date]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__rls_sessi__creat__788CFFF4]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[rls_session_context] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__rls_sessi__modif__7981242D]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[rls_session_context] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_rls_session_context_company_id]') AND parent_object_id = OBJECT_ID(N'[compliance].[rls_session_context]'))
ALTER TABLE [compliance].[rls_session_context]  WITH CHECK ADD  CONSTRAINT [FK_rls_session_context_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_rls_session_context_company_id]') AND parent_object_id = OBJECT_ID(N'[compliance].[rls_session_context]'))
ALTER TABLE [compliance].[rls_session_context] CHECK CONSTRAINT [FK_rls_session_context_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_rls_session_context_department_id]') AND parent_object_id = OBJECT_ID(N'[compliance].[rls_session_context]'))
ALTER TABLE [compliance].[rls_session_context]  WITH CHECK ADD  CONSTRAINT [FK_rls_session_context_department_id] FOREIGN KEY([department_id])
REFERENCES [box00_adn].[departments] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_rls_session_context_department_id]') AND parent_object_id = OBJECT_ID(N'[compliance].[rls_session_context]'))
ALTER TABLE [compliance].[rls_session_context] CHECK CONSTRAINT [FK_rls_session_context_department_id]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[tr_rls_session_context_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_rls_session_context_audit] ON [compliance].[rls_session_context]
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
        VALUES (''rls_session_context'', ''compliance'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [compliance].[rls_session_context] ENABLE TRIGGER [tr_rls_session_context_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[TR_rls_session_context_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [compliance].[TR_rls_session_context_modified_at] ON [compliance].[rls_session_context] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [compliance].[rls_session_context] t
        INNER JOIN inserted i ON i.[context_id] = t.[context_id];
    END
END' 
GO
ALTER TABLE [compliance].[rls_session_context] ENABLE TRIGGER [TR_rls_session_context_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[trg_audit_compliance_rls_session_context]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_compliance_rls_session_context] ON [compliance].[rls_session_context]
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
                ''compliance.rls_session_context'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [compliance].[rls_session_context] ENABLE TRIGGER [trg_audit_compliance_rls_session_context]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[standards]') AND type in (N'U'))
BEGIN
CREATE TABLE [compliance].[standards](
	[id] [uniqueidentifier] NOT NULL,
	[standard_code] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[standard_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[version] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[issuing_body] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[scope] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[audit_frequency_months] [int] NULL,
	[last_certification_date] [date] NULL,
	[next_certification_date] [date] NULL,
	[certification_body] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[certificate_number] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[certificate_file_path] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [pk_standards] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_std_code] UNIQUE NONCLUSTERED 
(
	[standard_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__standards__id__076CEECC]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[standards] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__standards__statu__08611305]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[standards] ADD  DEFAULT ('activo') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__standards__is_ac__0955373E]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[standards] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__standards__creat__0A495B77]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[standards] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__standards__modif__4048A6D1]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[standards] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[ck_std_status]') AND parent_object_id = OBJECT_ID(N'[compliance].[standards]'))
ALTER TABLE [compliance].[standards]  WITH CHECK ADD  CONSTRAINT [ck_std_status] CHECK  (([status]='suspendido' OR [status]='expirado' OR [status]='en_renovacion' OR [status]='activo'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[ck_std_status]') AND parent_object_id = OBJECT_ID(N'[compliance].[standards]'))
ALTER TABLE [compliance].[standards] CHECK CONSTRAINT [ck_std_status]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[tr_standards_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_standards_audit] ON [compliance].[standards]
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
        VALUES (''standards'', ''compliance'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [compliance].[standards] ENABLE TRIGGER [tr_standards_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[TR_standards_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [compliance].[TR_standards_modified_at] ON [compliance].[standards] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [compliance].[standards] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [compliance].[standards] ENABLE TRIGGER [TR_standards_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[trg_audit_compliance_standards]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_compliance_standards] ON [compliance].[standards]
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
                ''compliance.standards'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [compliance].[standards] ENABLE TRIGGER [trg_audit_compliance_standards]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[supplier_certs_3_1]') AND type in (N'U'))
BEGIN
CREATE TABLE [compliance].[supplier_certs_3_1](
	[cert_id] [bigint] IDENTITY(1,1) NOT NULL,
	[batch_id] [bigint] NOT NULL,
	[supplier_id] [uniqueidentifier] NOT NULL,
	[material_spec_id] [int] NULL,
	[certificate_number] [varchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[cert_date] [date] NOT NULL,
	[cert_expiry] [date] NULL,
	[cert_type] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[chemical_analysis] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[mechanical_properties] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[test_method] [varchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[lab_name] [varchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[certificate_pdf] [varbinary](max) NULL,
	[certificate_pdf_filename] [varchar](255) COLLATE Modern_Spanish_CI_AS NULL,
	[validation_status] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[reviewed_by] [varchar](128) COLLATE Modern_Spanish_CI_AS NULL,
	[review_date] [datetime2](7) NULL,
	[creation_date] [datetime2](7) NULL,
	[cert_type_id] [uniqueidentifier] NULL,
PRIMARY KEY CLUSTERED 
(
	[cert_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[certificate_number] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[supplier_certs_3_1]') AND name = N'idx_supplier_certs_batch')
CREATE NONCLUSTERED INDEX [idx_supplier_certs_batch] ON [compliance].[supplier_certs_3_1]
(
	[batch_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[supplier_certs_3_1]') AND name = N'idx_supplier_certs_expiry')
CREATE NONCLUSTERED INDEX [idx_supplier_certs_expiry] ON [compliance].[supplier_certs_3_1]
(
	[cert_expiry] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[supplier_certs_3_1]') AND name = N'idx_supplier_certs_status')
CREATE NONCLUSTERED INDEX [idx_supplier_certs_status] ON [compliance].[supplier_certs_3_1]
(
	[validation_status] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[supplier_certs_3_1]') AND name = N'idx_supplier_certs_supplier')
CREATE NONCLUSTERED INDEX [idx_supplier_certs_supplier] ON [compliance].[supplier_certs_3_1]
(
	[supplier_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[supplier_certs_3_1]') AND name = N'IX_supplier_certs_3_1_material_spec_id_fk')
CREATE NONCLUSTERED INDEX [IX_supplier_certs_3_1_material_spec_id_fk] ON [compliance].[supplier_certs_3_1]
(
	[material_spec_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__supplier___creat__0DD2359D]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[supplier_certs_3_1] ADD  DEFAULT (getutcdate()) FOR [creation_date]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK__supplier___batch__0EC659D6]') AND parent_object_id = OBJECT_ID(N'[compliance].[supplier_certs_3_1]'))
ALTER TABLE [compliance].[supplier_certs_3_1]  WITH CHECK ADD FOREIGN KEY([batch_id])
REFERENCES [compliance].[material_batches] ([batch_id])
ON DELETE CASCADE
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK__supplier___mater__10AEA248]') AND parent_object_id = OBJECT_ID(N'[compliance].[supplier_certs_3_1]'))
ALTER TABLE [compliance].[supplier_certs_3_1]  WITH CHECK ADD FOREIGN KEY([material_spec_id])
REFERENCES [master].[material_specifications] ([spec_id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK__supplier___suppl__0FBA7E0F]') AND parent_object_id = OBJECT_ID(N'[compliance].[supplier_certs_3_1]'))
ALTER TABLE [compliance].[supplier_certs_3_1]  WITH CHECK ADD FOREIGN KEY([supplier_id])
REFERENCES [master].[suppliers] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK_supplier_certs_3_1_cert_type_valid]') AND parent_object_id = OBJECT_ID(N'[compliance].[supplier_certs_3_1]'))
ALTER TABLE [compliance].[supplier_certs_3_1]  WITH CHECK ADD  CONSTRAINT [CK_supplier_certs_3_1_cert_type_valid] CHECK  (([cert_type] IS NULL OR [cert_type]='3.1'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK_supplier_certs_3_1_cert_type_valid]') AND parent_object_id = OBJECT_ID(N'[compliance].[supplier_certs_3_1]'))
ALTER TABLE [compliance].[supplier_certs_3_1] CHECK CONSTRAINT [CK_supplier_certs_3_1_cert_type_valid]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[supplier_is_assessments]') AND type in (N'U'))
BEGIN
CREATE TABLE [compliance].[supplier_is_assessments](
	[id] [uniqueidentifier] NOT NULL,
	[supplier_id] [uniqueidentifier] NOT NULL,
	[assessment_code] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[assessment_date] [datetime2](7) NOT NULL,
	[assessor_id] [uniqueidentifier] NULL,
	[tisax_scope_id] [varchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[tisax_label] [varchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[overall_score] [decimal](5, 2) NULL,
	[overall_result] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[has_iso27001] [bit] NULL,
	[has_tisax] [bit] NULL,
	[has_nda] [bit] NULL,
	[nda_expiry_date] [datetime2](7) NULL,
	[data_access_level] [varchar](5) COLLATE Modern_Spanish_CI_AS NULL,
	[risk_level] [varchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[corrective_actions] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NULL,
	[next_assessment_date] [datetime2](7) NULL,
	[notes] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NULL,
	[is_active] [bit] NULL,
	[created_at] [datetime2](3) NOT NULL,
	[modified_at] [datetime2](7) NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[assessment_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[supplier_is_assessments]') AND name = N'idx_FK_compliance_supplier_is_assessments_company')
CREATE NONCLUSTERED INDEX [idx_FK_compliance_supplier_is_assessments_company] ON [compliance].[supplier_is_assessments]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[supplier_is_assessments]') AND name = N'IX_supplier_is_assessments_assessor_id_fk')
CREATE NONCLUSTERED INDEX [IX_supplier_is_assessments_assessor_id_fk] ON [compliance].[supplier_is_assessments]
(
	[assessor_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[supplier_is_assessments]') AND name = N'IX_supplier_is_next')
CREATE NONCLUSTERED INDEX [IX_supplier_is_next] ON [compliance].[supplier_is_assessments]
(
	[next_assessment_date] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[supplier_is_assessments]') AND name = N'IX_supplier_is_result')
CREATE NONCLUSTERED INDEX [IX_supplier_is_result] ON [compliance].[supplier_is_assessments]
(
	[overall_result] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[supplier_is_assessments]') AND name = N'IX_supplier_is_supplier')
CREATE NONCLUSTERED INDEX [IX_supplier_is_supplier] ON [compliance].[supplier_is_assessments]
(
	[supplier_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__supplier_is___id__76390C80]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[supplier_is_assessments] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__supplier___overa__782154F2]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[supplier_is_assessments] ADD  DEFAULT ('pendiente') FOR [overall_result]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__supplier___has_i__7A099D64]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[supplier_is_assessments] ADD  DEFAULT ((0)) FOR [has_iso27001]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__supplier___has_t__7AFDC19D]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[supplier_is_assessments] ADD  DEFAULT ((0)) FOR [has_tisax]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__supplier___has_n__7BF1E5D6]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[supplier_is_assessments] ADD  DEFAULT ((0)) FOR [has_nda]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__supplier___data___7CE60A0F]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[supplier_is_assessments] ADD  DEFAULT ('C1') FOR [data_access_level]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__supplier___risk___7ECE5281]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[supplier_is_assessments] ADD  DEFAULT ('medio') FOR [risk_level]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__supplier___is_ac__00B69AF3]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[supplier_is_assessments] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__supplier___creat__01AABF2C]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[supplier_is_assessments] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__supplier___modif__029EE365]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[supplier_is_assessments] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_compliance_supplier_is_assessments_company]') AND parent_object_id = OBJECT_ID(N'[compliance].[supplier_is_assessments]'))
ALTER TABLE [compliance].[supplier_is_assessments]  WITH CHECK ADD  CONSTRAINT [FK_compliance_supplier_is_assessments_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_compliance_supplier_is_assessments_company]') AND parent_object_id = OBJECT_ID(N'[compliance].[supplier_is_assessments]'))
ALTER TABLE [compliance].[supplier_is_assessments] CHECK CONSTRAINT [FK_compliance_supplier_is_assessments_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_supplier_is_assessments_assessor_id]') AND parent_object_id = OBJECT_ID(N'[compliance].[supplier_is_assessments]'))
ALTER TABLE [compliance].[supplier_is_assessments]  WITH CHECK ADD  CONSTRAINT [FK_supplier_is_assessments_assessor_id] FOREIGN KEY([assessor_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_supplier_is_assessments_assessor_id]') AND parent_object_id = OBJECT_ID(N'[compliance].[supplier_is_assessments]'))
ALTER TABLE [compliance].[supplier_is_assessments] CHECK CONSTRAINT [FK_supplier_is_assessments_assessor_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_supplier_is_assessments_supplier_id_to_suppliers]') AND parent_object_id = OBJECT_ID(N'[compliance].[supplier_is_assessments]'))
ALTER TABLE [compliance].[supplier_is_assessments]  WITH CHECK ADD  CONSTRAINT [FK_supplier_is_assessments_supplier_id_to_suppliers] FOREIGN KEY([supplier_id])
REFERENCES [master].[suppliers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_supplier_is_assessments_supplier_id_to_suppliers]') AND parent_object_id = OBJECT_ID(N'[compliance].[supplier_is_assessments]'))
ALTER TABLE [compliance].[supplier_is_assessments] CHECK CONSTRAINT [FK_supplier_is_assessments_supplier_id_to_suppliers]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK__supplier___data___7DDA2E48]') AND parent_object_id = OBJECT_ID(N'[compliance].[supplier_is_assessments]'))
ALTER TABLE [compliance].[supplier_is_assessments]  WITH CHECK ADD CHECK  (([data_access_level]='C4' OR [data_access_level]='C3' OR [data_access_level]='C2' OR [data_access_level]='C1'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK__supplier___overa__7915792B]') AND parent_object_id = OBJECT_ID(N'[compliance].[supplier_is_assessments]'))
ALTER TABLE [compliance].[supplier_is_assessments]  WITH CHECK ADD CHECK  (([overall_result]='exento' OR [overall_result]='no_conforme' OR [overall_result]='conforme_observaciones' OR [overall_result]='conforme' OR [overall_result]='pendiente'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK__supplier___risk___7FC276BA]') AND parent_object_id = OBJECT_ID(N'[compliance].[supplier_is_assessments]'))
ALTER TABLE [compliance].[supplier_is_assessments]  WITH CHECK ADD CHECK  (([risk_level]='critico' OR [risk_level]='alto' OR [risk_level]='medio' OR [risk_level]='bajo'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK__supplier___tisax__772D30B9]') AND parent_object_id = OBJECT_ID(N'[compliance].[supplier_is_assessments]'))
ALTER TABLE [compliance].[supplier_is_assessments]  WITH CHECK ADD CHECK  (([tisax_label]='very_high' OR [tisax_label]='high' OR [tisax_label]='standard' OR [tisax_label]=NULL))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[tr_supplier_is_assessments_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_supplier_is_assessments_audit] ON [compliance].[supplier_is_assessments]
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
        VALUES (''supplier_is_assessments'', ''compliance'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [compliance].[supplier_is_assessments] ENABLE TRIGGER [tr_supplier_is_assessments_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[TR_supplier_is_assessments_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [compliance].[TR_supplier_is_assessments_modified_at] ON [compliance].[supplier_is_assessments] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [compliance].[supplier_is_assessments] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [compliance].[supplier_is_assessments] ENABLE TRIGGER [TR_supplier_is_assessments_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[trg_audit_compliance_supplier_is_assessments]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_compliance_supplier_is_assessments] ON [compliance].[supplier_is_assessments]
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
                ''compliance.supplier_is_assessments'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [compliance].[supplier_is_assessments] ENABLE TRIGGER [trg_audit_compliance_supplier_is_assessments]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[supplier_is_checklist]') AND type in (N'U'))
BEGIN
CREATE TABLE [compliance].[supplier_is_checklist](
	[id] [uniqueidentifier] NOT NULL,
	[assessment_id] [uniqueidentifier] NOT NULL,
	[checklist_area] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[question_number] [int] NOT NULL,
	[question_text] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[answer] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[evidence] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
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
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[supplier_is_checklist]') AND name = N'IX_supplier_checklist_assess')
CREATE NONCLUSTERED INDEX [IX_supplier_checklist_assess] ON [compliance].[supplier_is_checklist]
(
	[assessment_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__supplier_is___id__057B5010]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[supplier_is_checklist] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__supplier___answe__0857BCBB]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[supplier_is_checklist] ADD  DEFAULT ('no_evaluado') FOR [answer]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__supplier___is_ac__0A40052D]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[supplier_is_checklist] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__supplier___creat__0B342966]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[supplier_is_checklist] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__supplier___modif__399BA942]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[supplier_is_checklist] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK__supplier___asses__066F7449]') AND parent_object_id = OBJECT_ID(N'[compliance].[supplier_is_checklist]'))
ALTER TABLE [compliance].[supplier_is_checklist]  WITH CHECK ADD FOREIGN KEY([assessment_id])
REFERENCES [compliance].[supplier_is_assessments] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK__supplier___answe__094BE0F4]') AND parent_object_id = OBJECT_ID(N'[compliance].[supplier_is_checklist]'))
ALTER TABLE [compliance].[supplier_is_checklist]  WITH CHECK ADD CHECK  (([answer]='no_aplica' OR [answer]='no_conforme' OR [answer]='parcial' OR [answer]='conforme' OR [answer]='no_evaluado'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK__supplier___check__07639882]') AND parent_object_id = OBJECT_ID(N'[compliance].[supplier_is_checklist]'))
ALTER TABLE [compliance].[supplier_is_checklist]  WITH CHECK ADD CHECK  (([checklist_area]='asset_mgmt' OR [checklist_area]='hr_security' OR [checklist_area]='compliance' OR [checklist_area]='continuity' OR [checklist_area]='incident_mgmt' OR [checklist_area]='supplier_mgmt' OR [checklist_area]='communications' OR [checklist_area]='operations' OR [checklist_area]='physical' OR [checklist_area]='cryptography' OR [checklist_area]='access_control' OR [checklist_area]='governance'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK_supplier_is_checklist_question_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[compliance].[supplier_is_checklist]'))
ALTER TABLE [compliance].[supplier_is_checklist]  WITH CHECK ADD  CONSTRAINT [CK_supplier_is_checklist_question_number_nonneg] CHECK  (([question_number] IS NULL OR [question_number]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK_supplier_is_checklist_question_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[compliance].[supplier_is_checklist]'))
ALTER TABLE [compliance].[supplier_is_checklist] CHECK CONSTRAINT [CK_supplier_is_checklist_question_number_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[tr_supplier_is_checklist_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_supplier_is_checklist_audit] ON [compliance].[supplier_is_checklist]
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
        VALUES (''supplier_is_checklist'', ''compliance'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [compliance].[supplier_is_checklist] ENABLE TRIGGER [tr_supplier_is_checklist_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[TR_supplier_is_checklist_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [compliance].[TR_supplier_is_checklist_modified_at] ON [compliance].[supplier_is_checklist] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [compliance].[supplier_is_checklist] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [compliance].[supplier_is_checklist] ENABLE TRIGGER [TR_supplier_is_checklist_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[trg_audit_compliance_supplier_is_checklist]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_compliance_supplier_is_checklist] ON [compliance].[supplier_is_checklist]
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
                ''compliance.supplier_is_checklist'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [compliance].[supplier_is_checklist] ENABLE TRIGGER [trg_audit_compliance_supplier_is_checklist]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[tisax_controls]') AND type in (N'U'))
BEGIN
CREATE TABLE [compliance].[tisax_controls](
	[id] [uniqueidentifier] NOT NULL,
	[control_id] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[module] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[chapter] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[requirement] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[maturity_target] [int] NULL,
	[maturity_current] [int] NULL,
	[responsible_role] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[implementation_status] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NULL,
	[created_at] [datetime2](3) NOT NULL,
	[modified_at] [datetime2](7) NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[control_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[tisax_controls]') AND name = N'IX_tisax_controls_module')
CREATE NONCLUSTERED INDEX [IX_tisax_controls_module] ON [compliance].[tisax_controls]
(
	[module] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[tisax_controls]') AND name = N'IX_tisax_controls_status')
CREATE NONCLUSTERED INDEX [IX_tisax_controls_status] ON [compliance].[tisax_controls]
(
	[implementation_status] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__tisax_contro__id__0F04BA4A]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[tisax_controls] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__tisax_con__matur__10ED02BC]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[tisax_controls] ADD  DEFAULT ((3)) FOR [maturity_target]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__tisax_con__matur__12D54B2E]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[tisax_controls] ADD  DEFAULT ((0)) FOR [maturity_current]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__tisax_con__imple__14BD93A0]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[tisax_controls] ADD  DEFAULT ('planned') FOR [implementation_status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__tisax_con__is_ac__16A5DC12]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[tisax_controls] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__tisax_con__creat__179A004B]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[tisax_controls] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__tisax_con__modif__188E2484]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[tisax_controls] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK__tisax_con__imple__15B1B7D9]') AND parent_object_id = OBJECT_ID(N'[compliance].[tisax_controls]'))
ALTER TABLE [compliance].[tisax_controls]  WITH CHECK ADD CHECK  (([implementation_status]='not_applicable' OR [implementation_status]='verified' OR [implementation_status]='implemented' OR [implementation_status]='in_progress' OR [implementation_status]='planned'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK__tisax_con__matur__11E126F5]') AND parent_object_id = OBJECT_ID(N'[compliance].[tisax_controls]'))
ALTER TABLE [compliance].[tisax_controls]  WITH CHECK ADD CHECK  (([maturity_target]>=(0) AND [maturity_target]<=(5)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK__tisax_con__matur__13C96F67]') AND parent_object_id = OBJECT_ID(N'[compliance].[tisax_controls]'))
ALTER TABLE [compliance].[tisax_controls]  WITH CHECK ADD CHECK  (([maturity_current]>=(0) AND [maturity_current]<=(5)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK__tisax_con__modul__0FF8DE83]') AND parent_object_id = OBJECT_ID(N'[compliance].[tisax_controls]'))
ALTER TABLE [compliance].[tisax_controls]  WITH CHECK ADD CHECK  (([module]='connected_vehicles' OR [module]='data_protection' OR [module]='prototype_protection' OR [module]='information_security'))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[tr_tisax_controls_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_tisax_controls_audit] ON [compliance].[tisax_controls]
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
        VALUES (''tisax_controls'', ''compliance'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [compliance].[tisax_controls] ENABLE TRIGGER [tr_tisax_controls_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[TR_tisax_controls_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [compliance].[TR_tisax_controls_modified_at] ON [compliance].[tisax_controls] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [compliance].[tisax_controls] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [compliance].[tisax_controls] ENABLE TRIGGER [TR_tisax_controls_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[trg_audit_compliance_tisax_controls]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_compliance_tisax_controls] ON [compliance].[tisax_controls]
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
                ''compliance.tisax_controls'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [compliance].[tisax_controls] ENABLE TRIGGER [trg_audit_compliance_tisax_controls]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[vda_audit_scores]') AND type in (N'U'))
BEGIN
CREATE TABLE [compliance].[vda_audit_scores](
	[id] [int] IDENTITY(1,1) NOT NULL,
	[audit_id] [uniqueidentifier] NULL,
	[audit_date] [datetime2](7) NULL,
	[auditor_id] [uniqueidentifier] NULL,
	[question_id] [int] NOT NULL,
	[score] [tinyint] NOT NULL,
	[evidence] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NULL,
	[corrective_action] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[target_date] [date] NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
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
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[vda_audit_scores]') AND name = N'idx_FK__vda_audit__quest__11EC13ED')
CREATE NONCLUSTERED INDEX [idx_FK__vda_audit__quest__11EC13ED] ON [compliance].[vda_audit_scores]
(
	[question_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[vda_audit_scores]') AND name = N'IX_vda_audit_scores_audit_id_fk')
CREATE NONCLUSTERED INDEX [IX_vda_audit_scores_audit_id_fk] ON [compliance].[vda_audit_scores]
(
	[audit_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[vda_audit_scores]') AND name = N'IX_vda_audit_scores_auditor_id_fk')
CREATE NONCLUSTERED INDEX [IX_vda_audit_scores_auditor_id_fk] ON [compliance].[vda_audit_scores]
(
	[auditor_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__vda_audit__audit__1003CB7B]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[vda_audit_scores] ADD  DEFAULT (newid()) FOR [audit_id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__vda_audit__audit__10F7EFB4]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[vda_audit_scores] ADD  DEFAULT (sysdatetime()) FOR [audit_date]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__vda_audit__statu__13D45C5F]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[vda_audit_scores] ADD  DEFAULT ('open') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__vda_audit__creat__15BCA4D1]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[vda_audit_scores] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__vda_audit__modif__694ABC64]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[vda_audit_scores] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK__vda_audit__quest__11EC13ED]') AND parent_object_id = OBJECT_ID(N'[compliance].[vda_audit_scores]'))
ALTER TABLE [compliance].[vda_audit_scores]  WITH CHECK ADD FOREIGN KEY([question_id])
REFERENCES [compliance].[vda_questions] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_vda_audit_scores_audit_id]') AND parent_object_id = OBJECT_ID(N'[compliance].[vda_audit_scores]'))
ALTER TABLE [compliance].[vda_audit_scores]  WITH CHECK ADD  CONSTRAINT [FK_vda_audit_scores_audit_id] FOREIGN KEY([audit_id])
REFERENCES [compliance].[audits] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_vda_audit_scores_audit_id]') AND parent_object_id = OBJECT_ID(N'[compliance].[vda_audit_scores]'))
ALTER TABLE [compliance].[vda_audit_scores] CHECK CONSTRAINT [FK_vda_audit_scores_audit_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_vda_audit_scores_auditor_id]') AND parent_object_id = OBJECT_ID(N'[compliance].[vda_audit_scores]'))
ALTER TABLE [compliance].[vda_audit_scores]  WITH CHECK ADD  CONSTRAINT [FK_vda_audit_scores_auditor_id] FOREIGN KEY([auditor_id])
REFERENCES [compliance].[auditors] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK_vda_audit_scores_auditor_id]') AND parent_object_id = OBJECT_ID(N'[compliance].[vda_audit_scores]'))
ALTER TABLE [compliance].[vda_audit_scores] CHECK CONSTRAINT [FK_vda_audit_scores_auditor_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK__vda_audit__score__12E03826]') AND parent_object_id = OBJECT_ID(N'[compliance].[vda_audit_scores]'))
ALTER TABLE [compliance].[vda_audit_scores]  WITH CHECK ADD CHECK  (([score]>=(0) AND [score]<=(10)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[compliance].[CK__vda_audit__statu__14C88098]') AND parent_object_id = OBJECT_ID(N'[compliance].[vda_audit_scores]'))
ALTER TABLE [compliance].[vda_audit_scores]  WITH CHECK ADD CHECK  (([status]='overdue' OR [status]='closed' OR [status]='in_progress' OR [status]='open'))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[tr_vda_audit_scores_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_vda_audit_scores_audit] ON [compliance].[vda_audit_scores]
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
        VALUES (''vda_audit_scores'', ''compliance'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [compliance].[vda_audit_scores] ENABLE TRIGGER [tr_vda_audit_scores_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[TR_vda_audit_scores_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [compliance].[TR_vda_audit_scores_modified_at] ON [compliance].[vda_audit_scores] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [compliance].[vda_audit_scores] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [compliance].[vda_audit_scores] ENABLE TRIGGER [TR_vda_audit_scores_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[trg_audit_compliance_vda_audit_scores]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_compliance_vda_audit_scores] ON [compliance].[vda_audit_scores]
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
                ''compliance.vda_audit_scores'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [compliance].[vda_audit_scores] ENABLE TRIGGER [trg_audit_compliance_vda_audit_scores]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[vda_process_elements]') AND type in (N'U'))
BEGIN
CREATE TABLE [compliance].[vda_process_elements](
	[id] [int] IDENTITY(1,1) NOT NULL,
	[element_code] [varchar](5) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[element_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[weight] [decimal](3, 2) NULL,
	[is_active] [bit] NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[element_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__vda_proce__weigh__0862A9B3]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[vda_process_elements] ADD  DEFAULT ((1.0)) FOR [weight]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__vda_proce__is_ac__0956CDEC]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[vda_process_elements] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__vda_proce__creat__4325137C]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[vda_process_elements] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__vda_proce__modif__441937B5]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[vda_process_elements] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[tr_vda_process_elements_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_vda_process_elements_audit] ON [compliance].[vda_process_elements]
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
        VALUES (''vda_process_elements'', ''compliance'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [compliance].[vda_process_elements] ENABLE TRIGGER [tr_vda_process_elements_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[TR_vda_process_elements_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [compliance].[TR_vda_process_elements_modified_at] ON [compliance].[vda_process_elements] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [compliance].[vda_process_elements] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [compliance].[vda_process_elements] ENABLE TRIGGER [TR_vda_process_elements_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[trg_audit_compliance_vda_process_elements]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_compliance_vda_process_elements] ON [compliance].[vda_process_elements]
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
                ''compliance.vda_process_elements'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [compliance].[vda_process_elements] ENABLE TRIGGER [trg_audit_compliance_vda_process_elements]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[vda_questions]') AND type in (N'U'))
BEGIN
CREATE TABLE [compliance].[vda_questions](
	[id] [int] IDENTITY(1,1) NOT NULL,
	[element_id] [int] NOT NULL,
	[question_code] [varchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[question_text] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[guidance_notes] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NULL,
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
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[compliance].[vda_questions]') AND name = N'idx_FK__vda_quest__eleme__0C333A97')
CREATE NONCLUSTERED INDEX [idx_FK__vda_quest__eleme__0C333A97] ON [compliance].[vda_questions]
(
	[element_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__vda_quest__is_ac__0D275ED0]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[vda_questions] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__vda_quest__creat__58203062]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[vda_questions] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[DF__vda_quest__modif__5914549B]') AND type = 'D')
BEGIN
ALTER TABLE [compliance].[vda_questions] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[compliance].[FK__vda_quest__eleme__0C333A97]') AND parent_object_id = OBJECT_ID(N'[compliance].[vda_questions]'))
ALTER TABLE [compliance].[vda_questions]  WITH CHECK ADD FOREIGN KEY([element_id])
REFERENCES [compliance].[vda_process_elements] ([id])
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[tr_vda_questions_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_vda_questions_audit] ON [compliance].[vda_questions]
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
        VALUES (''vda_questions'', ''compliance'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [compliance].[vda_questions] ENABLE TRIGGER [tr_vda_questions_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[TR_vda_questions_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [compliance].[TR_vda_questions_modified_at] ON [compliance].[vda_questions] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [compliance].[vda_questions] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [compliance].[vda_questions] ENABLE TRIGGER [TR_vda_questions_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[compliance].[trg_audit_compliance_vda_questions]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_compliance_vda_questions] ON [compliance].[vda_questions]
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
                ''compliance.vda_questions'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [compliance].[vda_questions] ENABLE TRIGGER [trg_audit_compliance_vda_questions]
GO

-- ##### VISTAS (12) — IF NOT EXISTS #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[compliance].[v_audit_2026_03_24]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW compliance.v_audit_2026_03_24 AS
SELECT
    finding_id,
    expert_role,
    expert_name,
    domain,
    finding_type,
    finding,
    recommendation,
    audited_at
FROM compliance.audit_results_2026_03_24;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[compliance].[v_audit_2026_03_24_summary]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW compliance.v_audit_2026_03_24_summary AS
SELECT
    finding_type,
    COUNT(*) AS total_findings,
    STRING_AGG(expert_role + '': '' + LEFT(finding, 80), '' | '') AS examples
FROM compliance.audit_results_2026_03_24
GROUP BY finding_type;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[compliance].[v_audit_calendar]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW compliance.v_audit_calendar AS
SELECT a.audit_number, a.audit_type, a.status, a.planned_date, a.actual_date,
    a.overall_result, a.total_findings, a.major_findings,
    s.standard_code, s.standard_name,
    CASE WHEN aud.staff_id IS NOT NULL THEN CONCAT(st.first_name,'' '',st.last_name) ELSE aud.external_name END AS lead_auditor,
    DATEDIFF(DAY, GETDATE(), a.planned_date) AS dias_para_auditoria, comp.name AS empresa
FROM compliance.audits a
JOIN compliance.standards s ON s.id = a.standard_id
JOIN compliance.auditors aud ON aud.id = a.lead_auditor_id
LEFT JOIN box00_adn.staff st ON st.id = aud.staff_id
JOIN box00_adn.companies comp ON comp.id = a.company_id WHERE a.is_active = 1
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[compliance].[v_compliance_dashboard]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW compliance.v_compliance_dashboard AS
SELECT
    s.id AS standard_id,
    s.standard_code,
    s.standard_name,
    s.version,
    s.issuing_body,
    s.scope,
    s.status AS cert_status,
    s.audit_frequency_months,
    s.last_certification_date,
    s.next_certification_date,
    s.certification_body,
    s.certificate_number,
    tc.total_clausulas,
    tc.conformes,
    tc.no_conformes,
    tc.parciales,
    CASE
        WHEN tc.total_clausulas = 0 THEN 0
        ELSE CAST(ROUND(tc.conformes * 100.0 / tc.total_clausulas, 1) AS DECIMAL(5,1))
    END AS compliance_pct,
    CASE
        WHEN tc.total_clausulas = 0 THEN ''sin_datos''
        WHEN tc.conformes = tc.total_clausulas THEN ''cumple''
        WHEN CAST(tc.conformes * 100.0 / tc.total_clausulas AS DECIMAL(5,1)) >= 70 THEN ''parcial''
        ELSE ''no_cumple''
    END AS compliance_status
FROM compliance.standards s
OUTER APPLY (
    SELECT
        COUNT(*) AS total_clausulas,
        SUM(CASE WHEN cm.compliance_level = ''conforme'' THEN 1 ELSE 0 END) AS conformes,
        SUM(CASE WHEN cm.compliance_level = ''no_conforme'' THEN 1 ELSE 0 END) AS no_conformes,
        SUM(CASE WHEN cm.compliance_level NOT IN (''conforme'',''no_conforme'') THEN 1 ELSE 0 END) AS parciales
    FROM compliance.compliance_matrix cm
    WHERE cm.standard_id = s.id AND cm.is_active = 1
) tc
WHERE s.is_active = 1;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[compliance].[v_compliance_status]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW compliance.v_compliance_status AS
SELECT s.standard_code, s.standard_name, s.status AS cert_status,
    s.next_certification_date,
    DATEDIFF(DAY,GETDATE(),s.next_certification_date) AS dias_renovacion,
    (SELECT COUNT(*) FROM compliance.compliance_matrix cm WHERE cm.standard_id=s.id AND cm.compliance_level=''conforme'') AS conformes,
    (SELECT COUNT(*) FROM compliance.compliance_matrix cm WHERE cm.standard_id=s.id AND cm.compliance_level=''no_conforme'') AS no_conformes,
    (SELECT COUNT(*) FROM compliance.compliance_matrix cm WHERE cm.standard_id=s.id AND cm.is_active=1) AS total_clausulas
FROM compliance.standards s WHERE s.is_active=1
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[compliance].[v_is_incidents_overdue]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW compliance.v_is_incidents_overdue AS
SELECT
    i.id,
    i.incident_code,
    i.title,
    i.severity,
    i.incident_type,
    i.detected_at,
    i.notification_deadline,
    i.status,
    i.notified_authorities,
    DATEDIFF(HOUR, i.notification_deadline, SYSUTCDATETIME()) AS hours_overdue,
    CASE
        WHEN i.notified_authorities = 1 THEN ''notified''
        WHEN SYSUTCDATETIME() > i.notification_deadline THEN ''OVERDUE''
        WHEN DATEDIFF(HOUR, SYSUTCDATETIME(), i.notification_deadline) < 24 THEN ''urgent''
        ELSE ''on_track''
    END AS notification_status
FROM compliance.is_incidents i
WHERE i.is_active = 1 AND i.status != ''cerrado'';
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[compliance].[v_it_health_summary]'))
EXEC dbo.sp_executesql @statement = N'
    CREATE   VIEW compliance.v_it_health_summary AS
    SELECT
        check_name,
        status,
        COUNT(*) AS occurrences_24h,
        MAX(checked_at) AS last_seen,
        MAX(detail) AS last_detail,
        MAX(auto_fix) AS last_auto_fix
    FROM compliance.it_health_log
    WHERE checked_at >= DATEADD(HOUR, -24, SYSDATETIME())
    GROUP BY check_name, status' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[compliance].[v_preaudit_detail]'))
EXEC dbo.sp_executesql @statement = N'
CREATE   VIEW compliance.v_preaudit_detail AS
SELECT
    s.standard_code,
    r.rule_code,
    r.clause_reference,
    r.rule_description,
    r.last_status,
    r.last_violations,
    r.last_run_at,
    r.severity,
    r.responsible_role AS data_source,
    r.friendly_message,
    r.help_suggestion
FROM ai.norm_rules r
JOIN compliance.standards s ON r.standard_id=s.id
WHERE r.rule_code LIKE ''PA-%'' AND r.is_active=1;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[compliance].[v_preaudit_real]'))
EXEC dbo.sp_executesql @statement = N'
-- ---------- Batch 4: vistas declarado vs real ----------
CREATE   VIEW compliance.v_preaudit_real AS
SELECT
    s.id                AS standard_id,
    s.standard_code,
    s.standard_name,
    s.certificate_number,
    s.next_certification_date,
    (SELECT CAST(AVG(CASE WHEN cm.compliance_level=''conforme'' THEN 100.0 WHEN cm.compliance_level=''parcial'' THEN 50.0 ELSE 0 END) AS DECIMAL(5,2))
       FROM compliance.compliance_matrix cm WHERE cm.standard_id=s.id AND ISNULL(cm.is_active,1)=1) AS declared_pct,
    (SELECT COUNT(1) FROM compliance.compliance_matrix cm WHERE cm.standard_id=s.id AND ISNULL(cm.is_active,1)=1) AS declared_clauses,
    COUNT(r.id)                                                          AS checks_total,
    SUM(CASE WHEN r.last_status=''PASS''  THEN 1 ELSE 0 END)              AS checks_pass,
    SUM(CASE WHEN r.last_status=''GAP''   THEN 1 ELSE 0 END)              AS checks_gap,
    SUM(CASE WHEN r.last_status=''ERROR'' THEN 1 ELSE 0 END)             AS checks_error,
    CAST(100.0*SUM(CASE WHEN r.last_status=''PASS'' THEN 1 ELSE 0 END)/NULLIF(COUNT(r.id),0) AS DECIMAL(5,2)) AS real_pct,
    MAX(r.last_run_at)                                                  AS last_run_at
FROM compliance.standards s
LEFT JOIN ai.norm_rules r ON r.standard_id=s.id AND r.rule_code LIKE ''PA-%'' AND r.is_active=1
WHERE ISNULL(s.is_active,1)=1
GROUP BY s.id, s.standard_code, s.standard_name, s.certificate_number, s.next_certification_date;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[compliance].[v_reach_rohs_status]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW compliance.v_reach_rohs_status AS
SELECT
    d.id,
    d.declaration_code,
    d.declaration_type,
    d.compliant,
    d.svhc_present,
    d.valid_until,
    d.declaration_date,
    CASE
        WHEN d.valid_until < SYSUTCDATETIME() THEN ''EXPIRED''
        WHEN d.valid_until < DATEADD(MONTH, 3, SYSUTCDATETIME()) THEN ''EXPIRING''
        WHEN d.compliant = 0 THEN ''NON_COMPLIANT''
        ELSE ''COMPLIANT''
    END AS compliance_status
FROM compliance.reach_rohs_declarations d
WHERE d.is_active = 1;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[compliance].[v_supplier_is_status]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW compliance.v_supplier_is_status AS
SELECT
    sup.id AS supplier_id,
    sup.name AS supplier_name,
    a.assessment_code,
    a.assessment_date,
    a.overall_result,
    a.overall_score,
    a.has_iso27001,
    a.has_tisax,
    a.has_nda,
    a.nda_expiry_date,
    a.data_access_level,
    a.risk_level,
    a.next_assessment_date,
    CASE
        WHEN a.id IS NULL THEN ''NOT_ASSESSED''
        WHEN a.next_assessment_date < SYSUTCDATETIME() THEN ''OVERDUE''
        WHEN a.overall_result = ''no_conforme'' THEN ''NON_COMPLIANT''
        WHEN a.overall_result = ''conforme'' THEN ''COMPLIANT''
        ELSE a.overall_result
    END AS compliance_status
FROM master.suppliers sup
LEFT JOIN compliance.supplier_is_assessments a ON a.supplier_id = sup.id AND a.is_active = 1
    AND a.assessment_date = (SELECT MAX(a2.assessment_date) FROM compliance.supplier_is_assessments a2 WHERE a2.supplier_id = sup.id AND a2.is_active = 1)
WHERE sup.is_active = 1;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[compliance].[v_tisax_maturity_summary]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW compliance.v_tisax_maturity_summary AS
SELECT
    module,
    chapter,
    COUNT(*) AS total_controls,
    SUM(CASE WHEN implementation_status = ''implemented'' THEN 1 ELSE 0 END) AS implemented,
    SUM(CASE WHEN implementation_status = ''verified'' THEN 1 ELSE 0 END) AS verified,
    SUM(CASE WHEN implementation_status = ''in_progress'' THEN 1 ELSE 0 END) AS in_progress,
    SUM(CASE WHEN implementation_status = ''planned'' THEN 1 ELSE 0 END) AS planned,
    AVG(CAST(maturity_current AS DECIMAL(5,2))) AS avg_maturity,
    AVG(CAST(maturity_target AS DECIMAL(5,2))) AS avg_target,
    CASE
        WHEN AVG(CAST(maturity_current AS DECIMAL(5,2))) >= AVG(CAST(maturity_target AS DECIMAL(5,2))) THEN ''CONFORME''
        WHEN AVG(CAST(maturity_current AS DECIMAL(5,2))) >= AVG(CAST(maturity_target AS DECIMAL(5,2))) - 0.5 THEN ''PARCIAL''
        ELSE ''GAP''
    END AS compliance_status
FROM compliance.tisax_controls
WHERE is_active = 1
GROUP BY module, chapter;
' 
GO

-- ##### FUNCIONES (6) — IF NOT EXISTS #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[fn_mask_biometric]') AND type in (N'FN', N'IF', N'TF', N'FS', N'FT'))
BEGIN
execute dbo.sp_executesql @statement = N'
-- fn_mask_biometric: any text -> [ENCRYPTED]
CREATE   FUNCTION compliance.fn_mask_biometric(@biometric_data NVARCHAR(MAX))
RETURNS NVARCHAR(MAX)
AS
BEGIN
    IF @biometric_data IS NULL
        RETURN NULL

    RETURN ''[ENCRYPTED]''
END
' 
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[fn_mask_email]') AND type in (N'FN', N'IF', N'TF', N'FS', N'FT'))
BEGIN
execute dbo.sp_executesql @statement = N'
-- fn_mask_email: user@example.com -> u***@example.com
CREATE   FUNCTION compliance.fn_mask_email(@email NVARCHAR(MAX))
RETURNS NVARCHAR(MAX)
AS
BEGIN
    DECLARE @result NVARCHAR(MAX)

    IF @email IS NULL
        RETURN NULL

    DECLARE @atPos INT = CHARINDEX(''@'', @email)
    IF @atPos <= 0
        RETURN ''[INVALID_EMAIL]''

    DECLARE @prefix NVARCHAR(MAX) = LEFT(@email, 1)
    DECLARE @domain NVARCHAR(MAX) = SUBSTRING(@email, @atPos, LEN(@email))

    SET @result = @prefix + REPLICATE(''*'', @atPos - 2) + @domain
    RETURN @result
END
' 
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[fn_mask_medical]') AND type in (N'FN', N'IF', N'TF', N'FS', N'FT'))
BEGIN
execute dbo.sp_executesql @statement = N'
-- fn_mask_medical: any text -> [REDACTED]
CREATE   FUNCTION compliance.fn_mask_medical(@medical_data NVARCHAR(MAX))
RETURNS NVARCHAR(MAX)
AS
BEGIN
    IF @medical_data IS NULL
        RETURN NULL

    RETURN ''[REDACTED]''
END
' 
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[fn_mask_phone]') AND type in (N'FN', N'IF', N'TF', N'FS', N'FT'))
BEGIN
execute dbo.sp_executesql @statement = N'
-- fn_mask_phone: +34912345678 -> +34***5678
CREATE   FUNCTION compliance.fn_mask_phone(@phone NVARCHAR(MAX))
RETURNS NVARCHAR(MAX)
AS
BEGIN
    DECLARE @result NVARCHAR(MAX)

    IF @phone IS NULL
        RETURN NULL

    DECLARE @len INT = LEN(@phone)
    IF @len < 8
        RETURN ''[INVALID_PHONE]''

    DECLARE @prefix NVARCHAR(MAX) = LEFT(@phone, 3)
    DECLARE @suffix NVARCHAR(MAX) = RIGHT(@phone, 4)

    SET @result = @prefix + REPLICATE(''*'', @len - 7) + @suffix
    RETURN @result
END
' 
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[fn_mask_salary]') AND type in (N'FN', N'IF', N'TF', N'FS', N'FT'))
BEGIN
execute dbo.sp_executesql @statement = N'
-- fn_mask_salary: 50000 -> XXXXX
CREATE   FUNCTION compliance.fn_mask_salary(@salary DECIMAL(15,2))
RETURNS NVARCHAR(MAX)
AS
BEGIN
    IF @salary IS NULL
        RETURN NULL

    RETURN ''XXXXX''
END
' 
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[compliance].[fn_mask_ssn]') AND type in (N'FN', N'IF', N'TF', N'FS', N'FT'))
BEGIN
execute dbo.sp_executesql @statement = N'
-- fn_mask_ssn: 123-45-6789 -> ***-**-6789
CREATE   FUNCTION compliance.fn_mask_ssn(@ssn NVARCHAR(MAX))
RETURNS NVARCHAR(MAX)
AS
BEGIN
    DECLARE @result NVARCHAR(MAX)

    IF @ssn IS NULL
        RETURN NULL

    IF LEN(@ssn) < 4
        RETURN ''[INVALID_SSN]''

    DECLARE @suffix NVARCHAR(MAX) = RIGHT(@ssn, 4)
    SET @result = ''***-**-'' + @suffix
    RETURN @result
END
' 
END

GO

-- ##### PROCEDIMIENTOS (5) — CREATE OR ALTER #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE OR ALTER PROCEDURE compliance.sp_anonymize_staff
    @staff_id        UNIQUEIDENTIFIER,
    @request_id      UNIQUEIDENTIFIER = NULL,
    @performed_by    UNIQUEIDENTIFIER,
    @dry_run         BIT = 1
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @pseudo_name NVARCHAR(200) = N'ANON-' + LEFT(CAST(@staff_id AS VARCHAR(36)), 8);
    DECLARE @pseudo_email NVARCHAR(200) = N'anon-' + LEFT(CAST(@staff_id AS VARCHAR(36)), 8) + N'@anonimizado.local';
    DECLARE @affected_tables INT = 0;

    IF NOT EXISTS (SELECT 1 FROM box00_adn.staff WHERE id = @staff_id)
    BEGIN SELECT 'ERROR' AS status, 'Staff no encontrado' AS message; RETURN; END

    DECLARE @active_orders INT;
    SELECT @active_orders = COUNT(*) FROM maintenance.work_orders
    WHERE assigned_to = @staff_id AND status NOT IN ('completed','closed','cancelled');

    IF @dry_run = 1
    BEGIN
        SELECT 'DRY_RUN' AS status, @pseudo_name AS pseudo_name, @active_orders AS active_orders_blocking;

        SELECT 'box00_adn.staff' AS table_name, 'first_name, last_name, email' AS columns_affected
        UNION ALL SELECT 'box00_adn.staff_biometrics', 'template_hash (DELETE)'
        UNION ALL SELECT 'box00_adn.staff_medical_profile', 'ALL _enc fields (pseudonymize)'
        UNION ALL SELECT 'dome_iam.users', 'email'
        UNION ALL SELECT 'box00_adn.staff_assignments', 'is_active=0';
        RETURN;
    END

    IF @active_orders > 0
    BEGIN SELECT 'ERROR' AS status, CAST(@active_orders AS VARCHAR) + ' OTs activas. Cierre primero.' AS message; RETURN; END

    BEGIN TRY
        BEGIN TRANSACTION;

        -- 1. Pseudonymizar staff (first_name, last_name, email â€” NO hay phone)
        UPDATE box00_adn.staff SET
            first_name = @pseudo_name,
            last_name  = N'ANONIMIZADO',
            email      = @pseudo_email,
            is_active  = 0,
            modified_at = GETDATE()
        WHERE id = @staff_id;
        SET @affected_tables += 1;

        -- 2. Eliminar biometrÃ­a (Art. 9 RGPD)
        DELETE FROM box00_adn.staff_biometrics WHERE staff_id = @staff_id;
        SET @affected_tables += 1;

        -- 3. Pseudonymizar datos mÃ©dicos (campos cifrados *_enc)
        IF EXISTS (SELECT 1 FROM box00_adn.staff_medical_profile WHERE staff_id = @staff_id)
        BEGIN
            UPDATE box00_adn.staff_medical_profile SET
                blood_type_enc       = NULL,
                allergies_enc        = NULL,
                chronic_conditions_enc = NULL,
                emergency_contact_enc  = NULL,
                modified_at          = GETDATE()
            WHERE staff_id = @staff_id;
            SET @affected_tables += 1;
        END

        -- 4. Pseudonymizar usuario en dome_iam
        UPDATE dome_iam.users SET
            email     = @pseudo_email,
            is_active = 0
        WHERE staff_id = @staff_id;
        SET @affected_tables += 1;

        -- 5. Desactivar asignaciones de rol
        UPDATE box00_adn.staff_assignments SET
            is_active = 0,
            valid_to  = CAST(GETDATE() AS DATE)
        WHERE staff_id = @staff_id AND is_active = 1;
        SET @affected_tables += 1;

        -- 6. Registrar en solicitud RGPD
        IF @request_id IS NOT NULL
            UPDATE compliance.data_rights_requests SET
                status = 'completed', response_date = CAST(GETDATE() AS DATE),
                handled_by = @performed_by,
                actions_taken = N'PseudonymizaciÃ³n: ' + CAST(@affected_tables AS NVARCHAR) + N' tablas'
            WHERE id = @request_id;

        -- 7. Audit ledger
        INSERT INTO maintenance.audit_ledger (
            id, company_id, table_name, record_id, action,
            new_values, performed_by, performed_at
        ) VALUES (
            NEWID(),
            (SELECT company_id FROM box00_adn.staff WHERE id = @staff_id),
            'compliance.sp_anonymize_staff',
            CAST(@staff_id AS VARCHAR(50)),
            'GDPR_ANONYMIZE',
            N'{"tables": ' + CAST(@affected_tables AS NVARCHAR) + N'}',
            @performed_by, GETDATE()
        );

        COMMIT;
        SELECT 'OK' AS status, @affected_tables AS tables_affected, @pseudo_name AS pseudo_name;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        SELECT 'ERROR' AS status, ERROR_MESSAGE() AS message;
    END CATCH
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE OR ALTER PROCEDURE compliance.sp_exercise_data_right
    @request_id UNIQUEIDENTIFIER
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        
    SET NOCOUNT ON;

    DECLARE @right_type VARCHAR(30), @staff_id UNIQUEIDENTIFIER;

    SELECT @right_type = right_type, @staff_id = staff_id
    FROM compliance.data_rights_requests
    WHERE id = @request_id AND status = 'pending';

    IF @right_type IS NULL
    BEGIN SELECT 'ERROR' AS status, 'Solicitud no encontrada o ya procesada' AS message; RETURN; END

    IF @right_type = 'access'
    BEGIN
        SELECT 'PERSONAL_DATA' AS category,
               first_name, last_name, email, employee_code, hire_date
        FROM box00_adn.staff WHERE id = @staff_id;

        SELECT 'ROLE_ASSIGNMENTS' AS category,
               r.role_name, sa.valid_from, sa.valid_to
        FROM box00_adn.staff_assignments sa
        JOIN dome_iam.roles r ON r.id = sa.role_id
        WHERE sa.staff_id = @staff_id;

        SELECT 'QUALIFICATIONS' AS category,
               sc.name AS skill_name, iq.level, iq.certified_at
        FROM rrhh.iluo_qualifications iq
        JOIN rrhh.skill_categories sc ON iq.phase_type_id = sc.id
        WHERE iq.staff_id = @staff_id;

        SELECT 'BIOMETRIC_DATA' AS category,
               CASE WHEN COUNT(*) > 0 THEN CAST(COUNT(*) AS VARCHAR) + ' plantilla(s)' ELSE 'NO' END AS has_data
        FROM box00_adn.staff_biometrics WHERE staff_id = @staff_id;

        UPDATE compliance.data_rights_requests SET
            status = 'completed', response_date = CAST(GETDATE() AS DATE),
            actions_taken = N'Datos del interesado entregados'
        WHERE id = @request_id;
    END
    ELSE IF @right_type = 'portability'
    BEGIN
        SELECT s.employee_code, s.first_name, s.last_name, s.email, s.hire_date,
               c.name AS company_name, d.name AS department_name
        FROM box00_adn.staff s
        LEFT JOIN box00_adn.companies c ON s.company_id = c.id
        LEFT JOIN box00_adn.departments d ON s.department_id = d.id
        WHERE s.id = @staff_id
        FOR JSON PATH, WITHOUT_ARRAY_WRAPPER;

        UPDATE compliance.data_rights_requests SET
            status = 'completed', response_date = CAST(GETDATE() AS DATE),
            actions_taken = N'Datos exportados JSON (portabilidad)'
        WHERE id = @request_id;
    END
    ELSE IF @right_type = 'rectification'
    BEGIN
        UPDATE compliance.data_rights_requests SET
            status = 'in_review',
            actions_taken = N'Marcado para revision manual por DPO'
        WHERE id = @request_id;
        SELECT 'IN_REVIEW' AS status, 'Requiere validacion manual del DPO' AS message;
    END
    ELSE IF @right_type = 'erasure'
    BEGIN
        SELECT 'DELEGATE' AS status,
               'Usar compliance.sp_anonymize_staff con @dry_run=1 primero' AS message,
               @staff_id AS staff_id;
    END

    SELECT 'OK' AS status, @right_type AS right_exercised;

    END TRY
    BEGIN CATCH
        INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message)
        VALUES ('compliance', 'sp_exercise_data_right', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE());
        THROW;
    END CATCH
END
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

-- ============================================================================
-- CREAR AUDIT PROCEDURES (2) - ADAPTADAS A ESTRUCTURA REAL
-- ============================================================================

-- sp_log_rls_event: Registra eventos RLS en audit_log
-- Estructura real: log_id, event_type, table_name, user_id, company_id, record_count, blocked_count, allowed_count, reason, event_date
CREATE OR ALTER PROCEDURE compliance.sp_log_rls_event
    @user_id NVARCHAR(256),
    @event_type NVARCHAR(100),
    @table_name NVARCHAR(256),
    @company_id INT = NULL,
    @record_count INT = 0,
    @blocked_count INT = 0,
    @allowed_count INT = 0,
    @reason NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON

    BEGIN TRY
        INSERT INTO compliance.rls_audit_log (
            event_type,
            table_name,
            user_id,
            company_id,
            record_count,
            blocked_count,
            allowed_count,
            reason,
            event_date
        )
        VALUES (
            @event_type,
            @table_name,
            @user_id,
            @company_id,
            @record_count,
            @blocked_count,
            @allowed_count,
            @reason,
            GETDATE()
        )
    END TRY
    BEGIN CATCH
        -- Log error silently to prevent application failure
        DECLARE @error_msg NVARCHAR(MAX) = 'RLS audit error: ' + ERROR_MESSAGE()
        RAISERROR(@error_msg, 0, 1)
    END CATCH
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

-- 3. compliance.sp_purge_health_log
CREATE OR ALTER PROCEDURE compliance.sp_purge_health_log
    @retention_days INT = 30
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        DELETE FROM compliance.it_health_log
        WHERE checked_at < DATEADD(DAY, -@retention_days, SYSDATETIME());
        SELECT @@ROWCOUNT AS rows_purged;
    END TRY
    BEGIN CATCH
        INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message)
        VALUES ('compliance', 'sp_purge_health_log', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE());
        THROW;
    END CATCH
END;

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO

-- ---------- Batch 5: proc de ejecucion ----------
CREATE OR ALTER PROCEDURE compliance.sp_run_preaudit
    @run_by NVARCHAR(128) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    -- contexto: ver todo (sl=7, see_demo=true); cada check filtra is_demo_data=0 para REAL
    EXEC sys.sp_set_session_context @key=N'security_level',      @value=7;
    EXEC sys.sp_set_session_context @key=N'user_security_level', @value=7;
    EXEC sys.sp_set_session_context @key=N'see_demo_data',       @value=N'true';

    DECLARE @id INT, @sql NVARCHAR(MAX), @viol INT, @status VARCHAR(20), @wrapped NVARCHAR(MAX);
    DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
        SELECT id, check_sql FROM ai.norm_rules
        WHERE is_active=1 AND check_sql IS NOT NULL AND rule_code LIKE 'PA-%';
    OPEN cur; FETCH NEXT FROM cur INTO @id, @sql;
    WHILE @@FETCH_STATUS=0
    BEGIN
        BEGIN TRY
            SET @viol = NULL;
            SET @wrapped = N'SET @o = ISNULL((' + @sql + N'), 0)';
            EXEC sys.sp_executesql @wrapped, N'@o INT OUTPUT', @o=@viol OUTPUT;
            SET @status = CASE WHEN ISNULL(@viol,0)=0 THEN 'PASS' ELSE 'GAP' END;
        END TRY
        BEGIN CATCH
            SET @viol = -1; SET @status = 'ERROR';
        END CATCH
        UPDATE ai.norm_rules
           SET last_run_at=SYSUTCDATETIME(), last_violations=@viol, last_status=@status,
               modified_at=SYSUTCDATETIME(), modified_by=N'sp_run_preaudit'
         WHERE id=@id;
        FETCH NEXT FROM cur INTO @id, @sql;
    END
    CLOSE cur; DEALLOCATE cur;

    INSERT INTO compliance.audit_reports
        (report_date, report_type, standard_id, standard_code, total_checks, passed, gaps, errors,
         real_pct, declared_pct, violations_count, coverage_pct, created_at, created_by)
    SELECT CAST(SYSUTCDATETIME() AS DATE), 'PREAUDIT', s.id, s.standard_code,
        COUNT(r.id),
        SUM(CASE WHEN r.last_status='PASS'  THEN 1 ELSE 0 END),
        SUM(CASE WHEN r.last_status='GAP'   THEN 1 ELSE 0 END),
        SUM(CASE WHEN r.last_status='ERROR' THEN 1 ELSE 0 END),
        CAST(100.0*SUM(CASE WHEN r.last_status='PASS' THEN 1 ELSE 0 END)/NULLIF(COUNT(r.id),0) AS DECIMAL(5,2)),
        (SELECT CAST(AVG(CASE WHEN cm.compliance_level='conforme' THEN 100.0 WHEN cm.compliance_level='parcial' THEN 50.0 ELSE 0 END) AS DECIMAL(5,2))
           FROM compliance.compliance_matrix cm WHERE cm.standard_id=s.id AND ISNULL(cm.is_active,1)=1),
        SUM(CASE WHEN r.last_status='GAP' THEN 1 ELSE 0 END),
        CAST(100.0*SUM(CASE WHEN r.last_status='PASS' THEN 1 ELSE 0 END)/NULLIF(COUNT(r.id),0) AS DECIMAL(5,2)),
        SYSUTCDATETIME(), ISNULL(@run_by, SUSER_SNAME())
    FROM ai.norm_rules r
    JOIN compliance.standards s ON r.standard_id=s.id
    WHERE r.rule_code LIKE 'PA-%' AND r.is_active=1
    GROUP BY s.id, s.standard_code;

    SELECT standard_code, declared_pct, real_pct, checks_total, checks_pass, checks_gap, checks_error
    FROM compliance.v_preaudit_real WHERE checks_total > 0 ORDER BY real_pct, standard_code;
END

GO

-- ##### POLITICAS RLS (IF NOT EXISTS + EXEC) #####
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_compliance_audit_ledger')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_compliance_audit_ledger] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [compliance].[audit_ledger]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_compliance_audit_reports')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_compliance_audit_reports] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [compliance].[audit_reports],
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [compliance].[audit_reports] AFTER INSERT,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [compliance].[audit_reports] AFTER UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [compliance].[audit_reports] BEFORE UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [compliance].[audit_reports] BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_compliance_audits')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_compliance_audits] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [compliance].[audits]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_compliance_data_breaches')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_compliance_data_breaches] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [compliance].[data_breaches],
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [compliance].[data_breaches] AFTER INSERT,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [compliance].[data_breaches] AFTER UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [compliance].[data_breaches] BEFORE UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [compliance].[data_breaches] BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_compliance_dpia_assessments')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_compliance_dpia_assessments] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [compliance].[dpia_assessments],
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [compliance].[dpia_assessments] AFTER INSERT,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [compliance].[dpia_assessments] AFTER UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [compliance].[dpia_assessments] BEFORE UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [compliance].[dpia_assessments] BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_compliance_environment_records')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_compliance_environment_records] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [compliance].[environment_records]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_compliance_gdpr_erasure_requests')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_compliance_gdpr_erasure_requests] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [compliance].[gdpr_erasure_requests],
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [compliance].[gdpr_erasure_requests] AFTER INSERT,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [compliance].[gdpr_erasure_requests] AFTER UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [compliance].[gdpr_erasure_requests] BEFORE UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [compliance].[gdpr_erasure_requests] BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_compliance_is_incidents')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_compliance_is_incidents] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [compliance].[is_incidents]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_compliance_processing_activities')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_compliance_processing_activities] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [compliance].[processing_activities],
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [compliance].[processing_activities] AFTER INSERT,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [compliance].[processing_activities] AFTER UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [compliance].[processing_activities] BEFORE UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [compliance].[processing_activities] BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_compliance_processor_agreements')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_compliance_processor_agreements] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [compliance].[processor_agreements],
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [compliance].[processor_agreements] AFTER INSERT,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [compliance].[processor_agreements] AFTER UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [compliance].[processor_agreements] BEFORE UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [compliance].[processor_agreements] BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_compliance_reach_rohs_declarations')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_compliance_reach_rohs_declarations] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [compliance].[reach_rohs_declarations]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_compliance_rls_audit_log')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_compliance_rls_audit_log] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [compliance].[rls_audit_log]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_compliance_rls_session_context')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_compliance_rls_session_context] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [compliance].[rls_session_context]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_compliance_supplier_is_assessments')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_compliance_supplier_is_assessments] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [compliance].[supplier_is_assessments]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
