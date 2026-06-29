/* ============================================================================
   MODULO: sustainability  —  archivo canonico (enjambre mitocondrial: 1 .sql por modulo)
   Generado FIELMENTE desde [PaverBD_STAGING] (la BD es la fuente de verdad) via SMO + RLS.
   Idempotente: tablas/vistas/funcs/triggers IF NOT EXISTS; procs CREATE OR ALTER;
   RLS IF NOT EXISTS + EXEC. APLICAR: sqlcmd -S localhost -E -d [PaverBD_STAGING] -I -f 65001 -b -i <archivo>
   Tras re-aplicar: re-baselinear dome_sentry de los procs cambiados.
   Inventario: 16 tablas, 6 vistas, 0 funcs, 0 procs, 11 RLS.
   Dependencias cruzadas (otros modulos) NO se crean aqui. Histórico = migration_history.
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO
-- ##### TABLAS (16) — IF NOT EXISTS + DRI/indices/triggers #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[carbon_targets]') AND type in (N'U'))
BEGIN
CREATE TABLE [sustainability].[carbon_targets](
	[id] [int] IDENTITY(1,1) NOT NULL,
	[target_year] [smallint] NOT NULL,
	[target_quarter] [tinyint] NULL,
	[target_co2_tons] [decimal](12, 2) NOT NULL,
	[target_kwh] [decimal](14, 2) NULL,
	[target_waste_kg] [decimal](12, 2) NULL,
	[baseline_year] [smallint] NOT NULL,
	[reduction_pct] [decimal](5, 2) NOT NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[notes] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NULL,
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
 CONSTRAINT [UQ__carbon_t__A3657FE764778D53] UNIQUE NONCLUSTERED 
(
	[company_id] ASC,
	[target_year] ASC,
	[target_quarter] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[sustainability].[carbon_targets]') AND name = N'IX_carbon_targets_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_carbon_targets_created_by_fk] ON [sustainability].[carbon_targets]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__carbon_ta__reduc__2BCA4AD3]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[carbon_targets] ADD  DEFAULT ((0)) FOR [reduction_pct]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__carbon_ta__statu__2CBE6F0C]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[carbon_targets] ADD  DEFAULT ('active') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__carbon_ta__creat__47B4BE6F]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[carbon_targets] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__carbon_ta__is_ac__2F9ADBB7]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[carbon_targets] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__carbon_ta__modif__48A8E2A8]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[carbon_targets] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__carbon_ta__is_de__39483A35]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[carbon_targets] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[sustainability].[FK_carbon_targets_created_by]') AND parent_object_id = OBJECT_ID(N'[sustainability].[carbon_targets]'))
ALTER TABLE [sustainability].[carbon_targets]  WITH CHECK ADD  CONSTRAINT [FK_carbon_targets_created_by] FOREIGN KEY([created_by])
REFERENCES [dome_iam].[users] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[sustainability].[FK_carbon_targets_created_by]') AND parent_object_id = OBJECT_ID(N'[sustainability].[carbon_targets]'))
ALTER TABLE [sustainability].[carbon_targets] CHECK CONSTRAINT [FK_carbon_targets_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[sustainability].[FK_sustainability_carbon_targets_company]') AND parent_object_id = OBJECT_ID(N'[sustainability].[carbon_targets]'))
ALTER TABLE [sustainability].[carbon_targets]  WITH CHECK ADD  CONSTRAINT [FK_sustainability_carbon_targets_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[sustainability].[FK_sustainability_carbon_targets_company]') AND parent_object_id = OBJECT_ID(N'[sustainability].[carbon_targets]'))
ALTER TABLE [sustainability].[carbon_targets] CHECK CONSTRAINT [FK_sustainability_carbon_targets_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK__carbon_ta__statu__2DB29345]') AND parent_object_id = OBJECT_ID(N'[sustainability].[carbon_targets]'))
ALTER TABLE [sustainability].[carbon_targets]  WITH CHECK ADD CHECK  (([status]='cancelled' OR [status]='missed' OR [status]='achieved' OR [status]='active' OR [status]='draft'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK__carbon_ta__targe__2AD6269A]') AND parent_object_id = OBJECT_ID(N'[sustainability].[carbon_targets]'))
ALTER TABLE [sustainability].[carbon_targets]  WITH CHECK ADD CHECK  (([target_quarter]=(4) OR [target_quarter]=(3) OR [target_quarter]=(2) OR [target_quarter]=(1)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK_carbon_targets_reduction_pct_pct]') AND parent_object_id = OBJECT_ID(N'[sustainability].[carbon_targets]'))
ALTER TABLE [sustainability].[carbon_targets]  WITH CHECK ADD  CONSTRAINT [CK_carbon_targets_reduction_pct_pct] CHECK  (([reduction_pct] IS NULL OR [reduction_pct]>=(0) AND [reduction_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK_carbon_targets_reduction_pct_pct]') AND parent_object_id = OBJECT_ID(N'[sustainability].[carbon_targets]'))
ALTER TABLE [sustainability].[carbon_targets] CHECK CONSTRAINT [CK_carbon_targets_reduction_pct_pct]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK_carbon_targets_target_waste_kg_nonneg]') AND parent_object_id = OBJECT_ID(N'[sustainability].[carbon_targets]'))
ALTER TABLE [sustainability].[carbon_targets]  WITH CHECK ADD  CONSTRAINT [CK_carbon_targets_target_waste_kg_nonneg] CHECK  (([target_waste_kg] IS NULL OR [target_waste_kg]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK_carbon_targets_target_waste_kg_nonneg]') AND parent_object_id = OBJECT_ID(N'[sustainability].[carbon_targets]'))
ALTER TABLE [sustainability].[carbon_targets] CHECK CONSTRAINT [CK_carbon_targets_target_waste_kg_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[sustainability].[tr_carbon_targets_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_carbon_targets_audit] ON [sustainability].[carbon_targets]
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
        VALUES (''carbon_targets'', ''sustainability'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [sustainability].[carbon_targets] ENABLE TRIGGER [tr_carbon_targets_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[sustainability].[TR_carbon_targets_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [sustainability].[TR_carbon_targets_modified_at] ON [sustainability].[carbon_targets] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [sustainability].[carbon_targets] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [sustainability].[carbon_targets] ENABLE TRIGGER [TR_carbon_targets_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[sustainability].[trg_audit_sustainability_carbon_targets]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_sustainability_carbon_targets] ON [sustainability].[carbon_targets]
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
                    ''sustainability.carbon_targets'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [sustainability].[carbon_targets] ENABLE TRIGGER [trg_audit_sustainability_carbon_targets]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[cbam_certificates]') AND type in (N'U'))
BEGIN
CREATE TABLE [sustainability].[cbam_certificates](
	[certificate_id] [uniqueidentifier] NOT NULL,
	[declaration_id] [uniqueidentifier] NOT NULL,
	[purchase_date] [date] NOT NULL,
	[quantity] [decimal](18, 3) NOT NULL,
	[price_per_ton_eur] [decimal](18, 4) NOT NULL,
	[total_eur] [decimal](18, 2) NOT NULL,
	[ets_reference_week] [varchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[purchase_ref] [nvarchar](120) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[department_id] [uniqueidentifier] NULL,
	[is_demo_data] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](128) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](128) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [PK_cbam_certificates] PRIMARY KEY CLUSTERED 
(
	[certificate_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[sustainability].[cbam_certificates]') AND name = N'IX_cbam_cert_declaration')
CREATE NONCLUSTERED INDEX [IX_cbam_cert_declaration] ON [sustainability].[cbam_certificates]
(
	[declaration_id] ASC,
	[purchase_date] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF_cbam_cert_id]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[cbam_certificates] ADD  CONSTRAINT [DF_cbam_cert_id]  DEFAULT (newsequentialid()) FOR [certificate_id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF_cbam_certificates_is_demo_data_udf]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[cbam_certificates] ADD  CONSTRAINT [DF_cbam_certificates_is_demo_data_udf]  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF_cbam_cert_created_at]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[cbam_certificates] ADD  CONSTRAINT [DF_cbam_cert_created_at]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF_cbam_cert_created_by]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[cbam_certificates] ADD  CONSTRAINT [DF_cbam_cert_created_by]  DEFAULT (suser_sname()) FOR [created_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[sustainability].[FK_cbam_cert_decl]') AND parent_object_id = OBJECT_ID(N'[sustainability].[cbam_certificates]'))
ALTER TABLE [sustainability].[cbam_certificates]  WITH CHECK ADD  CONSTRAINT [FK_cbam_cert_decl] FOREIGN KEY([declaration_id])
REFERENCES [sustainability].[cbam_declarations] ([declaration_id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[sustainability].[FK_cbam_cert_decl]') AND parent_object_id = OBJECT_ID(N'[sustainability].[cbam_certificates]'))
ALTER TABLE [sustainability].[cbam_certificates] CHECK CONSTRAINT [FK_cbam_cert_decl]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK_cbam_cert_qty]') AND parent_object_id = OBJECT_ID(N'[sustainability].[cbam_certificates]'))
ALTER TABLE [sustainability].[cbam_certificates]  WITH CHECK ADD  CONSTRAINT [CK_cbam_cert_qty] CHECK  (([quantity]>(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK_cbam_cert_qty]') AND parent_object_id = OBJECT_ID(N'[sustainability].[cbam_certificates]'))
ALTER TABLE [sustainability].[cbam_certificates] CHECK CONSTRAINT [CK_cbam_cert_qty]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK_cbam_certificates_quantity_nonneg]') AND parent_object_id = OBJECT_ID(N'[sustainability].[cbam_certificates]'))
ALTER TABLE [sustainability].[cbam_certificates]  WITH CHECK ADD  CONSTRAINT [CK_cbam_certificates_quantity_nonneg] CHECK  (([quantity]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK_cbam_certificates_quantity_nonneg]') AND parent_object_id = OBJECT_ID(N'[sustainability].[cbam_certificates]'))
ALTER TABLE [sustainability].[cbam_certificates] CHECK CONSTRAINT [CK_cbam_certificates_quantity_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[sustainability].[trg_audit_sustainability_cbam_certificates]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [sustainability].[trg_audit_sustainability_cbam_certificates] ON [sustainability].[cbam_certificates]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''sustainability.cbam_certificates'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [sustainability].[cbam_certificates] ENABLE TRIGGER [trg_audit_sustainability_cbam_certificates]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[cbam_declarations]') AND type in (N'U'))
BEGIN
CREATE TABLE [sustainability].[cbam_declarations](
	[declaration_id] [uniqueidentifier] NOT NULL,
	[declaration_code] [nvarchar](40) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[declaration_period] [varchar](8) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[importer_eori] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[importer_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[submitted_at] [datetime2](7) NULL,
	[submitted_by] [uniqueidentifier] NULL,
	[verified_at] [datetime2](7) NULL,
	[verifier_id] [uniqueidentifier] NULL,
	[submission_ref] [nvarchar](120) COLLATE Modern_Spanish_CI_AS NULL,
	[total_co2e_tons] [decimal](18, 3) NULL,
	[total_certificates] [decimal](18, 3) NULL,
	[notes] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[department_id] [uniqueidentifier] NULL,
	[is_demo_data] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](128) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](128) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [PK_cbam_declarations] PRIMARY KEY CLUSTERED 
(
	[declaration_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_cbam_decl_code] UNIQUE NONCLUSTERED 
(
	[declaration_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_cbam_decl_period_company] UNIQUE NONCLUSTERED 
(
	[declaration_period] ASC,
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[sustainability].[cbam_declarations]') AND name = N'IX_cbam_decl_period_status')
CREATE NONCLUSTERED INDEX [IX_cbam_decl_period_status] ON [sustainability].[cbam_declarations]
(
	[declaration_period] ASC,
	[status] ASC,
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF_cbam_decl_id]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[cbam_declarations] ADD  CONSTRAINT [DF_cbam_decl_id]  DEFAULT (newsequentialid()) FOR [declaration_id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF_cbam_decl_status]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[cbam_declarations] ADD  CONSTRAINT [DF_cbam_decl_status]  DEFAULT (N'DRAFT') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF_cbam_declarations_is_demo_data_udf]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[cbam_declarations] ADD  CONSTRAINT [DF_cbam_declarations_is_demo_data_udf]  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF_cbam_decl_created_at]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[cbam_declarations] ADD  CONSTRAINT [DF_cbam_decl_created_at]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF_cbam_decl_created_by]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[cbam_declarations] ADD  CONSTRAINT [DF_cbam_decl_created_by]  DEFAULT (suser_sname()) FOR [created_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK_cbam_decl_status]') AND parent_object_id = OBJECT_ID(N'[sustainability].[cbam_declarations]'))
ALTER TABLE [sustainability].[cbam_declarations]  WITH CHECK ADD  CONSTRAINT [CK_cbam_decl_status] CHECK  (([status]=N'REJECTED' OR [status]=N'VERIFIED' OR [status]=N'SUBMITTED' OR [status]=N'DRAFT'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK_cbam_decl_status]') AND parent_object_id = OBJECT_ID(N'[sustainability].[cbam_declarations]'))
ALTER TABLE [sustainability].[cbam_declarations] CHECK CONSTRAINT [CK_cbam_decl_status]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[sustainability].[trg_audit_sustainability_cbam_declarations]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [sustainability].[trg_audit_sustainability_cbam_declarations] ON [sustainability].[cbam_declarations]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''sustainability.cbam_declarations'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [sustainability].[cbam_declarations] ENABLE TRIGGER [trg_audit_sustainability_cbam_declarations]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[cbam_embedded_emissions]') AND type in (N'U'))
BEGIN
CREATE TABLE [sustainability].[cbam_embedded_emissions](
	[emission_id] [uniqueidentifier] NOT NULL,
	[declaration_id] [uniqueidentifier] NOT NULL,
	[purchase_order_id] [uniqueidentifier] NULL,
	[cn_code] [varchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](400) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[country_origin] [nvarchar](2) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[supplier_id] [uniqueidentifier] NULL,
	[supplier_installation_id] [nvarchar](120) COLLATE Modern_Spanish_CI_AS NULL,
	[quantity_tons] [decimal](18, 3) NOT NULL,
	[direct_emissions] [decimal](18, 3) NOT NULL,
	[indirect_emissions] [decimal](18, 3) NULL,
	[total_emissions] [decimal](18, 3) NOT NULL,
	[emission_factor_used] [decimal](18, 6) NULL,
	[factor_method] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[verification_status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[department_id] [uniqueidentifier] NULL,
	[is_demo_data] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](128) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](128) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [PK_cbam_embedded_emissions] PRIMARY KEY CLUSTERED 
(
	[emission_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[sustainability].[cbam_embedded_emissions]') AND name = N'IX_cbam_em_declaration')
CREATE NONCLUSTERED INDEX [IX_cbam_em_declaration] ON [sustainability].[cbam_embedded_emissions]
(
	[declaration_id] ASC
)
INCLUDE([cn_code],[country_origin],[total_emissions]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[sustainability].[cbam_embedded_emissions]') AND name = N'IX_cbam_em_supplier')
CREATE NONCLUSTERED INDEX [IX_cbam_em_supplier] ON [sustainability].[cbam_embedded_emissions]
(
	[supplier_id] ASC,
	[country_origin] ASC
)
WHERE ([supplier_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF_cbam_em_id]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[cbam_embedded_emissions] ADD  CONSTRAINT [DF_cbam_em_id]  DEFAULT (newsequentialid()) FOR [emission_id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF_cbam_em_verif]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[cbam_embedded_emissions] ADD  CONSTRAINT [DF_cbam_em_verif]  DEFAULT (N'PENDING') FOR [verification_status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF_cbam_embedded_emissions_is_demo_data_udf]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[cbam_embedded_emissions] ADD  CONSTRAINT [DF_cbam_embedded_emissions_is_demo_data_udf]  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF_cbam_em_created_at]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[cbam_embedded_emissions] ADD  CONSTRAINT [DF_cbam_em_created_at]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF_cbam_em_created_by]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[cbam_embedded_emissions] ADD  CONSTRAINT [DF_cbam_em_created_by]  DEFAULT (suser_sname()) FOR [created_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[sustainability].[FK_cbam_emissions_decl]') AND parent_object_id = OBJECT_ID(N'[sustainability].[cbam_embedded_emissions]'))
ALTER TABLE [sustainability].[cbam_embedded_emissions]  WITH CHECK ADD  CONSTRAINT [FK_cbam_emissions_decl] FOREIGN KEY([declaration_id])
REFERENCES [sustainability].[cbam_declarations] ([declaration_id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[sustainability].[FK_cbam_emissions_decl]') AND parent_object_id = OBJECT_ID(N'[sustainability].[cbam_embedded_emissions]'))
ALTER TABLE [sustainability].[cbam_embedded_emissions] CHECK CONSTRAINT [FK_cbam_emissions_decl]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK_cbam_em_factor_method]') AND parent_object_id = OBJECT_ID(N'[sustainability].[cbam_embedded_emissions]'))
ALTER TABLE [sustainability].[cbam_embedded_emissions]  WITH CHECK ADD  CONSTRAINT [CK_cbam_em_factor_method] CHECK  (([factor_method]=N'TRANSITIONAL' OR [factor_method]=N'DEFAULT' OR [factor_method]=N'ACTUAL'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK_cbam_em_factor_method]') AND parent_object_id = OBJECT_ID(N'[sustainability].[cbam_embedded_emissions]'))
ALTER TABLE [sustainability].[cbam_embedded_emissions] CHECK CONSTRAINT [CK_cbam_em_factor_method]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK_cbam_em_qty]') AND parent_object_id = OBJECT_ID(N'[sustainability].[cbam_embedded_emissions]'))
ALTER TABLE [sustainability].[cbam_embedded_emissions]  WITH CHECK ADD  CONSTRAINT [CK_cbam_em_qty] CHECK  (([quantity_tons]>(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK_cbam_em_qty]') AND parent_object_id = OBJECT_ID(N'[sustainability].[cbam_embedded_emissions]'))
ALTER TABLE [sustainability].[cbam_embedded_emissions] CHECK CONSTRAINT [CK_cbam_em_qty]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK_cbam_em_verif]') AND parent_object_id = OBJECT_ID(N'[sustainability].[cbam_embedded_emissions]'))
ALTER TABLE [sustainability].[cbam_embedded_emissions]  WITH CHECK ADD  CONSTRAINT [CK_cbam_em_verif] CHECK  (([verification_status]=N'REJECTED' OR [verification_status]=N'VERIFIED' OR [verification_status]=N'PENDING'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK_cbam_em_verif]') AND parent_object_id = OBJECT_ID(N'[sustainability].[cbam_embedded_emissions]'))
ALTER TABLE [sustainability].[cbam_embedded_emissions] CHECK CONSTRAINT [CK_cbam_em_verif]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK_cbam_emissions_quantity_tons_nonneg]') AND parent_object_id = OBJECT_ID(N'[sustainability].[cbam_embedded_emissions]'))
ALTER TABLE [sustainability].[cbam_embedded_emissions]  WITH CHECK ADD  CONSTRAINT [CK_cbam_emissions_quantity_tons_nonneg] CHECK  (([quantity_tons]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK_cbam_emissions_quantity_tons_nonneg]') AND parent_object_id = OBJECT_ID(N'[sustainability].[cbam_embedded_emissions]'))
ALTER TABLE [sustainability].[cbam_embedded_emissions] CHECK CONSTRAINT [CK_cbam_emissions_quantity_tons_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[sustainability].[trg_audit_sustainability_cbam_embedded_emissions]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [sustainability].[trg_audit_sustainability_cbam_embedded_emissions] ON [sustainability].[cbam_embedded_emissions]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''sustainability.cbam_embedded_emissions'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [sustainability].[cbam_embedded_emissions] ENABLE TRIGGER [trg_audit_sustainability_cbam_embedded_emissions]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[consumption_records]') AND type in (N'U'))
BEGIN
CREATE TABLE [sustainability].[consumption_records](
	[id] [uniqueidentifier] NOT NULL,
	[period_month] [date] NOT NULL,
	[factor_id] [uniqueidentifier] NOT NULL,
	[quantity_consumed] [decimal](15, 4) NOT NULL,
	[co2_kg_calculated] [decimal](15, 4) NULL,
	[cost_eur] [decimal](12, 4) NULL,
	[source_document] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[notes] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [uniqueidentifier] NOT NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_consumption] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[sustainability].[consumption_records]') AND name = N'ix_cons_company')
CREATE NONCLUSTERED INDEX [ix_cons_company] ON [sustainability].[consumption_records]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[sustainability].[consumption_records]') AND name = N'ix_cons_period')
CREATE NONCLUSTERED INDEX [ix_cons_period] ON [sustainability].[consumption_records]
(
	[period_month] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[sustainability].[consumption_records]') AND name = N'IX_consumption_records_created_by')
CREATE NONCLUSTERED INDEX [IX_consumption_records_created_by] ON [sustainability].[consumption_records]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[sustainability].[consumption_records]') AND name = N'IX_consumption_records_factor_id')
CREATE NONCLUSTERED INDEX [IX_consumption_records_factor_id] ON [sustainability].[consumption_records]
(
	[factor_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__consumption___id__74E42A3D]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[consumption_records] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__consumpti__creat__75D84E76]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[consumption_records] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__consumpti__is_ac__76CC72AF]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[consumption_records] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__consumpti__modif__568CEDAB]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[consumption_records] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__consumpti__is_de__3A3C5E6E]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[consumption_records] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[sustainability].[fk_cons_created]') AND parent_object_id = OBJECT_ID(N'[sustainability].[consumption_records]'))
ALTER TABLE [sustainability].[consumption_records]  WITH CHECK ADD  CONSTRAINT [fk_cons_created] FOREIGN KEY([created_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[sustainability].[fk_cons_created]') AND parent_object_id = OBJECT_ID(N'[sustainability].[consumption_records]'))
ALTER TABLE [sustainability].[consumption_records] CHECK CONSTRAINT [fk_cons_created]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[sustainability].[fk_cons_factor]') AND parent_object_id = OBJECT_ID(N'[sustainability].[consumption_records]'))
ALTER TABLE [sustainability].[consumption_records]  WITH CHECK ADD  CONSTRAINT [fk_cons_factor] FOREIGN KEY([factor_id])
REFERENCES [sustainability].[emission_factors] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[sustainability].[fk_cons_factor]') AND parent_object_id = OBJECT_ID(N'[sustainability].[consumption_records]'))
ALTER TABLE [sustainability].[consumption_records] CHECK CONSTRAINT [fk_cons_factor]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[sustainability].[FK_sustainability_consumption_records_company]') AND parent_object_id = OBJECT_ID(N'[sustainability].[consumption_records]'))
ALTER TABLE [sustainability].[consumption_records]  WITH CHECK ADD  CONSTRAINT [FK_sustainability_consumption_records_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[sustainability].[FK_sustainability_consumption_records_company]') AND parent_object_id = OBJECT_ID(N'[sustainability].[consumption_records]'))
ALTER TABLE [sustainability].[consumption_records] CHECK CONSTRAINT [FK_sustainability_consumption_records_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CHK_sustainability_consumption_records_quantity_consumed_nn]') AND parent_object_id = OBJECT_ID(N'[sustainability].[consumption_records]'))
ALTER TABLE [sustainability].[consumption_records]  WITH CHECK ADD  CONSTRAINT [CHK_sustainability_consumption_records_quantity_consumed_nn] CHECK  (([quantity_consumed]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CHK_sustainability_consumption_records_quantity_consumed_nn]') AND parent_object_id = OBJECT_ID(N'[sustainability].[consumption_records]'))
ALTER TABLE [sustainability].[consumption_records] CHECK CONSTRAINT [CHK_sustainability_consumption_records_quantity_consumed_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK_sust_consumption_cost_nonneg]') AND parent_object_id = OBJECT_ID(N'[sustainability].[consumption_records]'))
ALTER TABLE [sustainability].[consumption_records]  WITH CHECK ADD  CONSTRAINT [CK_sust_consumption_cost_nonneg] CHECK  (([cost_eur] IS NULL OR [cost_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK_sust_consumption_cost_nonneg]') AND parent_object_id = OBJECT_ID(N'[sustainability].[consumption_records]'))
ALTER TABLE [sustainability].[consumption_records] CHECK CONSTRAINT [CK_sust_consumption_cost_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[sustainability].[tr_consumption_records_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_consumption_records_audit] ON [sustainability].[consumption_records]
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
        VALUES (''consumption_records'', ''sustainability'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [sustainability].[consumption_records] ENABLE TRIGGER [tr_consumption_records_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[sustainability].[TR_consumption_records_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [sustainability].[TR_consumption_records_modified_at] ON [sustainability].[consumption_records] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [sustainability].[consumption_records] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [sustainability].[consumption_records] ENABLE TRIGGER [TR_consumption_records_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[sustainability].[trg_audit_sustainability_consumption_records]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_sustainability_consumption_records] ON [sustainability].[consumption_records]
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
                    ''sustainability.consumption_records'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [sustainability].[consumption_records] ENABLE TRIGGER [trg_audit_sustainability_consumption_records]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[emission_factors]') AND type in (N'U'))
BEGIN
CREATE TABLE [sustainability].[emission_factors](
	[id] [uniqueidentifier] NOT NULL,
	[factor_code] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[factor_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[category] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[unit] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[co2_kg_per_unit] [decimal](12, 6) NOT NULL,
	[source] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[valid_from] [date] NOT NULL,
	[valid_to] [date] NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_emission_factors] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_ef_code] UNIQUE NONCLUSTERED 
(
	[factor_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__emission_fac__id__701F7520]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[emission_factors] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__emission___is_ac__71139959]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[emission_factors] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__emission___creat__0076A3D1]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[emission_factors] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__emission___modif__483ECE54]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[emission_factors] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__emission___is_de__3B3082A7]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[emission_factors] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[ck_ef_category]') AND parent_object_id = OBJECT_ID(N'[sustainability].[emission_factors]'))
ALTER TABLE [sustainability].[emission_factors]  WITH CHECK ADD  CONSTRAINT [ck_ef_category] CHECK  (([category]='otro' OR [category]='reciclaje_kg' OR [category]='residuo_kg' OR [category]='aluminio_kg' OR [category]='acero_kg' OR [category]='transporte_km' OR [category]='agua' OR [category]='gasoil' OR [category]='gas_natural' OR [category]='electricidad'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[ck_ef_category]') AND parent_object_id = OBJECT_ID(N'[sustainability].[emission_factors]'))
ALTER TABLE [sustainability].[emission_factors] CHECK CONSTRAINT [ck_ef_category]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[sustainability].[tr_emission_factors_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_emission_factors_audit] ON [sustainability].[emission_factors]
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
        VALUES (''emission_factors'', ''sustainability'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [sustainability].[emission_factors] ENABLE TRIGGER [tr_emission_factors_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[sustainability].[TR_emission_factors_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [sustainability].[TR_emission_factors_modified_at] ON [sustainability].[emission_factors] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [sustainability].[emission_factors] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [sustainability].[emission_factors] ENABLE TRIGGER [TR_emission_factors_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[sustainability].[trg_audit_sustainability_emission_factors]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_sustainability_emission_factors] ON [sustainability].[emission_factors]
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
                    ''sustainability.emission_factors'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [sustainability].[emission_factors] ENABLE TRIGGER [trg_audit_sustainability_emission_factors]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[energy_readings]') AND type in (N'U'))
BEGIN
CREATE TABLE [sustainability].[energy_readings](
	[reading_id] [bigint] IDENTITY(1,1) NOT NULL,
	[area_name] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[energy_source] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[kwh_consumed] [decimal](12, 4) NOT NULL,
	[peak_kw] [decimal](10, 4) NULL,
	[cost_eur] [decimal](10, 4) NULL,
	[shift_date] [date] NOT NULL,
	[shift_number] [tinyint] NULL,
	[measured_at] [datetime2](7) NOT NULL,
	[machine_id] [uniqueidentifier] NULL,
	[created_at] [datetime2](7) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
	[energy_source_id] [uniqueidentifier] NULL,
PRIMARY KEY CLUSTERED 
(
	[reading_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF, DATA_COMPRESSION = ROW) ON [PRIMARY]
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[sustainability].[energy_readings]') AND name = N'IX_energy_date')
CREATE NONCLUSTERED INDEX [IX_energy_date] ON [sustainability].[energy_readings]
(
	[shift_date] ASC,
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[sustainability].[energy_readings]') AND name = N'IX_energy_machine')
CREATE NONCLUSTERED INDEX [IX_energy_machine] ON [sustainability].[energy_readings]
(
	[machine_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[sustainability].[energy_readings]') AND name = N'IX_energy_readings_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_energy_readings_company_id_fk] ON [sustainability].[energy_readings]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[sustainability].[energy_readings]') AND name = N'IX_energy_source')
CREATE NONCLUSTERED INDEX [IX_energy_source] ON [sustainability].[energy_readings]
(
	[energy_source] ASC,
	[shift_date] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__energy_re__shift__1CA802D4]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[energy_readings] ADD  DEFAULT ((1)) FOR [shift_number]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__energy_re__measu__1E904B46]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[energy_readings] ADD  DEFAULT (sysutcdatetime()) FOR [measured_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__energy_re__creat__016AC80A]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[energy_readings] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__energy_re__modif__18F9CF86]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[energy_readings] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__energy_re__is_de__3C24A6E0]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[energy_readings] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[sustainability].[FK_energy_readings_machine_id]') AND parent_object_id = OBJECT_ID(N'[sustainability].[energy_readings]'))
ALTER TABLE [sustainability].[energy_readings]  WITH CHECK ADD  CONSTRAINT [FK_energy_readings_machine_id] FOREIGN KEY([machine_id])
REFERENCES [master].[machines] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[sustainability].[FK_energy_readings_machine_id]') AND parent_object_id = OBJECT_ID(N'[sustainability].[energy_readings]'))
ALTER TABLE [sustainability].[energy_readings] CHECK CONSTRAINT [FK_energy_readings_machine_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[sustainability].[FK_sustainability_energy_readings_company]') AND parent_object_id = OBJECT_ID(N'[sustainability].[energy_readings]'))
ALTER TABLE [sustainability].[energy_readings]  WITH CHECK ADD  CONSTRAINT [FK_sustainability_energy_readings_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[sustainability].[FK_sustainability_energy_readings_company]') AND parent_object_id = OBJECT_ID(N'[sustainability].[energy_readings]'))
ALTER TABLE [sustainability].[energy_readings] CHECK CONSTRAINT [FK_sustainability_energy_readings_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK__energy_re__energ__1BB3DE9B]') AND parent_object_id = OBJECT_ID(N'[sustainability].[energy_readings]'))
ALTER TABLE [sustainability].[energy_readings]  WITH CHECK ADD CHECK  (([energy_source]='OTHER' OR [energy_source]='SOLAR' OR [energy_source]='STEAM' OR [energy_source]='COMPRESSED_AIR' OR [energy_source]='DIESEL' OR [energy_source]='GAS' OR [energy_source]='ELECTRICITY'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK_sust_energy_cost_nonneg]') AND parent_object_id = OBJECT_ID(N'[sustainability].[energy_readings]'))
ALTER TABLE [sustainability].[energy_readings]  WITH CHECK ADD  CONSTRAINT [CK_sust_energy_cost_nonneg] CHECK  (([cost_eur] IS NULL OR [cost_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK_sust_energy_cost_nonneg]') AND parent_object_id = OBJECT_ID(N'[sustainability].[energy_readings]'))
ALTER TABLE [sustainability].[energy_readings] CHECK CONSTRAINT [CK_sust_energy_cost_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[sustainability].[tr_energy_readings_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_energy_readings_audit] ON [sustainability].[energy_readings]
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
        VALUES (''energy_readings'', ''sustainability'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [sustainability].[energy_readings] ENABLE TRIGGER [tr_energy_readings_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[sustainability].[TR_energy_readings_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [sustainability].[TR_energy_readings_modified_at] ON [sustainability].[energy_readings] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [sustainability].[energy_readings] t
        INNER JOIN inserted i ON i.[reading_id] = t.[reading_id];
    END
END' 
GO
ALTER TABLE [sustainability].[energy_readings] ENABLE TRIGGER [TR_energy_readings_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[sustainability].[trg_audit_sustainability_energy_readings]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_sustainability_energy_readings] ON [sustainability].[energy_readings]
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
                    ''sustainability.energy_readings'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [sustainability].[energy_readings] ENABLE TRIGGER [trg_audit_sustainability_energy_readings]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[gri_disclosures]') AND type in (N'U'))
BEGIN
CREATE TABLE [sustainability].[gri_disclosures](
	[id] [uniqueidentifier] NOT NULL,
	[gri_standard] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[disclosure_number] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[disclosure_title] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[category] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[topic] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[reporting_period_start] [datetime2](7) NULL,
	[reporting_period_end] [datetime2](7) NULL,
	[value_text] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[value_numeric] [decimal](18, 4) NULL,
	[unit] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[data_source] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[verified] [bit] NULL,
	[verified_by] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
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
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[sustainability].[gri_disclosures]') AND name = N'IX_gri_category')
CREATE NONCLUSTERED INDEX [IX_gri_category] ON [sustainability].[gri_disclosures]
(
	[category] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[sustainability].[gri_disclosures]') AND name = N'IX_gri_period')
CREATE NONCLUSTERED INDEX [IX_gri_period] ON [sustainability].[gri_disclosures]
(
	[reporting_period_start] ASC,
	[reporting_period_end] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[sustainability].[gri_disclosures]') AND name = N'IX_gri_standard')
CREATE NONCLUSTERED INDEX [IX_gri_standard] ON [sustainability].[gri_disclosures]
(
	[gri_standard] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__gri_disclosu__id__6E62E08E]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[gri_disclosures] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__gri_discl__verif__704B2900]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[gri_disclosures] ADD  DEFAULT ((0)) FOR [verified]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__gri_discl__is_ac__713F4D39]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[gri_disclosures] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__gri_discl__creat__72337172]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[gri_disclosures] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__gri_discl__modif__456261A9]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[gri_disclosures] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__gri_discl__is_de__3D18CB19]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[gri_disclosures] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK__gri_discl__categ__6F5704C7]') AND parent_object_id = OBJECT_ID(N'[sustainability].[gri_disclosures]'))
ALTER TABLE [sustainability].[gri_disclosures]  WITH CHECK ADD CHECK  (([category]='social' OR [category]='environmental' OR [category]='economic' OR [category]='universal'))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[sustainability].[tr_gri_disclosures_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_gri_disclosures_audit] ON [sustainability].[gri_disclosures]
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
        VALUES (''gri_disclosures'', ''sustainability'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [sustainability].[gri_disclosures] ENABLE TRIGGER [tr_gri_disclosures_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[sustainability].[TR_gri_disclosures_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [sustainability].[TR_gri_disclosures_modified_at] ON [sustainability].[gri_disclosures] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [sustainability].[gri_disclosures] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [sustainability].[gri_disclosures] ENABLE TRIGGER [TR_gri_disclosures_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[sustainability].[trg_audit_sustainability_gri_disclosures]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_sustainability_gri_disclosures] ON [sustainability].[gri_disclosures]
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
                    ''sustainability.gri_disclosures'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [sustainability].[gri_disclosures] ENABLE TRIGGER [trg_audit_sustainability_gri_disclosures]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[gri_reports]') AND type in (N'U'))
BEGIN
CREATE TABLE [sustainability].[gri_reports](
	[id] [uniqueidentifier] NOT NULL,
	[report_code] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[report_year] [int] NOT NULL,
	[title] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[gri_option] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[report_file_path] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[approved_by] [uniqueidentifier] NULL,
	[approved_at] [datetime2](7) NULL,
	[published_at] [datetime2](7) NULL,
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
	[report_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[sustainability].[gri_reports]') AND name = N'IX_gri_reports_approved_by_fk')
CREATE NONCLUSTERED INDEX [IX_gri_reports_approved_by_fk] ON [sustainability].[gri_reports]
(
	[approved_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__gri_reports__id__76040256]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[gri_reports] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__gri_repor__gri_o__76F8268F]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[gri_reports] ADD  DEFAULT ('referenced') FOR [gri_option]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__gri_repor__statu__78E06F01]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[gri_reports] ADD  DEFAULT ('borrador') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__gri_repor__is_ac__7AC8B773]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[gri_reports] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__gri_repor__creat__7BBCDBAC]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[gri_reports] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__gri_repor__modif__578111E4]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[gri_reports] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__gri_repor__is_de__3E0CEF52]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[gri_reports] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[sustainability].[FK_gri_reports_approved_by]') AND parent_object_id = OBJECT_ID(N'[sustainability].[gri_reports]'))
ALTER TABLE [sustainability].[gri_reports]  WITH CHECK ADD  CONSTRAINT [FK_gri_reports_approved_by] FOREIGN KEY([approved_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[sustainability].[FK_gri_reports_approved_by]') AND parent_object_id = OBJECT_ID(N'[sustainability].[gri_reports]'))
ALTER TABLE [sustainability].[gri_reports] CHECK CONSTRAINT [FK_gri_reports_approved_by]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK__gri_repor__gri_o__77EC4AC8]') AND parent_object_id = OBJECT_ID(N'[sustainability].[gri_reports]'))
ALTER TABLE [sustainability].[gri_reports]  WITH CHECK ADD CHECK  (([gri_option]='referenced' OR [gri_option]='in_accordance_with'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK__gri_repor__statu__79D4933A]') AND parent_object_id = OBJECT_ID(N'[sustainability].[gri_reports]'))
ALTER TABLE [sustainability].[gri_reports]  WITH CHECK ADD CHECK  (([status]='publicado' OR [status]='revision' OR [status]='borrador'))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[sustainability].[tr_gri_reports_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_gri_reports_audit] ON [sustainability].[gri_reports]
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
        VALUES (''gri_reports'', ''sustainability'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [sustainability].[gri_reports] ENABLE TRIGGER [tr_gri_reports_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[sustainability].[TR_gri_reports_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [sustainability].[TR_gri_reports_modified_at] ON [sustainability].[gri_reports] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [sustainability].[gri_reports] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [sustainability].[gri_reports] ENABLE TRIGGER [TR_gri_reports_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[sustainability].[trg_audit_sustainability_gri_reports]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_sustainability_gri_reports] ON [sustainability].[gri_reports]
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
                    ''sustainability.gri_reports'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [sustainability].[gri_reports] ENABLE TRIGGER [trg_audit_sustainability_gri_reports]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[product_carbon_footprint]') AND type in (N'U'))
BEGIN
CREATE TABLE [sustainability].[product_carbon_footprint](
	[id] [uniqueidentifier] NOT NULL,
	[die_id] [uniqueidentifier] NULL,
	[product_id] [uniqueidentifier] NULL,
	[production_order_id] [uniqueidentifier] NULL,
	[calculation_date] [date] NOT NULL,
	[material_co2_kg] [decimal](12, 4) NULL,
	[energy_co2_kg] [decimal](12, 4) NULL,
	[transport_co2_kg] [decimal](12, 4) NULL,
	[waste_co2_kg] [decimal](12, 4) NULL,
	[recycling_credit_kg] [decimal](12, 4) NULL,
	[total_co2_kg] [decimal](12, 4) NULL,
	[co2_per_piece_kg] [decimal](12, 6) NULL,
	[pieces_produced] [int] NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_pcf] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[sustainability].[product_carbon_footprint]') AND name = N'ix_pcf_die')
CREATE NONCLUSTERED INDEX [ix_pcf_die] ON [sustainability].[product_carbon_footprint]
(
	[die_id] ASC
)
WHERE ([die_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[sustainability].[product_carbon_footprint]') AND name = N'IX_product_carbon_footprint_product_id')
CREATE NONCLUSTERED INDEX [IX_product_carbon_footprint_product_id] ON [sustainability].[product_carbon_footprint]
(
	[product_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[sustainability].[product_carbon_footprint]') AND name = N'IX_product_carbon_footprint_production_order_id_fk')
CREATE NONCLUSTERED INDEX [IX_product_carbon_footprint_production_order_id_fk] ON [sustainability].[product_carbon_footprint]
(
	[production_order_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__product_carb__id__7C854C05]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[product_carbon_footprint] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__product_c__calcu__7D79703E]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[product_carbon_footprint] ADD  DEFAULT (CONVERT([date],getdate())) FOR [calculation_date]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__product_c__creat__7E6D9477]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[product_carbon_footprint] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__product_c__modif__66C35574]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[product_carbon_footprint] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__product_c__is_de__3F01138B]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[product_carbon_footprint] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[sustainability].[fk_pcf_die]') AND parent_object_id = OBJECT_ID(N'[sustainability].[product_carbon_footprint]'))
ALTER TABLE [sustainability].[product_carbon_footprint]  WITH CHECK ADD  CONSTRAINT [fk_pcf_die] FOREIGN KEY([die_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[sustainability].[fk_pcf_die]') AND parent_object_id = OBJECT_ID(N'[sustainability].[product_carbon_footprint]'))
ALTER TABLE [sustainability].[product_carbon_footprint] CHECK CONSTRAINT [fk_pcf_die]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[sustainability].[fk_pcf_product]') AND parent_object_id = OBJECT_ID(N'[sustainability].[product_carbon_footprint]'))
ALTER TABLE [sustainability].[product_carbon_footprint]  WITH CHECK ADD  CONSTRAINT [fk_pcf_product] FOREIGN KEY([product_id])
REFERENCES [engineering].[products] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[sustainability].[fk_pcf_product]') AND parent_object_id = OBJECT_ID(N'[sustainability].[product_carbon_footprint]'))
ALTER TABLE [sustainability].[product_carbon_footprint] CHECK CONSTRAINT [fk_pcf_product]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[sustainability].[FK_product_carbon_footprint_production_order_id]') AND parent_object_id = OBJECT_ID(N'[sustainability].[product_carbon_footprint]'))
ALTER TABLE [sustainability].[product_carbon_footprint]  WITH CHECK ADD  CONSTRAINT [FK_product_carbon_footprint_production_order_id] FOREIGN KEY([production_order_id])
REFERENCES [production].[production_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[sustainability].[FK_product_carbon_footprint_production_order_id]') AND parent_object_id = OBJECT_ID(N'[sustainability].[product_carbon_footprint]'))
ALTER TABLE [sustainability].[product_carbon_footprint] CHECK CONSTRAINT [FK_product_carbon_footprint_production_order_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CHK_sustainability_product_carbon_footprint_total_co2_kg_nn]') AND parent_object_id = OBJECT_ID(N'[sustainability].[product_carbon_footprint]'))
ALTER TABLE [sustainability].[product_carbon_footprint]  WITH CHECK ADD  CONSTRAINT [CHK_sustainability_product_carbon_footprint_total_co2_kg_nn] CHECK  (([total_co2_kg]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CHK_sustainability_product_carbon_footprint_total_co2_kg_nn]') AND parent_object_id = OBJECT_ID(N'[sustainability].[product_carbon_footprint]'))
ALTER TABLE [sustainability].[product_carbon_footprint] CHECK CONSTRAINT [CHK_sustainability_product_carbon_footprint_total_co2_kg_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK_product_carbon_footprint_co2_per_piece_kg_nonneg]') AND parent_object_id = OBJECT_ID(N'[sustainability].[product_carbon_footprint]'))
ALTER TABLE [sustainability].[product_carbon_footprint]  WITH CHECK ADD  CONSTRAINT [CK_product_carbon_footprint_co2_per_piece_kg_nonneg] CHECK  (([co2_per_piece_kg] IS NULL OR [co2_per_piece_kg]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK_product_carbon_footprint_co2_per_piece_kg_nonneg]') AND parent_object_id = OBJECT_ID(N'[sustainability].[product_carbon_footprint]'))
ALTER TABLE [sustainability].[product_carbon_footprint] CHECK CONSTRAINT [CK_product_carbon_footprint_co2_per_piece_kg_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK_product_carbon_footprint_energy_co2_kg_nonneg]') AND parent_object_id = OBJECT_ID(N'[sustainability].[product_carbon_footprint]'))
ALTER TABLE [sustainability].[product_carbon_footprint]  WITH CHECK ADD  CONSTRAINT [CK_product_carbon_footprint_energy_co2_kg_nonneg] CHECK  (([energy_co2_kg] IS NULL OR [energy_co2_kg]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK_product_carbon_footprint_energy_co2_kg_nonneg]') AND parent_object_id = OBJECT_ID(N'[sustainability].[product_carbon_footprint]'))
ALTER TABLE [sustainability].[product_carbon_footprint] CHECK CONSTRAINT [CK_product_carbon_footprint_energy_co2_kg_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK_product_carbon_footprint_material_co2_kg_nonneg]') AND parent_object_id = OBJECT_ID(N'[sustainability].[product_carbon_footprint]'))
ALTER TABLE [sustainability].[product_carbon_footprint]  WITH CHECK ADD  CONSTRAINT [CK_product_carbon_footprint_material_co2_kg_nonneg] CHECK  (([material_co2_kg] IS NULL OR [material_co2_kg]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK_product_carbon_footprint_material_co2_kg_nonneg]') AND parent_object_id = OBJECT_ID(N'[sustainability].[product_carbon_footprint]'))
ALTER TABLE [sustainability].[product_carbon_footprint] CHECK CONSTRAINT [CK_product_carbon_footprint_material_co2_kg_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK_product_carbon_footprint_recycling_credit_kg_nonneg]') AND parent_object_id = OBJECT_ID(N'[sustainability].[product_carbon_footprint]'))
ALTER TABLE [sustainability].[product_carbon_footprint]  WITH CHECK ADD  CONSTRAINT [CK_product_carbon_footprint_recycling_credit_kg_nonneg] CHECK  (([recycling_credit_kg] IS NULL OR [recycling_credit_kg]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK_product_carbon_footprint_recycling_credit_kg_nonneg]') AND parent_object_id = OBJECT_ID(N'[sustainability].[product_carbon_footprint]'))
ALTER TABLE [sustainability].[product_carbon_footprint] CHECK CONSTRAINT [CK_product_carbon_footprint_recycling_credit_kg_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK_product_carbon_footprint_transport_co2_kg_nonneg]') AND parent_object_id = OBJECT_ID(N'[sustainability].[product_carbon_footprint]'))
ALTER TABLE [sustainability].[product_carbon_footprint]  WITH CHECK ADD  CONSTRAINT [CK_product_carbon_footprint_transport_co2_kg_nonneg] CHECK  (([transport_co2_kg] IS NULL OR [transport_co2_kg]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK_product_carbon_footprint_transport_co2_kg_nonneg]') AND parent_object_id = OBJECT_ID(N'[sustainability].[product_carbon_footprint]'))
ALTER TABLE [sustainability].[product_carbon_footprint] CHECK CONSTRAINT [CK_product_carbon_footprint_transport_co2_kg_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK_product_carbon_footprint_waste_co2_kg_nonneg]') AND parent_object_id = OBJECT_ID(N'[sustainability].[product_carbon_footprint]'))
ALTER TABLE [sustainability].[product_carbon_footprint]  WITH CHECK ADD  CONSTRAINT [CK_product_carbon_footprint_waste_co2_kg_nonneg] CHECK  (([waste_co2_kg] IS NULL OR [waste_co2_kg]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK_product_carbon_footprint_waste_co2_kg_nonneg]') AND parent_object_id = OBJECT_ID(N'[sustainability].[product_carbon_footprint]'))
ALTER TABLE [sustainability].[product_carbon_footprint] CHECK CONSTRAINT [CK_product_carbon_footprint_waste_co2_kg_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[sustainability].[tr_product_carbon_footprint_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_product_carbon_footprint_audit] ON [sustainability].[product_carbon_footprint]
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
        VALUES (''product_carbon_footprint'', ''sustainability'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [sustainability].[product_carbon_footprint] ENABLE TRIGGER [tr_product_carbon_footprint_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[sustainability].[TR_product_carbon_footprint_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [sustainability].[TR_product_carbon_footprint_modified_at] ON [sustainability].[product_carbon_footprint] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [sustainability].[product_carbon_footprint] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [sustainability].[product_carbon_footprint] ENABLE TRIGGER [TR_product_carbon_footprint_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[sustainability].[trg_audit_sustainability_product_carbon_footprint]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_sustainability_product_carbon_footprint] ON [sustainability].[product_carbon_footprint]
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
                    ''sustainability.product_carbon_footprint'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [sustainability].[product_carbon_footprint] ENABLE TRIGGER [trg_audit_sustainability_product_carbon_footprint]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[supplier_esg_scores]') AND type in (N'U'))
BEGIN
CREATE TABLE [sustainability].[supplier_esg_scores](
	[esg_id] [int] IDENTITY(1,1) NOT NULL,
	[supplier_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[assessment_year] [int] NOT NULL,
	[environmental_score] [decimal](5, 2) NULL,
	[social_score] [decimal](5, 2) NULL,
	[governance_score] [decimal](5, 2) NULL,
	[overall_esg]  AS (CONVERT([decimal](5,2),((isnull([environmental_score],(0))+isnull([social_score],(0)))+isnull([governance_score],(0)))/(3.0))) PERSISTED,
	[has_iso14001] [bit] NULL,
	[has_iso50001] [bit] NULL,
	[has_ecodesign] [bit] NULL,
	[carbon_disclosure] [bit] NULL,
	[risk_level] [nvarchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[assessment_method] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[notes] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[assessed_by] [int] NULL,
	[assessed_at] [datetime2](7) NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[supplier_id] [uniqueidentifier] NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[esg_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF, DATA_COMPRESSION = PAGE) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[sustainability].[supplier_esg_scores]') AND name = N'UQ_supplier_esg_year')
CREATE UNIQUE NONCLUSTERED INDEX [UQ_supplier_esg_year] ON [sustainability].[supplier_esg_scores]
(
	[supplier_id] ASC,
	[assessment_year] ASC
)
WHERE ([supplier_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__supplier___has_i__2AF6222B]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[supplier_esg_scores] ADD  DEFAULT ((0)) FOR [has_iso14001]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__supplier___has_i__2BEA4664]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[supplier_esg_scores] ADD  DEFAULT ((0)) FOR [has_iso50001]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__supplier___has_e__2CDE6A9D]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[supplier_esg_scores] ADD  DEFAULT ((0)) FOR [has_ecodesign]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__supplier___carbo__2DD28ED6]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[supplier_esg_scores] ADD  DEFAULT ((0)) FOR [carbon_disclosure]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__supplier___risk___2EC6B30F]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[supplier_esg_scores] ADD  DEFAULT ('MEDIUM') FOR [risk_level]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__supplier___asses__30AEFB81]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[supplier_esg_scores] ADD  DEFAULT (sysutcdatetime()) FOR [assessed_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__supplier___creat__025EEC43]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[supplier_esg_scores] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__supplier___modif__41FBE519]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[supplier_esg_scores] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__supplier___is_de__3FF537C4]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[supplier_esg_scores] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[sustainability].[FK_supplier_esg_scores_supplier_id]') AND parent_object_id = OBJECT_ID(N'[sustainability].[supplier_esg_scores]'))
ALTER TABLE [sustainability].[supplier_esg_scores]  WITH CHECK ADD  CONSTRAINT [FK_supplier_esg_scores_supplier_id] FOREIGN KEY([supplier_id])
REFERENCES [master].[suppliers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[sustainability].[FK_supplier_esg_scores_supplier_id]') AND parent_object_id = OBJECT_ID(N'[sustainability].[supplier_esg_scores]'))
ALTER TABLE [sustainability].[supplier_esg_scores] CHECK CONSTRAINT [FK_supplier_esg_scores_supplier_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK__supplier___envir__2819B580]') AND parent_object_id = OBJECT_ID(N'[sustainability].[supplier_esg_scores]'))
ALTER TABLE [sustainability].[supplier_esg_scores]  WITH CHECK ADD CHECK  (([environmental_score]>=(0) AND [environmental_score]<=(100)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK__supplier___gover__2A01FDF2]') AND parent_object_id = OBJECT_ID(N'[sustainability].[supplier_esg_scores]'))
ALTER TABLE [sustainability].[supplier_esg_scores]  WITH CHECK ADD CHECK  (([governance_score]>=(0) AND [governance_score]<=(100)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK__supplier___risk___2FBAD748]') AND parent_object_id = OBJECT_ID(N'[sustainability].[supplier_esg_scores]'))
ALTER TABLE [sustainability].[supplier_esg_scores]  WITH CHECK ADD CHECK  (([risk_level]='CRITICAL' OR [risk_level]='HIGH' OR [risk_level]='MEDIUM' OR [risk_level]='LOW'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK__supplier___socia__290DD9B9]') AND parent_object_id = OBJECT_ID(N'[sustainability].[supplier_esg_scores]'))
ALTER TABLE [sustainability].[supplier_esg_scores]  WITH CHECK ADD CHECK  (([social_score]>=(0) AND [social_score]<=(100)))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[sustainability].[tr_supplier_esg_scores_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_supplier_esg_scores_audit] ON [sustainability].[supplier_esg_scores]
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
        VALUES (''supplier_esg_scores'', ''sustainability'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [sustainability].[supplier_esg_scores] ENABLE TRIGGER [tr_supplier_esg_scores_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[sustainability].[TR_supplier_esg_scores_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [sustainability].[TR_supplier_esg_scores_modified_at] ON [sustainability].[supplier_esg_scores] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [sustainability].[supplier_esg_scores] t
        INNER JOIN inserted i ON i.[esg_id] = t.[esg_id];
    END
END' 
GO
ALTER TABLE [sustainability].[supplier_esg_scores] ENABLE TRIGGER [TR_supplier_esg_scores_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[sustainability].[trg_audit_sustainability_supplier_esg_scores]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_sustainability_supplier_esg_scores] ON [sustainability].[supplier_esg_scores]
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
                    ''sustainability.supplier_esg_scores'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [sustainability].[supplier_esg_scores] ENABLE TRIGGER [trg_audit_sustainability_supplier_esg_scores]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[sustainability_targets]') AND type in (N'U'))
BEGIN
CREATE TABLE [sustainability].[sustainability_targets](
	[target_id] [int] IDENTITY(1,1) NOT NULL,
	[target_code] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[category] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[metric_unit] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[baseline_year] [int] NOT NULL,
	[baseline_value] [decimal](12, 4) NOT NULL,
	[target_year] [int] NOT NULL,
	[target_value] [decimal](12, 4) NOT NULL,
	[current_value] [decimal](12, 4) NULL,
	[current_year] [int] NULL,
	[reduction_pct]  AS (case when [baseline_value]>(0) then CONVERT([decimal](5,2),(([baseline_value]-isnull([current_value],[baseline_value]))*(100.0))/[baseline_value]) else CONVERT([decimal](5,2),(0)) end) PERSISTED,
	[sdg_alignment] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
	[on_track]  AS (case when [current_value] IS NULL then CONVERT([bit],NULL) when [current_value]<=([target_value]+(([baseline_value]-[target_value])*CONVERT([decimal](18,6),isnull([current_year],datepart(year,getutcdate()))-[baseline_year]))/nullif([target_year]-[baseline_year],(0))) then CONVERT([bit],(1)) else CONVERT([bit],(0)) end),
	[company_id] [uniqueidentifier] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[target_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[target_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[sustainability].[sustainability_targets]') AND name = N'idx_FK_sustainability_sustainability_targets_company')
CREATE NONCLUSTERED INDEX [idx_FK_sustainability_sustainability_targets_company] ON [sustainability].[sustainability_targets]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__sustainab__creat__2449249C]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[sustainability_targets] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__sustainab__modif__2D00C833]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[sustainability_targets] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__sustainab__is_de__40E95BFD]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[sustainability_targets] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[sustainability].[FK_sustainability_sustainability_targets_company]') AND parent_object_id = OBJECT_ID(N'[sustainability].[sustainability_targets]'))
ALTER TABLE [sustainability].[sustainability_targets]  WITH CHECK ADD  CONSTRAINT [FK_sustainability_sustainability_targets_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[sustainability].[FK_sustainability_sustainability_targets_company]') AND parent_object_id = OBJECT_ID(N'[sustainability].[sustainability_targets]'))
ALTER TABLE [sustainability].[sustainability_targets] CHECK CONSTRAINT [FK_sustainability_sustainability_targets_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK__sustainab__categ__2260DC2A]') AND parent_object_id = OBJECT_ID(N'[sustainability].[sustainability_targets]'))
ALTER TABLE [sustainability].[sustainability_targets]  WITH CHECK ADD CHECK  (([category]='GOVERNANCE' OR [category]='SOCIAL' OR [category]='CIRCULAR' OR [category]='WATER' OR [category]='WASTE' OR [category]='EMISSIONS' OR [category]='ENERGY'))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[sustainability].[tr_sustainability_targets_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_sustainability_targets_audit] ON [sustainability].[sustainability_targets]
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
        VALUES (''sustainability_targets'', ''sustainability'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [sustainability].[sustainability_targets] ENABLE TRIGGER [tr_sustainability_targets_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[sustainability].[TR_sustainability_targets_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [sustainability].[TR_sustainability_targets_modified_at] ON [sustainability].[sustainability_targets] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [sustainability].[sustainability_targets] t
        INNER JOIN inserted i ON i.[target_id] = t.[target_id];
    END
END' 
GO
ALTER TABLE [sustainability].[sustainability_targets] ENABLE TRIGGER [TR_sustainability_targets_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[sustainability].[trg_audit_sustainability_sustainability_targets]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_sustainability_sustainability_targets] ON [sustainability].[sustainability_targets]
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
                    ''sustainability.sustainability_targets'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [sustainability].[sustainability_targets] ENABLE TRIGGER [trg_audit_sustainability_sustainability_targets]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[ti_infrastructure_devices]') AND type in (N'U'))
BEGIN
CREATE TABLE [sustainability].[ti_infrastructure_devices](
	[id] [uniqueidentifier] NOT NULL,
	[device_code] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[device_type] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[location_id] [uniqueidentifier] NULL,
	[nexus_box_id] [uniqueidentifier] NULL,
	[rated_power_watts] [decimal](8, 2) NOT NULL,
	[is_24x7] [bit] NOT NULL,
	[pue_factor] [decimal](4, 2) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[device_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[sustainability].[ti_infrastructure_devices]') AND name = N'IX_sustainability_ti_infrastructure_devices_location_id_fk')
CREATE NONCLUSTERED INDEX [IX_sustainability_ti_infrastructure_devices_location_id_fk] ON [sustainability].[ti_infrastructure_devices]
(
	[location_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[sustainability].[ti_infrastructure_devices]') AND name = N'IX_sustainability_ti_infrastructure_devices_nexus_box_id_fk')
CREATE NONCLUSTERED INDEX [IX_sustainability_ti_infrastructure_devices_nexus_box_id_fk] ON [sustainability].[ti_infrastructure_devices]
(
	[nexus_box_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[sustainability].[ti_infrastructure_devices]') AND name = N'IX_ti_devices_company')
CREATE NONCLUSTERED INDEX [IX_ti_devices_company] ON [sustainability].[ti_infrastructure_devices]
(
	[company_id] ASC,
	[is_active] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[sustainability].[ti_infrastructure_devices]') AND name = N'IX_ti_devices_type')
CREATE NONCLUSTERED INDEX [IX_ti_devices_type] ON [sustainability].[ti_infrastructure_devices]
(
	[device_type] ASC,
	[is_active] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__ti_infrastru__id__4F777276]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[ti_infrastructure_devices] ADD  DEFAULT (newid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__ti_infras__is_24__506B96AF]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[ti_infrastructure_devices] ADD  DEFAULT ((1)) FOR [is_24x7]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__ti_infras__pue_f__515FBAE8]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[ti_infrastructure_devices] ADD  DEFAULT ((1.5)) FOR [pue_factor]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__ti_infras__is_ac__5253DF21]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[ti_infrastructure_devices] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__ti_infras__creat__5348035A]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[ti_infrastructure_devices] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__ti_infras__modif__543C2793]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[ti_infrastructure_devices] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__ti_infras__is_de__55304BCC]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[ti_infrastructure_devices] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[sustainability].[FK_ti_devices_box]') AND parent_object_id = OBJECT_ID(N'[sustainability].[ti_infrastructure_devices]'))
ALTER TABLE [sustainability].[ti_infrastructure_devices]  WITH CHECK ADD  CONSTRAINT [FK_ti_devices_box] FOREIGN KEY([nexus_box_id])
REFERENCES [nexus].[boxes] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[sustainability].[FK_ti_devices_box]') AND parent_object_id = OBJECT_ID(N'[sustainability].[ti_infrastructure_devices]'))
ALTER TABLE [sustainability].[ti_infrastructure_devices] CHECK CONSTRAINT [FK_ti_devices_box]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[sustainability].[FK_ti_devices_location]') AND parent_object_id = OBJECT_ID(N'[sustainability].[ti_infrastructure_devices]'))
ALTER TABLE [sustainability].[ti_infrastructure_devices]  WITH CHECK ADD  CONSTRAINT [FK_ti_devices_location] FOREIGN KEY([location_id])
REFERENCES [master].[locations] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[sustainability].[FK_ti_devices_location]') AND parent_object_id = OBJECT_ID(N'[sustainability].[ti_infrastructure_devices]'))
ALTER TABLE [sustainability].[ti_infrastructure_devices] CHECK CONSTRAINT [FK_ti_devices_location]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK__ti_infras__devic__1C4CD42B]') AND parent_object_id = OBJECT_ID(N'[sustainability].[ti_infrastructure_devices]'))
ALTER TABLE [sustainability].[ti_infrastructure_devices]  WITH CHECK ADD CHECK  (([device_type]='other' OR [device_type]='cooling' OR [device_type]='ups' OR [device_type]='firewall' OR [device_type]='network_switch' OR [device_type]='storage_array' OR [device_type]='gpu_server' OR [device_type]='caja_dept' OR [device_type]='hub_secondary' OR [device_type]='hub_primary'))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[sustainability].[trg_audit_sustainability_ti_infrastructure_devices]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [sustainability].[trg_audit_sustainability_ti_infrastructure_devices] ON [sustainability].[ti_infrastructure_devices]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''sustainability.ti_infrastructure_devices'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [sustainability].[ti_infrastructure_devices] ENABLE TRIGGER [trg_audit_sustainability_ti_infrastructure_devices]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[ti_infrastructure_power]') AND type in (N'U'))
BEGIN
CREATE TABLE [sustainability].[ti_infrastructure_power](
	[id] [uniqueidentifier] NOT NULL,
	[device_id] [uniqueidentifier] NOT NULL,
	[reading_date] [date] NOT NULL,
	[reading_hour] [int] NULL,
	[kwh_consumed] [decimal](10, 3) NOT NULL,
	[kwh_estimated] [bit] NOT NULL,
	[source] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[ai_inferences_count] [int] NULL,
	[ai_cache_hit_rate] [decimal](5, 2) NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[sustainability].[ti_infrastructure_power]') AND name = N'IX_ti_power_company_date')
CREATE NONCLUSTERED INDEX [IX_ti_power_company_date] ON [sustainability].[ti_infrastructure_power]
(
	[company_id] ASC,
	[reading_date] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[sustainability].[ti_infrastructure_power]') AND name = N'IX_ti_power_device_date')
CREATE NONCLUSTERED INDEX [IX_ti_power_device_date] ON [sustainability].[ti_infrastructure_power]
(
	[device_id] ASC,
	[reading_date] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__ti_infrastru__id__56247005]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[ti_infrastructure_power] ADD  DEFAULT (newid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__ti_infras__kwh_e__5718943E]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[ti_infrastructure_power] ADD  DEFAULT ((0)) FOR [kwh_estimated]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__ti_infras__creat__580CB877]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[ti_infrastructure_power] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__ti_infras__is_de__5900DCB0]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[ti_infrastructure_power] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[sustainability].[FK_ti_power_device]') AND parent_object_id = OBJECT_ID(N'[sustainability].[ti_infrastructure_power]'))
ALTER TABLE [sustainability].[ti_infrastructure_power]  WITH CHECK ADD  CONSTRAINT [FK_ti_power_device] FOREIGN KEY([device_id])
REFERENCES [sustainability].[ti_infrastructure_devices] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[sustainability].[FK_ti_power_device]') AND parent_object_id = OBJECT_ID(N'[sustainability].[ti_infrastructure_power]'))
ALTER TABLE [sustainability].[ti_infrastructure_power] CHECK CONSTRAINT [FK_ti_power_device]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK__ti_infras__readi__1D40F864]') AND parent_object_id = OBJECT_ID(N'[sustainability].[ti_infrastructure_power]'))
ALTER TABLE [sustainability].[ti_infrastructure_power]  WITH CHECK ADD CHECK  (([reading_hour]>=(0) AND [reading_hour]<=(23)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK__ti_infras__sourc__1E351C9D]') AND parent_object_id = OBJECT_ID(N'[sustainability].[ti_infrastructure_power]'))
ALTER TABLE [sustainability].[ti_infrastructure_power]  WITH CHECK ADD CHECK  (([source]=NULL OR [source]='manual' OR [source]='estimated' OR [source]='snmp' OR [source]='ipmi' OR [source]='smart_pdu'))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[sustainability].[trg_audit_sustainability_ti_infrastructure_power]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [sustainability].[trg_audit_sustainability_ti_infrastructure_power] ON [sustainability].[ti_infrastructure_power]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''sustainability.ti_infrastructure_power'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [sustainability].[ti_infrastructure_power] ENABLE TRIGGER [trg_audit_sustainability_ti_infrastructure_power]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[waste_records]') AND type in (N'U'))
BEGIN
CREATE TABLE [sustainability].[waste_records](
	[id] [uniqueidentifier] NOT NULL,
	[waste_date] [date] NOT NULL,
	[waste_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[material_type] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[weight_kg] [decimal](10, 3) NOT NULL,
	[destination] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[recycler_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[transport_document] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[revenue_eur] [decimal](12, 4) NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [uniqueidentifier] NOT NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_waste] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[sustainability].[waste_records]') AND name = N'IX_waste_records_company_id')
CREATE NONCLUSTERED INDEX [IX_waste_records_company_id] ON [sustainability].[waste_records]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[sustainability].[waste_records]') AND name = N'IX_waste_records_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_waste_records_created_by_fk] ON [sustainability].[waste_records]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__waste_record__id__03324994]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[waste_records] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__waste_rec__creat__04266DCD]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[waste_records] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__waste_rec__is_ac__051A9206]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[waste_records] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__waste_rec__modif__31FA877A]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[waste_records] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__waste_rec__is_de__41DD8036]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[waste_records] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[sustainability].[FK_sustainability_waste_records_company]') AND parent_object_id = OBJECT_ID(N'[sustainability].[waste_records]'))
ALTER TABLE [sustainability].[waste_records]  WITH CHECK ADD  CONSTRAINT [FK_sustainability_waste_records_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[sustainability].[FK_sustainability_waste_records_company]') AND parent_object_id = OBJECT_ID(N'[sustainability].[waste_records]'))
ALTER TABLE [sustainability].[waste_records] CHECK CONSTRAINT [FK_sustainability_waste_records_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[sustainability].[FK_waste_records_created_by]') AND parent_object_id = OBJECT_ID(N'[sustainability].[waste_records]'))
ALTER TABLE [sustainability].[waste_records]  WITH CHECK ADD  CONSTRAINT [FK_waste_records_created_by] FOREIGN KEY([created_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[sustainability].[FK_waste_records_created_by]') AND parent_object_id = OBJECT_ID(N'[sustainability].[waste_records]'))
ALTER TABLE [sustainability].[waste_records] CHECK CONSTRAINT [FK_waste_records_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[ck_waste_dest]') AND parent_object_id = OBJECT_ID(N'[sustainability].[waste_records]'))
ALTER TABLE [sustainability].[waste_records]  WITH CHECK ADD  CONSTRAINT [ck_waste_dest] CHECK  (([destination]='otro' OR [destination]='reutilizacion' OR [destination]='gestor_autorizado' OR [destination]='vertedero' OR [destination]='reciclaje'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[ck_waste_dest]') AND parent_object_id = OBJECT_ID(N'[sustainability].[waste_records]'))
ALTER TABLE [sustainability].[waste_records] CHECK CONSTRAINT [ck_waste_dest]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK_waste_records_revenue_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[sustainability].[waste_records]'))
ALTER TABLE [sustainability].[waste_records]  WITH CHECK ADD  CONSTRAINT [CK_waste_records_revenue_eur_nonneg] CHECK  (([revenue_eur] IS NULL OR [revenue_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK_waste_records_revenue_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[sustainability].[waste_records]'))
ALTER TABLE [sustainability].[waste_records] CHECK CONSTRAINT [CK_waste_records_revenue_eur_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK_waste_records_weight_kg_nonneg]') AND parent_object_id = OBJECT_ID(N'[sustainability].[waste_records]'))
ALTER TABLE [sustainability].[waste_records]  WITH CHECK ADD  CONSTRAINT [CK_waste_records_weight_kg_nonneg] CHECK  (([weight_kg] IS NULL OR [weight_kg]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK_waste_records_weight_kg_nonneg]') AND parent_object_id = OBJECT_ID(N'[sustainability].[waste_records]'))
ALTER TABLE [sustainability].[waste_records] CHECK CONSTRAINT [CK_waste_records_weight_kg_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[ck_waste_type]') AND parent_object_id = OBJECT_ID(N'[sustainability].[waste_records]'))
ALTER TABLE [sustainability].[waste_records]  WITH CHECK ADD  CONSTRAINT [ck_waste_type] CHECK  (([waste_type]='otro' OR [waste_type]='peligroso' OR [waste_type]='mixto' OR [waste_type]='embalaje' OR [waste_type]='aceite' OR [waste_type]='viruta' OR [waste_type]='chatarra_aluminio' OR [waste_type]='chatarra_acero'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[ck_waste_type]') AND parent_object_id = OBJECT_ID(N'[sustainability].[waste_records]'))
ALTER TABLE [sustainability].[waste_records] CHECK CONSTRAINT [ck_waste_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[sustainability].[tr_waste_records_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_waste_records_audit] ON [sustainability].[waste_records]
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
        VALUES (''waste_records'', ''sustainability'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [sustainability].[waste_records] ENABLE TRIGGER [tr_waste_records_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[sustainability].[TR_waste_records_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [sustainability].[TR_waste_records_modified_at] ON [sustainability].[waste_records] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [sustainability].[waste_records] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [sustainability].[waste_records] ENABLE TRIGGER [TR_waste_records_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[sustainability].[trg_audit_sustainability_waste_records]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_sustainability_waste_records] ON [sustainability].[waste_records]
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
                    ''sustainability.waste_records'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [sustainability].[waste_records] ENABLE TRIGGER [trg_audit_sustainability_waste_records]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[water_consumption]') AND type in (N'U'))
BEGIN
CREATE TABLE [sustainability].[water_consumption](
	[water_id] [int] IDENTITY(1,1) NOT NULL,
	[source] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[area_name] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[volume_m3] [decimal](10, 4) NOT NULL,
	[cost_eur] [decimal](10, 4) NULL,
	[record_date] [date] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[water_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF, DATA_COMPRESSION = ROW) ON [PRIMARY]
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[sustainability].[water_consumption]') AND name = N'idx_FK_sustainability_water_consumption_company')
CREATE NONCLUSTERED INDEX [idx_FK_sustainability_water_consumption_company] ON [sustainability].[water_consumption]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[sustainability].[water_consumption]') AND name = N'IX_water_date')
CREATE NONCLUSTERED INDEX [IX_water_date] ON [sustainability].[water_consumption]
(
	[record_date] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__water_con__creat__0353107C]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[water_consumption] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__water_con__modif__65452156]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[water_consumption] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[sustainability].[DF__water_con__is_de__42D1A46F]') AND type = 'D')
BEGIN
ALTER TABLE [sustainability].[water_consumption] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[sustainability].[FK_sustainability_water_consumption_company]') AND parent_object_id = OBJECT_ID(N'[sustainability].[water_consumption]'))
ALTER TABLE [sustainability].[water_consumption]  WITH CHECK ADD  CONSTRAINT [FK_sustainability_water_consumption_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[sustainability].[FK_sustainability_water_consumption_company]') AND parent_object_id = OBJECT_ID(N'[sustainability].[water_consumption]'))
ALTER TABLE [sustainability].[water_consumption] CHECK CONSTRAINT [FK_sustainability_water_consumption_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK__water_con__sourc__338B682C]') AND parent_object_id = OBJECT_ID(N'[sustainability].[water_consumption]'))
ALTER TABLE [sustainability].[water_consumption]  WITH CHECK ADD CHECK  (([source]='OTHER' OR [source]='RECYCLED' OR [source]='RAINWATER' OR [source]='WELL' OR [source]='MAINS'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK_sust_water_cost_nonneg]') AND parent_object_id = OBJECT_ID(N'[sustainability].[water_consumption]'))
ALTER TABLE [sustainability].[water_consumption]  WITH CHECK ADD  CONSTRAINT [CK_sust_water_cost_nonneg] CHECK  (([cost_eur] IS NULL OR [cost_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[sustainability].[CK_sust_water_cost_nonneg]') AND parent_object_id = OBJECT_ID(N'[sustainability].[water_consumption]'))
ALTER TABLE [sustainability].[water_consumption] CHECK CONSTRAINT [CK_sust_water_cost_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[sustainability].[tr_water_consumption_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_water_consumption_audit] ON [sustainability].[water_consumption]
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
        VALUES (''water_consumption'', ''sustainability'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [sustainability].[water_consumption] ENABLE TRIGGER [tr_water_consumption_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[sustainability].[TR_water_consumption_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [sustainability].[TR_water_consumption_modified_at] ON [sustainability].[water_consumption] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [sustainability].[water_consumption] t
        INNER JOIN inserted i ON i.[water_id] = t.[water_id];
    END
END' 
GO
ALTER TABLE [sustainability].[water_consumption] ENABLE TRIGGER [TR_water_consumption_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[sustainability].[trg_audit_sustainability_water_consumption]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_sustainability_water_consumption] ON [sustainability].[water_consumption]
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
                    ''sustainability.water_consumption'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [sustainability].[water_consumption] ENABLE TRIGGER [trg_audit_sustainability_water_consumption]
GO

-- ##### VISTAS (6) — IF NOT EXISTS #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[sustainability].[v_carbon_summary]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW sustainability.v_carbon_summary AS
  SELECT d.company_id AS company_id, YEAR(p.calculation_date) AS year,
    SUM(p.material_co2_kg) AS material_co2_kg, SUM(p.energy_co2_kg) AS energy_co2_kg,
    SUM(p.transport_co2_kg) AS transport_co2_kg, SUM(p.waste_co2_kg) AS waste_co2_kg,
    SUM(p.recycling_credit_kg) AS recycling_credit_kg, SUM(p.total_co2_kg) AS total_co2_kg,
    SUM(p.pieces_produced) AS pieces_produced, COUNT(*) AS record_count
  FROM sustainability.product_carbon_footprint p
  LEFT JOIN engineering.dies d ON d.id = p.die_id
  GROUP BY d.company_id, YEAR(p.calculation_date)' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[sustainability].[v_esg_scorecard]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW sustainability.v_esg_scorecard AS
SELECT
    t.target_code,
    t.category,
    t.description,
    t.metric_unit,
    t.baseline_value,
    t.target_value,
    t.current_value,
    t.reduction_pct,
    t.target_year,
    CASE WHEN t.current_value IS NULL THEN ''NO DATA''
         WHEN t.current_value <= t.target_value THEN ''ACHIEVED''
         WHEN t.reduction_pct >= 0 THEN ''ON TRACK''
         ELSE ''BEHIND'' END AS progress_status,
    t.sdg_alignment
FROM sustainability.sustainability_targets t;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[sustainability].[v_monthly_carbon_summary]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW sustainability.v_monthly_carbon_summary
AS
SELECT
    os.company_id,
    YEAR(os.shift_date)     AS year,
    MONTH(os.shift_date)    AS month,
    COUNT(*)                AS total_shifts,
    SUM(
        ISNULL(m.avg_power_kw, m.rated_power_kw * 0.7) * (os.uptime_minutes / 60.0)
    )                       AS total_energy_kwh,
    SUM(
        ISNULL(m.avg_power_kw, m.rated_power_kw * 0.7) * (os.uptime_minutes / 60.0)
        * 0.25
    )                       AS total_co2_kg,
    SUM(ISNULL(os.good_parts, 0)) AS total_good_parts,
    CASE WHEN SUM(ISNULL(os.good_parts, 0)) > 0
         THEN SUM(
                  ISNULL(m.avg_power_kw, m.rated_power_kw * 0.7) * (os.uptime_minutes / 60.0)
                  * 0.25
              ) / SUM(ISNULL(os.good_parts, 0))
         ELSE NULL
    END                     AS avg_co2_per_piece_kg,
    COUNT(DISTINCT os.machine_id) AS machines_active
FROM telemetry.oee_shifts os
JOIN master.machines m ON os.machine_id = m.id
WHERE os.is_active = 1
GROUP BY os.company_id, YEAR(os.shift_date), MONTH(os.shift_date);
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[sustainability].[v_shift_carbon_footprint]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW sustainability.v_shift_carbon_footprint
AS
SELECT
    os.id                   AS shift_id,
    os.machine_id,
    os.company_id,
    os.shift_date,
    os.shift_number,
    m.name                  AS machine_name,
    m.asset_code            AS machine_code,
    CAST(
        ISNULL(m.avg_power_kw, m.rated_power_kw * 0.7) * (os.uptime_minutes / 60.0)
    AS DECIMAL(10,2))       AS energy_kwh,
    CAST(
        ISNULL(m.avg_power_kw, m.rated_power_kw * 0.7) * (os.uptime_minutes / 60.0)
        * 0.25
    AS DECIMAL(10,3))       AS co2_kg,
    CASE WHEN ISNULL(os.good_parts, 0) > 0
         THEN CAST(
             ISNULL(m.avg_power_kw, m.rated_power_kw * 0.7) * (os.uptime_minutes / 60.0)
             * 0.25 / os.good_parts
         AS DECIMAL(10,6))
         ELSE NULL
    END                     AS co2_per_piece_kg,
    os.total_strokes,
    os.good_parts,
    os.oee_pct,
    os.is_active
FROM telemetry.oee_shifts os
JOIN master.machines m ON os.machine_id = m.id
WHERE os.is_active = 1;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[sustainability].[v_ti_carbon_footprint_monthly]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW [sustainability].[v_ti_carbon_footprint_monthly] AS
SELECT
    YEAR(p.reading_date) AS year,
    MONTH(p.reading_date) AS month,
    p.company_id,
    d.device_type,
    COUNT(DISTINCT p.device_id) AS devices_count,
    SUM(p.kwh_consumed) AS total_kwh,
    SUM(p.kwh_consumed * d.pue_factor) AS total_kwh_with_pue,
    -- Factor emisiÃƒÂ³n grid EspaÃƒÂ±a REE 2025: 0.18 kg CO2eq/kWh
    SUM(p.kwh_consumed * d.pue_factor * 0.18) AS total_co2eq_kg,
    AVG(CAST(p.ai_inferences_count AS DECIMAL(15,2))) AS avg_inferences_hour,
    AVG(p.ai_cache_hit_rate) AS avg_cache_hit_rate_pct,
    p.is_demo_data
FROM sustainability.ti_infrastructure_power p
INNER JOIN sustainability.ti_infrastructure_devices d ON d.id = p.device_id
WHERE d.is_active = 1
GROUP BY YEAR(p.reading_date), MONTH(p.reading_date),
         p.company_id, d.device_type, p.is_demo_data;

' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[sustainability].[v_waste_summary]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW sustainability.v_waste_summary AS
  SELECT company_id, waste_type, material_type, YEAR(waste_date) AS year, MONTH(waste_date) AS month,
    SUM(weight_kg) AS total_weight_kg, SUM(revenue_eur) AS total_revenue_eur, COUNT(*) AS record_count
  FROM sustainability.waste_records WHERE is_active = 1
  GROUP BY company_id, waste_type, material_type, YEAR(waste_date), MONTH(waste_date)' 
GO

-- ##### FUNCIONES (0) — IF NOT EXISTS #####
GO

-- ##### PROCEDIMIENTOS (0) — CREATE OR ALTER #####
GO

-- ##### POLITICAS RLS (IF NOT EXISTS + EXEC) #####
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_block_ti_devices')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_block_ti_devices] 
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [sustainability].[ti_infrastructure_devices]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_block_ti_power')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_block_ti_power] 
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [sustainability].[ti_infrastructure_power]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_sustainability_carbon_targets')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_sustainability_carbon_targets] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [sustainability].[carbon_targets]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_sustainability_consumption_records')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_sustainability_consumption_records] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [sustainability].[consumption_records]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_sustainability_energy_readings')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_sustainability_energy_readings] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [sustainability].[energy_readings]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_sustainability_sustainability_targets')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_sustainability_sustainability_targets] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [sustainability].[sustainability_targets]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_sustainability_waste_records')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_sustainability_waste_records] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [sustainability].[waste_records]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_sustainability_water_consumption')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_sustainability_water_consumption] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [sustainability].[water_consumption]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_cbam_certificates')
EXEC('CREATE SECURITY POLICY [sustainability].[sp_rls_cbam_certificates] 
ADD FILTER PREDICATE [dbo].[fn_rls_dept_company_demo]([department_id],[company_id],[is_demo_data]) ON [sustainability].[cbam_certificates],
ADD BLOCK PREDICATE [dbo].[fn_rls_dept_company_demo]([department_id],[company_id],[is_demo_data]) ON [sustainability].[cbam_certificates] AFTER INSERT,
ADD BLOCK PREDICATE [dbo].[fn_rls_dept_company_demo]([department_id],[company_id],[is_demo_data]) ON [sustainability].[cbam_certificates] AFTER UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_dept_company_demo]([department_id],[company_id],[is_demo_data]) ON [sustainability].[cbam_certificates] BEFORE UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_dept_company_demo]([department_id],[company_id],[is_demo_data]) ON [sustainability].[cbam_certificates] BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_cbam_declarations')
EXEC('CREATE SECURITY POLICY [sustainability].[sp_rls_cbam_declarations] 
ADD FILTER PREDICATE [dbo].[fn_rls_dept_company_demo]([department_id],[company_id],[is_demo_data]) ON [sustainability].[cbam_declarations],
ADD BLOCK PREDICATE [dbo].[fn_rls_dept_company_demo]([department_id],[company_id],[is_demo_data]) ON [sustainability].[cbam_declarations] AFTER INSERT,
ADD BLOCK PREDICATE [dbo].[fn_rls_dept_company_demo]([department_id],[company_id],[is_demo_data]) ON [sustainability].[cbam_declarations] AFTER UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_dept_company_demo]([department_id],[company_id],[is_demo_data]) ON [sustainability].[cbam_declarations] BEFORE UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_dept_company_demo]([department_id],[company_id],[is_demo_data]) ON [sustainability].[cbam_declarations] BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_cbam_embedded_emissions')
EXEC('CREATE SECURITY POLICY [sustainability].[sp_rls_cbam_embedded_emissions] 
ADD FILTER PREDICATE [dbo].[fn_rls_dept_company_demo]([department_id],[company_id],[is_demo_data]) ON [sustainability].[cbam_embedded_emissions],
ADD BLOCK PREDICATE [dbo].[fn_rls_dept_company_demo]([department_id],[company_id],[is_demo_data]) ON [sustainability].[cbam_embedded_emissions] AFTER INSERT,
ADD BLOCK PREDICATE [dbo].[fn_rls_dept_company_demo]([department_id],[company_id],[is_demo_data]) ON [sustainability].[cbam_embedded_emissions] AFTER UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_dept_company_demo]([department_id],[company_id],[is_demo_data]) ON [sustainability].[cbam_embedded_emissions] BEFORE UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_dept_company_demo]([department_id],[company_id],[is_demo_data]) ON [sustainability].[cbam_embedded_emissions] BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
