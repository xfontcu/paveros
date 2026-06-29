/* ============================================================================
   MODULO: financial  —  archivo canonico (enjambre mitocondrial: 1 .sql por modulo)
   Generado FIELMENTE desde [PaverBD_STAGING] (la BD es la fuente de verdad) via SMO + RLS.
   Idempotente: tablas/vistas/funcs/triggers IF NOT EXISTS; procs CREATE OR ALTER;
   RLS IF NOT EXISTS + EXEC. APLICAR: sqlcmd -S localhost -E -d [PaverBD_STAGING] -I -f 65001 -b -i <archivo>
   Tras re-aplicar: re-baselinear dome_sentry de los procs cambiados.
   Inventario: 5 tablas, 7 vistas, 0 funcs, 0 procs, 5 RLS.
   Dependencias cruzadas (otros modulos) NO se crean aqui. Histórico = migration_history.
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO
-- ##### TABLAS (5) — IF NOT EXISTS + DRI/indices/triggers #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[financial].[incident_financial_impacts]') AND type in (N'U'))
BEGIN
CREATE TABLE [financial].[incident_financial_impacts](
	[id] [uniqueidentifier] NOT NULL,
	[incident_id] [uniqueidentifier] NULL,
	[financial_impact_amount] [decimal](12, 2) NOT NULL,
	[impact_category] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[cost_center_id] [uniqueidentifier] NULL,
	[approval_status] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[approver_id] [uniqueidentifier] NULL,
	[approved_at] [datetime2](7) NULL,
	[notes] [varchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](7) NULL,
	[created_by] [varchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NULL,
	[company_id] [uniqueidentifier] NOT NULL,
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
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[financial].[incident_financial_impacts]') AND name = N'IX_incident_financial_impact_category')
CREATE NONCLUSTERED INDEX [IX_incident_financial_impact_category] ON [financial].[incident_financial_impacts]
(
	[impact_category] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[financial].[incident_financial_impacts]') AND name = N'IX_incident_financial_incident_id')
CREATE NONCLUSTERED INDEX [IX_incident_financial_incident_id] ON [financial].[incident_financial_impacts]
(
	[incident_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[financial].[DF__incident_fin__id__383F0763]') AND type = 'D')
BEGIN
ALTER TABLE [financial].[incident_financial_impacts] ADD  DEFAULT (newid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[financial].[DF__incident___appro__39332B9C]') AND type = 'D')
BEGIN
ALTER TABLE [financial].[incident_financial_impacts] ADD  DEFAULT ('APPROVED') FOR [approval_status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[financial].[DF__incident___creat__3A274FD5]') AND type = 'D')
BEGIN
ALTER TABLE [financial].[incident_financial_impacts] ADD  DEFAULT (getutcdate()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[financial].[DF__incident___creat__3B1B740E]') AND type = 'D')
BEGIN
ALTER TABLE [financial].[incident_financial_impacts] ADD  DEFAULT ('xfontcuberta') FOR [created_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[financial].[DF__incident___is_de__3C0F9847]') AND type = 'D')
BEGIN
ALTER TABLE [financial].[incident_financial_impacts] ADD  DEFAULT ((1)) FOR [is_demo_data]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[financial].[trg_audit_financial_incident_financial_impacts]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [financial].[trg_audit_financial_incident_financial_impacts] ON [financial].[incident_financial_impacts]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''financial.incident_financial_impacts'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [financial].[incident_financial_impacts] ENABLE TRIGGER [trg_audit_financial_incident_financial_impacts]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[financial].[invoice_lines]') AND type in (N'U'))
BEGIN
CREATE TABLE [financial].[invoice_lines](
	[id] [uniqueidentifier] NOT NULL,
	[invoice_id] [uniqueidentifier] NOT NULL,
	[line_number] [int] NOT NULL,
	[description] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[quantity] [decimal](10, 3) NOT NULL,
	[unit_price_eur] [decimal](12, 4) NOT NULL,
	[total_eur]  AS ([quantity]*[unit_price_eur]) PERSISTED,
	[product_id] [uniqueidentifier] NULL,
	[die_id] [uniqueidentifier] NULL,
	[created_at] [datetime2](7) NOT NULL,
	[is_active] [bit] NOT NULL,
	[modified_at] [datetime2](7) NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NULL,
 CONSTRAINT [PK_invoice_lines] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_invoice_line_num] UNIQUE NONCLUSTERED 
(
	[invoice_id] ASC,
	[line_number] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[financial].[invoice_lines]') AND name = N'IX_invoice_lines_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_invoice_lines_company_id_fk] ON [financial].[invoice_lines]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[financial].[invoice_lines]') AND name = N'IX_invoice_lines_die_id')
CREATE NONCLUSTERED INDEX [IX_invoice_lines_die_id] ON [financial].[invoice_lines]
(
	[die_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[financial].[invoice_lines]') AND name = N'IX_invoice_lines_product_id')
CREATE NONCLUSTERED INDEX [IX_invoice_lines_product_id] ON [financial].[invoice_lines]
(
	[product_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[financial].[DF__invoice_line__id__5C187C73]') AND type = 'D')
BEGIN
ALTER TABLE [financial].[invoice_lines] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[financial].[DF__invoice_l__quant__5D0CA0AC]') AND type = 'D')
BEGIN
ALTER TABLE [financial].[invoice_lines] ADD  DEFAULT ((1)) FOR [quantity]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[financial].[DF__invoice_l__creat__5E00C4E5]') AND type = 'D')
BEGIN
ALTER TABLE [financial].[invoice_lines] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[financial].[DF__invoice_l__is_ac__5EF4E91E]') AND type = 'D')
BEGIN
ALTER TABLE [financial].[invoice_lines] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[financial].[FK_invline_die]') AND parent_object_id = OBJECT_ID(N'[financial].[invoice_lines]'))
ALTER TABLE [financial].[invoice_lines]  WITH CHECK ADD  CONSTRAINT [FK_invline_die] FOREIGN KEY([die_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[financial].[FK_invline_die]') AND parent_object_id = OBJECT_ID(N'[financial].[invoice_lines]'))
ALTER TABLE [financial].[invoice_lines] CHECK CONSTRAINT [FK_invline_die]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[financial].[FK_invline_product]') AND parent_object_id = OBJECT_ID(N'[financial].[invoice_lines]'))
ALTER TABLE [financial].[invoice_lines]  WITH CHECK ADD  CONSTRAINT [FK_invline_product] FOREIGN KEY([product_id])
REFERENCES [engineering].[products] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[financial].[FK_invline_product]') AND parent_object_id = OBJECT_ID(N'[financial].[invoice_lines]'))
ALTER TABLE [financial].[invoice_lines] CHECK CONSTRAINT [FK_invline_product]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[financial].[FK_invoice_lines_company_id]') AND parent_object_id = OBJECT_ID(N'[financial].[invoice_lines]'))
ALTER TABLE [financial].[invoice_lines]  WITH CHECK ADD  CONSTRAINT [FK_invoice_lines_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[financial].[FK_invoice_lines_company_id]') AND parent_object_id = OBJECT_ID(N'[financial].[invoice_lines]'))
ALTER TABLE [financial].[invoice_lines] CHECK CONSTRAINT [FK_invoice_lines_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[financial].[CHK_financial_invoice_lines_quantity_nn]') AND parent_object_id = OBJECT_ID(N'[financial].[invoice_lines]'))
ALTER TABLE [financial].[invoice_lines]  WITH CHECK ADD  CONSTRAINT [CHK_financial_invoice_lines_quantity_nn] CHECK  (([quantity]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[financial].[CHK_financial_invoice_lines_quantity_nn]') AND parent_object_id = OBJECT_ID(N'[financial].[invoice_lines]'))
ALTER TABLE [financial].[invoice_lines] CHECK CONSTRAINT [CHK_financial_invoice_lines_quantity_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[financial].[CHK_financial_invoice_lines_total_eur_nn]') AND parent_object_id = OBJECT_ID(N'[financial].[invoice_lines]'))
ALTER TABLE [financial].[invoice_lines]  WITH CHECK ADD  CONSTRAINT [CHK_financial_invoice_lines_total_eur_nn] CHECK  (([total_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[financial].[CHK_financial_invoice_lines_total_eur_nn]') AND parent_object_id = OBJECT_ID(N'[financial].[invoice_lines]'))
ALTER TABLE [financial].[invoice_lines] CHECK CONSTRAINT [CHK_financial_invoice_lines_total_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[financial].[CHK_financial_invoice_lines_unit_price_eur_nn]') AND parent_object_id = OBJECT_ID(N'[financial].[invoice_lines]'))
ALTER TABLE [financial].[invoice_lines]  WITH CHECK ADD  CONSTRAINT [CHK_financial_invoice_lines_unit_price_eur_nn] CHECK  (([unit_price_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[financial].[CHK_financial_invoice_lines_unit_price_eur_nn]') AND parent_object_id = OBJECT_ID(N'[financial].[invoice_lines]'))
ALTER TABLE [financial].[invoice_lines] CHECK CONSTRAINT [CHK_financial_invoice_lines_unit_price_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[financial].[CK_invoice_lines_line_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[financial].[invoice_lines]'))
ALTER TABLE [financial].[invoice_lines]  WITH CHECK ADD  CONSTRAINT [CK_invoice_lines_line_number_nonneg] CHECK  (([line_number] IS NULL OR [line_number]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[financial].[CK_invoice_lines_line_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[financial].[invoice_lines]'))
ALTER TABLE [financial].[invoice_lines] CHECK CONSTRAINT [CK_invoice_lines_line_number_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[financial].[tr_invoice_lines_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [financial].[tr_invoice_lines_audit] ON [financial].[invoice_lines] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''invoice_lines'', @op, SYSTEM_USER, ''financial'';
END' 
GO
ALTER TABLE [financial].[invoice_lines] ENABLE TRIGGER [tr_invoice_lines_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[financial].[TR_invoice_lines_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [financial].[TR_invoice_lines_modified_at] ON [financial].[invoice_lines] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [financial].[invoice_lines] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [financial].[invoice_lines] ENABLE TRIGGER [TR_invoice_lines_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[financial].[trg_audit_financial_invoice_lines]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_financial_invoice_lines] ON [financial].[invoice_lines]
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
                    ''financial.invoice_lines'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [financial].[invoice_lines] ENABLE TRIGGER [trg_audit_financial_invoice_lines]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[financial].[payments]') AND type in (N'U'))
BEGIN
CREATE TABLE [financial].[payments](
	[id] [uniqueidentifier] NOT NULL,
	[invoice_id] [uniqueidentifier] NOT NULL,
	[payment_date] [date] NOT NULL,
	[amount_eur] [decimal](12, 4) NOT NULL,
	[payment_method] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[bank_reference] [varchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[sage_reference] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
	[modified_at] [datetime2](7) NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NULL,
 CONSTRAINT [PK_payments] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[financial].[payments]') AND name = N'IX_payments_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_payments_company_id_fk] ON [financial].[payments]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[financial].[payments]') AND name = N'IX_payments_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_payments_created_by_fk] ON [financial].[payments]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[financial].[payments]') AND name = N'IX_payments_invoice_id')
CREATE NONCLUSTERED INDEX [IX_payments_invoice_id] ON [financial].[payments]
(
	[invoice_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[financial].[DF__payments__id__64ADC274]') AND type = 'D')
BEGIN
ALTER TABLE [financial].[payments] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[financial].[DF__payments__paymen__65A1E6AD]') AND type = 'D')
BEGIN
ALTER TABLE [financial].[payments] ADD  DEFAULT (CONVERT([date],sysdatetime())) FOR [payment_date]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[financial].[DF__payments__paymen__66960AE6]') AND type = 'D')
BEGIN
ALTER TABLE [financial].[payments] ADD  DEFAULT ('transferencia') FOR [payment_method]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[financial].[DF__payments__create__687E5358]') AND type = 'D')
BEGIN
ALTER TABLE [financial].[payments] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[financial].[DF__payments__is_act__69727791]') AND type = 'D')
BEGIN
ALTER TABLE [financial].[payments] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[financial].[FK_payments_company_id]') AND parent_object_id = OBJECT_ID(N'[financial].[payments]'))
ALTER TABLE [financial].[payments]  WITH CHECK ADD  CONSTRAINT [FK_payments_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[financial].[FK_payments_company_id]') AND parent_object_id = OBJECT_ID(N'[financial].[payments]'))
ALTER TABLE [financial].[payments] CHECK CONSTRAINT [FK_payments_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[financial].[FK_payments_created_by]') AND parent_object_id = OBJECT_ID(N'[financial].[payments]'))
ALTER TABLE [financial].[payments]  WITH CHECK ADD  CONSTRAINT [FK_payments_created_by] FOREIGN KEY([created_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[financial].[FK_payments_created_by]') AND parent_object_id = OBJECT_ID(N'[financial].[payments]'))
ALTER TABLE [financial].[payments] CHECK CONSTRAINT [FK_payments_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[financial].[CK_fin_pay_amount_nonneg]') AND parent_object_id = OBJECT_ID(N'[financial].[payments]'))
ALTER TABLE [financial].[payments]  WITH CHECK ADD  CONSTRAINT [CK_fin_pay_amount_nonneg] CHECK  (([amount_eur] IS NULL OR [amount_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[financial].[CK_fin_pay_amount_nonneg]') AND parent_object_id = OBJECT_ID(N'[financial].[payments]'))
ALTER TABLE [financial].[payments] CHECK CONSTRAINT [CK_fin_pay_amount_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[financial].[CK_payment_method]') AND parent_object_id = OBJECT_ID(N'[financial].[payments]'))
ALTER TABLE [financial].[payments]  WITH CHECK ADD  CONSTRAINT [CK_payment_method] CHECK  (([payment_method]='otro' OR [payment_method]='confirming' OR [payment_method]='efectivo' OR [payment_method]='pagare' OR [payment_method]='cheque' OR [payment_method]='transferencia'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[financial].[CK_payment_method]') AND parent_object_id = OBJECT_ID(N'[financial].[payments]'))
ALTER TABLE [financial].[payments] CHECK CONSTRAINT [CK_payment_method]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[financial].[tr_payments_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [financial].[tr_payments_audit] ON [financial].[payments] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''payments'', @op, SYSTEM_USER, ''financial'';
END' 
GO
ALTER TABLE [financial].[payments] ENABLE TRIGGER [tr_payments_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[financial].[TR_payments_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [financial].[TR_payments_modified_at] ON [financial].[payments] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [financial].[payments] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [financial].[payments] ENABLE TRIGGER [TR_payments_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[financial].[TR_payments_no_delete]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [financial].[TR_payments_no_delete]
ON [financial].[payments]
INSTEAD OF DELETE
AS
BEGIN
    RAISERROR(''Payment records are immutable. Create reversal entries instead.'', 16, 1);
END;
' 
GO
ALTER TABLE [financial].[payments] ENABLE TRIGGER [TR_payments_no_delete]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[financial].[trg_audit_financial_payments]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_financial_payments] ON [financial].[payments]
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
                    ''financial.payments'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [financial].[payments] ENABLE TRIGGER [trg_audit_financial_payments]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[financial].[project_profitability]') AND type in (N'U'))
BEGIN
CREATE TABLE [financial].[project_profitability](
	[id] [uniqueidentifier] NOT NULL,
	[project_id] [uniqueidentifier] NOT NULL,
	[period_month] [date] NOT NULL,
	[revenue_pieces_eur] [decimal](12, 2) NOT NULL,
	[revenue_tooling_eur] [decimal](12, 2) NOT NULL,
	[revenue_extras_eur] [decimal](12, 2) NOT NULL,
	[total_revenue_eur]  AS (([revenue_pieces_eur]+[revenue_tooling_eur])+[revenue_extras_eur]) PERSISTED,
	[material_cost_eur] [decimal](12, 2) NOT NULL,
	[labor_cost_eur] [decimal](12, 2) NOT NULL,
	[machine_cost_eur] [decimal](12, 2) NOT NULL,
	[subcontract_cost_eur] [decimal](12, 2) NOT NULL,
	[overhead_cost_eur] [decimal](12, 2) NOT NULL,
	[scrap_cost_eur] [decimal](12, 2) NOT NULL,
	[quality_cost_eur] [decimal](12, 2) NOT NULL,
	[total_cost_eur]  AS (((((([material_cost_eur]+[labor_cost_eur])+[machine_cost_eur])+[subcontract_cost_eur])+[overhead_cost_eur])+[scrap_cost_eur])+[quality_cost_eur]) PERSISTED,
	[margin_eur]  AS ((((((((([revenue_pieces_eur]+[revenue_tooling_eur])+[revenue_extras_eur])-[material_cost_eur])-[labor_cost_eur])-[machine_cost_eur])-[subcontract_cost_eur])-[overhead_cost_eur])-[scrap_cost_eur])-[quality_cost_eur]) PERSISTED,
	[pieces_produced] [int] NOT NULL,
	[pieces_shipped] [int] NOT NULL,
	[scrap_pct] [decimal](5, 2) NOT NULL,
	[oee_pct] [decimal](5, 2) NULL,
	[created_at] [datetime2](7) NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NULL,
 CONSTRAINT [pk_project_profit] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[financial].[project_profitability]') AND name = N'ix_pp_project_month')
CREATE NONCLUSTERED INDEX [ix_pp_project_month] ON [financial].[project_profitability]
(
	[project_id] ASC,
	[period_month] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[financial].[project_profitability]') AND name = N'IX_project_profitability_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_project_profitability_company_id_fk] ON [financial].[project_profitability]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[financial].[DF__project_prof__id__4E2A4FCF]') AND type = 'D')
BEGIN
ALTER TABLE [financial].[project_profitability] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[financial].[DF__project_p__reven__4F1E7408]') AND type = 'D')
BEGIN
ALTER TABLE [financial].[project_profitability] ADD  DEFAULT ((0)) FOR [revenue_pieces_eur]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[financial].[DF__project_p__reven__50129841]') AND type = 'D')
BEGIN
ALTER TABLE [financial].[project_profitability] ADD  DEFAULT ((0)) FOR [revenue_tooling_eur]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[financial].[DF__project_p__reven__5106BC7A]') AND type = 'D')
BEGIN
ALTER TABLE [financial].[project_profitability] ADD  DEFAULT ((0)) FOR [revenue_extras_eur]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[financial].[DF__project_p__mater__51FAE0B3]') AND type = 'D')
BEGIN
ALTER TABLE [financial].[project_profitability] ADD  DEFAULT ((0)) FOR [material_cost_eur]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[financial].[DF__project_p__labor__52EF04EC]') AND type = 'D')
BEGIN
ALTER TABLE [financial].[project_profitability] ADD  DEFAULT ((0)) FOR [labor_cost_eur]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[financial].[DF__project_p__machi__53E32925]') AND type = 'D')
BEGIN
ALTER TABLE [financial].[project_profitability] ADD  DEFAULT ((0)) FOR [machine_cost_eur]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[financial].[DF__project_p__subco__54D74D5E]') AND type = 'D')
BEGIN
ALTER TABLE [financial].[project_profitability] ADD  DEFAULT ((0)) FOR [subcontract_cost_eur]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[financial].[DF__project_p__overh__55CB7197]') AND type = 'D')
BEGIN
ALTER TABLE [financial].[project_profitability] ADD  DEFAULT ((0)) FOR [overhead_cost_eur]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[financial].[DF__project_p__scrap__56BF95D0]') AND type = 'D')
BEGIN
ALTER TABLE [financial].[project_profitability] ADD  DEFAULT ((0)) FOR [scrap_cost_eur]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[financial].[DF__project_p__quali__57B3BA09]') AND type = 'D')
BEGIN
ALTER TABLE [financial].[project_profitability] ADD  DEFAULT ((0)) FOR [quality_cost_eur]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[financial].[DF__project_p__piece__58A7DE42]') AND type = 'D')
BEGIN
ALTER TABLE [financial].[project_profitability] ADD  DEFAULT ((0)) FOR [pieces_produced]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[financial].[DF__project_p__piece__599C027B]') AND type = 'D')
BEGIN
ALTER TABLE [financial].[project_profitability] ADD  DEFAULT ((0)) FOR [pieces_shipped]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[financial].[DF__project_p__scrap__5A9026B4]') AND type = 'D')
BEGIN
ALTER TABLE [financial].[project_profitability] ADD  DEFAULT ((0)) FOR [scrap_pct]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[financial].[DF__project_p__creat__5B844AED]') AND type = 'D')
BEGIN
ALTER TABLE [financial].[project_profitability] ADD  DEFAULT (getutcdate()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[financial].[DF__project_p__modif__52F166F1]') AND type = 'D')
BEGIN
ALTER TABLE [financial].[project_profitability] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[financial].[fk_pp_project]') AND parent_object_id = OBJECT_ID(N'[financial].[project_profitability]'))
ALTER TABLE [financial].[project_profitability]  WITH CHECK ADD  CONSTRAINT [fk_pp_project] FOREIGN KEY([project_id])
REFERENCES [commercial].[projects] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[financial].[fk_pp_project]') AND parent_object_id = OBJECT_ID(N'[financial].[project_profitability]'))
ALTER TABLE [financial].[project_profitability] CHECK CONSTRAINT [fk_pp_project]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[financial].[FK_project_profitability_company_id]') AND parent_object_id = OBJECT_ID(N'[financial].[project_profitability]'))
ALTER TABLE [financial].[project_profitability]  WITH CHECK ADD  CONSTRAINT [FK_project_profitability_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[financial].[FK_project_profitability_company_id]') AND parent_object_id = OBJECT_ID(N'[financial].[project_profitability]'))
ALTER TABLE [financial].[project_profitability] CHECK CONSTRAINT [FK_project_profitability_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[financial].[CHK_financial_project_profitability_labor_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[financial].[project_profitability]'))
ALTER TABLE [financial].[project_profitability]  WITH CHECK ADD  CONSTRAINT [CHK_financial_project_profitability_labor_cost_eur_nn] CHECK  (([labor_cost_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[financial].[CHK_financial_project_profitability_labor_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[financial].[project_profitability]'))
ALTER TABLE [financial].[project_profitability] CHECK CONSTRAINT [CHK_financial_project_profitability_labor_cost_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[financial].[CHK_financial_project_profitability_machine_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[financial].[project_profitability]'))
ALTER TABLE [financial].[project_profitability]  WITH CHECK ADD  CONSTRAINT [CHK_financial_project_profitability_machine_cost_eur_nn] CHECK  (([machine_cost_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[financial].[CHK_financial_project_profitability_machine_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[financial].[project_profitability]'))
ALTER TABLE [financial].[project_profitability] CHECK CONSTRAINT [CHK_financial_project_profitability_machine_cost_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[financial].[CHK_financial_project_profitability_material_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[financial].[project_profitability]'))
ALTER TABLE [financial].[project_profitability]  WITH CHECK ADD  CONSTRAINT [CHK_financial_project_profitability_material_cost_eur_nn] CHECK  (([material_cost_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[financial].[CHK_financial_project_profitability_material_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[financial].[project_profitability]'))
ALTER TABLE [financial].[project_profitability] CHECK CONSTRAINT [CHK_financial_project_profitability_material_cost_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[financial].[CHK_financial_project_profitability_overhead_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[financial].[project_profitability]'))
ALTER TABLE [financial].[project_profitability]  WITH CHECK ADD  CONSTRAINT [CHK_financial_project_profitability_overhead_cost_eur_nn] CHECK  (([overhead_cost_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[financial].[CHK_financial_project_profitability_overhead_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[financial].[project_profitability]'))
ALTER TABLE [financial].[project_profitability] CHECK CONSTRAINT [CHK_financial_project_profitability_overhead_cost_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[financial].[CHK_financial_project_profitability_quality_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[financial].[project_profitability]'))
ALTER TABLE [financial].[project_profitability]  WITH CHECK ADD  CONSTRAINT [CHK_financial_project_profitability_quality_cost_eur_nn] CHECK  (([quality_cost_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[financial].[CHK_financial_project_profitability_quality_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[financial].[project_profitability]'))
ALTER TABLE [financial].[project_profitability] CHECK CONSTRAINT [CHK_financial_project_profitability_quality_cost_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[financial].[CHK_financial_project_profitability_scrap_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[financial].[project_profitability]'))
ALTER TABLE [financial].[project_profitability]  WITH CHECK ADD  CONSTRAINT [CHK_financial_project_profitability_scrap_cost_eur_nn] CHECK  (([scrap_cost_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[financial].[CHK_financial_project_profitability_scrap_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[financial].[project_profitability]'))
ALTER TABLE [financial].[project_profitability] CHECK CONSTRAINT [CHK_financial_project_profitability_scrap_cost_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[financial].[CHK_financial_project_profitability_subcontract_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[financial].[project_profitability]'))
ALTER TABLE [financial].[project_profitability]  WITH CHECK ADD  CONSTRAINT [CHK_financial_project_profitability_subcontract_cost_eur_nn] CHECK  (([subcontract_cost_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[financial].[CHK_financial_project_profitability_subcontract_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[financial].[project_profitability]'))
ALTER TABLE [financial].[project_profitability] CHECK CONSTRAINT [CHK_financial_project_profitability_subcontract_cost_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[financial].[CHK_financial_project_profitability_total_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[financial].[project_profitability]'))
ALTER TABLE [financial].[project_profitability]  WITH CHECK ADD  CONSTRAINT [CHK_financial_project_profitability_total_cost_eur_nn] CHECK  (([total_cost_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[financial].[CHK_financial_project_profitability_total_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[financial].[project_profitability]'))
ALTER TABLE [financial].[project_profitability] CHECK CONSTRAINT [CHK_financial_project_profitability_total_cost_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[financial].[CHK_financial_project_profitability_total_revenue_eur_nn]') AND parent_object_id = OBJECT_ID(N'[financial].[project_profitability]'))
ALTER TABLE [financial].[project_profitability]  WITH CHECK ADD  CONSTRAINT [CHK_financial_project_profitability_total_revenue_eur_nn] CHECK  (([total_revenue_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[financial].[CHK_financial_project_profitability_total_revenue_eur_nn]') AND parent_object_id = OBJECT_ID(N'[financial].[project_profitability]'))
ALTER TABLE [financial].[project_profitability] CHECK CONSTRAINT [CHK_financial_project_profitability_total_revenue_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[financial].[CK_project_profitability_oee_pct_pct]') AND parent_object_id = OBJECT_ID(N'[financial].[project_profitability]'))
ALTER TABLE [financial].[project_profitability]  WITH CHECK ADD  CONSTRAINT [CK_project_profitability_oee_pct_pct] CHECK  (([oee_pct] IS NULL OR [oee_pct]>=(0) AND [oee_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[financial].[CK_project_profitability_oee_pct_pct]') AND parent_object_id = OBJECT_ID(N'[financial].[project_profitability]'))
ALTER TABLE [financial].[project_profitability] CHECK CONSTRAINT [CK_project_profitability_oee_pct_pct]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[financial].[CK_project_profitability_revenue_extras_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[financial].[project_profitability]'))
ALTER TABLE [financial].[project_profitability]  WITH CHECK ADD  CONSTRAINT [CK_project_profitability_revenue_extras_eur_nonneg] CHECK  (([revenue_extras_eur] IS NULL OR [revenue_extras_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[financial].[CK_project_profitability_revenue_extras_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[financial].[project_profitability]'))
ALTER TABLE [financial].[project_profitability] CHECK CONSTRAINT [CK_project_profitability_revenue_extras_eur_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[financial].[CK_project_profitability_revenue_pieces_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[financial].[project_profitability]'))
ALTER TABLE [financial].[project_profitability]  WITH CHECK ADD  CONSTRAINT [CK_project_profitability_revenue_pieces_eur_nonneg] CHECK  (([revenue_pieces_eur] IS NULL OR [revenue_pieces_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[financial].[CK_project_profitability_revenue_pieces_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[financial].[project_profitability]'))
ALTER TABLE [financial].[project_profitability] CHECK CONSTRAINT [CK_project_profitability_revenue_pieces_eur_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[financial].[CK_project_profitability_revenue_tooling_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[financial].[project_profitability]'))
ALTER TABLE [financial].[project_profitability]  WITH CHECK ADD  CONSTRAINT [CK_project_profitability_revenue_tooling_eur_nonneg] CHECK  (([revenue_tooling_eur] IS NULL OR [revenue_tooling_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[financial].[CK_project_profitability_revenue_tooling_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[financial].[project_profitability]'))
ALTER TABLE [financial].[project_profitability] CHECK CONSTRAINT [CK_project_profitability_revenue_tooling_eur_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[financial].[CK_project_profitability_scrap_pct_pct]') AND parent_object_id = OBJECT_ID(N'[financial].[project_profitability]'))
ALTER TABLE [financial].[project_profitability]  WITH CHECK ADD  CONSTRAINT [CK_project_profitability_scrap_pct_pct] CHECK  (([scrap_pct] IS NULL OR [scrap_pct]>=(0) AND [scrap_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[financial].[CK_project_profitability_scrap_pct_pct]') AND parent_object_id = OBJECT_ID(N'[financial].[project_profitability]'))
ALTER TABLE [financial].[project_profitability] CHECK CONSTRAINT [CK_project_profitability_scrap_pct_pct]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[financial].[tr_project_profitability_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [financial].[tr_project_profitability_audit] ON [financial].[project_profitability] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''project_profitability'', @op, SYSTEM_USER, ''financial'';
END' 
GO
ALTER TABLE [financial].[project_profitability] ENABLE TRIGGER [tr_project_profitability_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[financial].[TR_project_profitability_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [financial].[TR_project_profitability_modified_at] ON [financial].[project_profitability] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [financial].[project_profitability] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [financial].[project_profitability] ENABLE TRIGGER [TR_project_profitability_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[financial].[trg_audit_financial_project_profitability]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_financial_project_profitability] ON [financial].[project_profitability]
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
                    ''financial.project_profitability'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [financial].[project_profitability] ENABLE TRIGGER [trg_audit_financial_project_profitability]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[financial].[project_risk_scenarios]') AND type in (N'U'))
BEGIN
CREATE TABLE [financial].[project_risk_scenarios](
	[id] [uniqueidentifier] NOT NULL,
	[project_id] [uniqueidentifier] NOT NULL,
	[scenario_name] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[scenario_type] [varchar](15) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[volume_variation_pct] [decimal](5, 2) NOT NULL,
	[material_price_variation_pct] [decimal](5, 2) NOT NULL,
	[scrap_variation_pct] [decimal](5, 2) NOT NULL,
	[labor_cost_variation_pct] [decimal](5, 2) NOT NULL,
	[projected_margin_eur] [decimal](12, 2) NULL,
	[projected_margin_pct] [decimal](5, 2) NULL,
	[breakeven_volume] [int] NULL,
	[payback_months] [int] NULL,
	[risk_assessment] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[recommendation] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NULL,
 CONSTRAINT [pk_risk_scenarios] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[financial].[project_risk_scenarios]') AND name = N'idx_FK_rs_project')
CREATE NONCLUSTERED INDEX [idx_FK_rs_project] ON [financial].[project_risk_scenarios]
(
	[project_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[financial].[project_risk_scenarios]') AND name = N'IX_project_risk_scenarios_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_project_risk_scenarios_company_id_fk] ON [financial].[project_risk_scenarios]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[financial].[DF__project_risk__id__5F54DBD1]') AND type = 'D')
BEGIN
ALTER TABLE [financial].[project_risk_scenarios] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[financial].[DF__project_r__volum__6049000A]') AND type = 'D')
BEGIN
ALTER TABLE [financial].[project_risk_scenarios] ADD  DEFAULT ((0)) FOR [volume_variation_pct]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[financial].[DF__project_r__mater__613D2443]') AND type = 'D')
BEGIN
ALTER TABLE [financial].[project_risk_scenarios] ADD  DEFAULT ((0)) FOR [material_price_variation_pct]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[financial].[DF__project_r__scrap__6231487C]') AND type = 'D')
BEGIN
ALTER TABLE [financial].[project_risk_scenarios] ADD  DEFAULT ((0)) FOR [scrap_variation_pct]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[financial].[DF__project_r__labor__63256CB5]') AND type = 'D')
BEGIN
ALTER TABLE [financial].[project_risk_scenarios] ADD  DEFAULT ((0)) FOR [labor_cost_variation_pct]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[financial].[DF__project_r__creat__641990EE]') AND type = 'D')
BEGIN
ALTER TABLE [financial].[project_risk_scenarios] ADD  DEFAULT (getutcdate()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[financial].[DF__project_r__modif__12D6E1DC]') AND type = 'D')
BEGIN
ALTER TABLE [financial].[project_risk_scenarios] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[financial].[FK_project_risk_scenarios_company_id]') AND parent_object_id = OBJECT_ID(N'[financial].[project_risk_scenarios]'))
ALTER TABLE [financial].[project_risk_scenarios]  WITH CHECK ADD  CONSTRAINT [FK_project_risk_scenarios_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[financial].[FK_project_risk_scenarios_company_id]') AND parent_object_id = OBJECT_ID(N'[financial].[project_risk_scenarios]'))
ALTER TABLE [financial].[project_risk_scenarios] CHECK CONSTRAINT [FK_project_risk_scenarios_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[financial].[fk_rs_project]') AND parent_object_id = OBJECT_ID(N'[financial].[project_risk_scenarios]'))
ALTER TABLE [financial].[project_risk_scenarios]  WITH CHECK ADD  CONSTRAINT [fk_rs_project] FOREIGN KEY([project_id])
REFERENCES [commercial].[projects] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[financial].[fk_rs_project]') AND parent_object_id = OBJECT_ID(N'[financial].[project_risk_scenarios]'))
ALTER TABLE [financial].[project_risk_scenarios] CHECK CONSTRAINT [fk_rs_project]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[financial].[CHK_financial_project_risk_scenarios_labor_cost_variation_pct_nn]') AND parent_object_id = OBJECT_ID(N'[financial].[project_risk_scenarios]'))
ALTER TABLE [financial].[project_risk_scenarios]  WITH CHECK ADD  CONSTRAINT [CHK_financial_project_risk_scenarios_labor_cost_variation_pct_nn] CHECK  (([labor_cost_variation_pct]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[financial].[CHK_financial_project_risk_scenarios_labor_cost_variation_pct_nn]') AND parent_object_id = OBJECT_ID(N'[financial].[project_risk_scenarios]'))
ALTER TABLE [financial].[project_risk_scenarios] CHECK CONSTRAINT [CHK_financial_project_risk_scenarios_labor_cost_variation_pct_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[financial].[CHK_financial_project_risk_scenarios_material_price_variation_pct_nn]') AND parent_object_id = OBJECT_ID(N'[financial].[project_risk_scenarios]'))
ALTER TABLE [financial].[project_risk_scenarios]  WITH CHECK ADD  CONSTRAINT [CHK_financial_project_risk_scenarios_material_price_variation_pct_nn] CHECK  (([material_price_variation_pct]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[financial].[CHK_financial_project_risk_scenarios_material_price_variation_pct_nn]') AND parent_object_id = OBJECT_ID(N'[financial].[project_risk_scenarios]'))
ALTER TABLE [financial].[project_risk_scenarios] CHECK CONSTRAINT [CHK_financial_project_risk_scenarios_material_price_variation_pct_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[financial].[CK_project_risk_scenarios_projected_margin_pct_pct]') AND parent_object_id = OBJECT_ID(N'[financial].[project_risk_scenarios]'))
ALTER TABLE [financial].[project_risk_scenarios]  WITH CHECK ADD  CONSTRAINT [CK_project_risk_scenarios_projected_margin_pct_pct] CHECK  (([projected_margin_pct] IS NULL OR [projected_margin_pct]>=(0) AND [projected_margin_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[financial].[CK_project_risk_scenarios_projected_margin_pct_pct]') AND parent_object_id = OBJECT_ID(N'[financial].[project_risk_scenarios]'))
ALTER TABLE [financial].[project_risk_scenarios] CHECK CONSTRAINT [CK_project_risk_scenarios_projected_margin_pct_pct]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[financial].[ck_rs_type]') AND parent_object_id = OBJECT_ID(N'[financial].[project_risk_scenarios]'))
ALTER TABLE [financial].[project_risk_scenarios]  WITH CHECK ADD  CONSTRAINT [ck_rs_type] CHECK  (([scenario_type]='custom' OR [scenario_type]='worst_case' OR [scenario_type]='pessimistic' OR [scenario_type]='baseline' OR [scenario_type]='optimistic'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[financial].[ck_rs_type]') AND parent_object_id = OBJECT_ID(N'[financial].[project_risk_scenarios]'))
ALTER TABLE [financial].[project_risk_scenarios] CHECK CONSTRAINT [ck_rs_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[financial].[tr_project_risk_scenarios_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [financial].[tr_project_risk_scenarios_audit] ON [financial].[project_risk_scenarios] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''project_risk_scenarios'', @op, SYSTEM_USER, ''financial'';
END' 
GO
ALTER TABLE [financial].[project_risk_scenarios] ENABLE TRIGGER [tr_project_risk_scenarios_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[financial].[TR_project_risk_scenarios_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [financial].[TR_project_risk_scenarios_modified_at] ON [financial].[project_risk_scenarios] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [financial].[project_risk_scenarios] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [financial].[project_risk_scenarios] ENABLE TRIGGER [TR_project_risk_scenarios_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[financial].[trg_audit_financial_project_risk_scenarios]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_financial_project_risk_scenarios] ON [financial].[project_risk_scenarios]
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
                    ''financial.project_risk_scenarios'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [financial].[project_risk_scenarios] ENABLE TRIGGER [trg_audit_financial_project_risk_scenarios]
GO

-- ##### VISTAS (7) — IF NOT EXISTS #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[financial].[v_accounts_receivable]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW financial.v_accounts_receivable AS
SELECT
    inv.id AS invoice_id, inv.invoice_number, inv.company_id, inv.customer_id,
    c.customer_name, inv.invoice_date, inv.due_date,
    inv.total_with_tax_eur AS invoice_total_eur, inv.status, inv.sage_reference,
    ISNULL(pay.total_paid_eur, 0) AS total_paid_eur,
    inv.total_with_tax_eur - ISNULL(pay.total_paid_eur, 0) AS outstanding_eur,
    DATEDIFF(DAY, inv.invoice_date, CAST(SYSDATETIME() AS DATE)) AS days_since_invoice,
    CASE WHEN inv.due_date IS NOT NULL
        THEN DATEDIFF(DAY, inv.due_date, CAST(SYSDATETIME() AS DATE)) ELSE NULL
    END AS days_overdue,
    CASE
        WHEN inv.due_date IS NULL THEN ''sin_vencimiento''
        WHEN DATEDIFF(DAY, inv.due_date, CAST(SYSDATETIME() AS DATE)) <= 0 THEN ''no_vencida''
        WHEN DATEDIFF(DAY, inv.due_date, CAST(SYSDATETIME() AS DATE)) <= 30 THEN ''1-30_dias''
        WHEN DATEDIFF(DAY, inv.due_date, CAST(SYSDATETIME() AS DATE)) <= 60 THEN ''31-60_dias''
        WHEN DATEDIFF(DAY, inv.due_date, CAST(SYSDATETIME() AS DATE)) <= 90 THEN ''61-90_dias''
        ELSE ''mas_90_dias''
    END AS aging_bucket
FROM commercial.invoices inv
LEFT JOIN engineering.customers c ON c.id = inv.customer_id
LEFT JOIN (
    SELECT p.invoice_id, SUM(p.amount_eur) AS total_paid_eur
    FROM financial.payments p WHERE p.is_active = 1 GROUP BY p.invoice_id
) pay ON pay.invoice_id = inv.id
WHERE inv.is_active = 1 AND inv.status NOT IN (''borrador'', ''anulada'');
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[financial].[v_budget_vs_actual]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW financial.v_budget_vs_actual AS
SELECT
    cc.id AS cost_center_id,
    cc.center_code,
    cc.center_name,
    cc.center_type,
    cc.company_id,
    ISNULL(ae.fiscal_year, YEAR(GETDATE())) AS fiscal_year,
    ISNULL(ae.actual_spent, 0) AS actual_spent_eur,
    ae.expense_breakdown
FROM costing.cost_centers cc
LEFT JOIN (
    SELECT cost_center_id, fiscal_year,
           SUM(amount_eur) AS actual_spent,
           STRING_AGG(expense_type + '':'' + CAST(amount_eur AS VARCHAR), ''|'') AS expense_breakdown
    FROM costing.annual_expenses
    WHERE is_active = 1
    GROUP BY cost_center_id, fiscal_year
) ae ON cc.id = ae.cost_center_id
WHERE cc.is_active = 1;' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[financial].[v_controller_summary]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW financial.v_controller_summary AS
WITH staff_costs AS (
    SELECT company_id, fiscal_year, COUNT(*) AS total_employees,
        SUM(CASE WHEN is_direct = 1 THEN 1 ELSE 0 END) AS direct_employees,
        SUM(CASE WHEN is_direct = 0 THEN 1 ELSE 0 END) AS indirect_employees,
        SUM(annual_gross_salary_eur) AS total_salaries,
        SUM(social_security_eur) AS total_ss,
        SUM(total_cost_eur) AS total_labor_cost,
        SUM(severance_provision_eur) AS total_severance_provision,
        SUM(total_cost_eur) + SUM(ISNULL(severance_provision_eur, 0)) AS total_cost_with_severance,
        AVG(annual_gross_salary_eur) AS avg_salary,
        AVG(severance_provision_eur) AS avg_severance
    FROM costing.gct_staff_costs WHERE is_active = 1
    GROUP BY company_id, fiscal_year
),
asset_costs AS (
    SELECT company_id, COUNT(*) AS total_assets,
        SUM(CASE WHEN annual_depreciation_eur > 0 THEN annual_depreciation_eur ELSE 0 END) AS total_depreciation
    FROM costing.gct_assets WHERE is_active = 1
    GROUP BY company_id
),
expense_costs AS (
    SELECT company_id, fiscal_year,
        SUM(CASE WHEN is_direct = 1 THEN annual_amount_eur ELSE 0 END) AS direct_expenses,
        SUM(CASE WHEN is_direct = 0 THEN annual_amount_eur ELSE 0 END) AS indirect_expenses,
        SUM(annual_amount_eur) AS total_expenses
    FROM costing.gct_expenses WHERE is_active = 1
    GROUP BY company_id, fiscal_year
),
invoicing AS (
    SELECT company_id, YEAR(invoice_date) AS fiscal_year,
        COUNT(*) AS total_invoices,
        SUM(total_amount_eur) AS total_invoiced,
        SUM(CASE WHEN status = ''paid'' THEN total_amount_eur ELSE 0 END) AS total_collected,
        SUM(CASE WHEN status IN (''sent'',''overdue'') THEN total_amount_eur ELSE 0 END) AS total_pending
    FROM commercial.invoices
    GROUP BY company_id, YEAR(invoice_date)
),
hourly AS (
    SELECT company_id, fiscal_year, calculated_hourly_rate
    FROM costing.hourly_rate_config WHERE is_active = 1
)
SELECT
    ISNULL(s.company_id, ISNULL(e.company_id, i.company_id)) AS company_id,
    ISNULL(s.fiscal_year, ISNULL(e.fiscal_year, i.fiscal_year)) AS fiscal_year,
    ISNULL(s.total_employees, 0) AS total_employees,
    ISNULL(s.direct_employees, 0) AS direct_employees,
    ISNULL(s.indirect_employees, 0) AS indirect_employees,
    ISNULL(s.total_salaries, 0) AS total_salaries,
    ISNULL(s.total_ss, 0) AS total_ss,
    ISNULL(s.total_labor_cost, 0) AS total_labor_cost,
    ISNULL(s.total_severance_provision, 0) AS total_severance_provision,
    ISNULL(s.total_cost_with_severance, 0) AS total_cost_with_severance,
    ISNULL(s.avg_salary, 0) AS avg_salary,
    ISNULL(s.avg_severance, 0) AS avg_severance,
    ISNULL(a.total_assets, 0) AS total_assets,
    ISNULL(a.total_depreciation, 0) AS total_depreciation,
    ISNULL(e.direct_expenses, 0) AS direct_expenses,
    ISNULL(e.indirect_expenses, 0) AS indirect_expenses,
    ISNULL(e.total_expenses, 0) AS total_expenses,
    ISNULL(s.total_cost_with_severance, 0) + ISNULL(a.total_depreciation, 0) + ISNULL(e.total_expenses, 0) AS grand_total_cost,
    ISNULL(i.total_invoices, 0) AS total_invoices,
    ISNULL(i.total_invoiced, 0) AS total_invoiced,
    ISNULL(i.total_collected, 0) AS total_collected,
    ISNULL(i.total_pending, 0) AS total_pending,
    ISNULL(i.total_invoiced, 0) - (ISNULL(s.total_cost_with_severance, 0) + ISNULL(a.total_depreciation, 0) + ISNULL(e.total_expenses, 0)) AS estimated_ebitda,
    ISNULL(h.calculated_hourly_rate, 0) AS hourly_rate
FROM staff_costs s
FULL OUTER JOIN asset_costs a ON s.company_id = a.company_id
FULL OUTER JOIN expense_costs e ON ISNULL(s.company_id, a.company_id) = e.company_id AND s.fiscal_year = e.fiscal_year
FULL OUTER JOIN invoicing i ON ISNULL(s.company_id, ISNULL(a.company_id, e.company_id)) = i.company_id AND ISNULL(s.fiscal_year, e.fiscal_year) = i.fiscal_year
LEFT JOIN hourly h ON ISNULL(s.company_id, ISNULL(a.company_id, ISNULL(e.company_id, i.company_id))) = h.company_id AND ISNULL(s.fiscal_year, ISNULL(e.fiscal_year, i.fiscal_year)) = h.fiscal_year;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[financial].[v_die_profitability]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW financial.v_die_profitability AS
SELECT
    d.id AS die_id,
    d.die_number,
    d.status,
    d.company_id,
    d.current_strokes,
    ISNULL(dtc.internal_labor_cost_eur, 0) AS labor_cost_eur,
    ISNULL(dtc.internal_material_cost_eur, 0) AS material_cost_eur,
    ISNULL(dtc.internal_total_cost_eur, 0) AS internal_cost_eur,
    ISNULL(dtc.internal_hours, 0) AS total_hours,
    ISNULL(cb.total_cost, 0) AS commercial_total_cost_eur,
    ISNULL(cb.selling_price, 0) AS selling_price_eur,
    ISNULL(cb.selling_price, 0) - ISNULL(cb.total_cost, 0) AS margin_eur,
    CASE WHEN ISNULL(cb.selling_price, 0) > 0
         THEN ROUND((ISNULL(cb.selling_price, 0) - ISNULL(cb.total_cost, 0)) / cb.selling_price * 100, 1)
         ELSE 0 END AS margin_pct
FROM engineering.dies d
LEFT JOIN costing.v_die_total_cost dtc ON d.id = dtc.die_id
LEFT JOIN (
    SELECT quotation_id,
           SUM(total_cost_eur) AS total_cost,
           SUM(selling_price_eur) AS selling_price
    FROM commercial.die_cost_breakdown
    GROUP BY quotation_id
) cb ON d.project_id = cb.quotation_id
WHERE d.is_active = 1
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[financial].[v_project_margin]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW financial.v_project_margin AS
SELECT
    pp.project_id,
    p.project_code,
    p.project_name,
    SUM(pp.total_revenue_eur) AS total_revenue,
    SUM(pp.total_cost_eur) AS total_cost,
    SUM(pp.margin_eur) AS total_margin,
    CASE WHEN SUM(pp.total_revenue_eur) > 0
         THEN SUM(pp.margin_eur) / SUM(pp.total_revenue_eur) * 100
         ELSE 0 END AS margin_pct,
    SUM(pp.pieces_produced) AS total_produced,
    SUM(pp.pieces_shipped) AS total_shipped,
    AVG(pp.oee_pct) AS avg_oee
FROM financial.project_profitability pp
JOIN commercial.projects p ON pp.project_id = p.id
GROUP BY pp.project_id, p.project_code, p.project_name;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[financial].[v_revenue_by_customer]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW financial.v_revenue_by_customer AS
SELECT
    inv.company_id, inv.customer_id, c.customer_name, c.customer_code,
    YEAR(inv.invoice_date) AS fiscal_year,
    COUNT(*) AS invoice_count,
    SUM(inv.total_amount_eur) AS total_net_eur,
    SUM(inv.total_with_tax_eur) AS total_gross_eur,
    ISNULL(SUM(pay.paid_eur), 0) AS total_paid_eur,
    SUM(inv.total_with_tax_eur) - ISNULL(SUM(pay.paid_eur), 0) AS total_outstanding_eur,
    AVG(DATEDIFF(DAY, inv.invoice_date, pay_first.first_payment_date)) AS avg_days_to_pay
FROM commercial.invoices inv
LEFT JOIN engineering.customers c ON c.id = inv.customer_id
LEFT JOIN (
    SELECT p.invoice_id, SUM(p.amount_eur) AS paid_eur
    FROM financial.payments p WHERE p.is_active = 1 GROUP BY p.invoice_id
) pay ON pay.invoice_id = inv.id
LEFT JOIN (
    SELECT p.invoice_id, MIN(p.payment_date) AS first_payment_date
    FROM financial.payments p WHERE p.is_active = 1 GROUP BY p.invoice_id
) pay_first ON pay_first.invoice_id = inv.id
WHERE inv.is_active = 1 AND inv.status NOT IN (''borrador'', ''anulada'')
GROUP BY inv.company_id, inv.customer_id, c.customer_name, c.customer_code, YEAR(inv.invoice_date);
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[financial].[v_staff_cost_detail]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW financial.v_staff_cost_detail AS
SELECT
    sc.id,
    sc.employee_name,
    sc.company_id,
    sc.department_id,
    sc.fiscal_year,
    sc.is_direct,
    sc.annual_gross_salary_eur,
    sc.social_security_pct,
    sc.social_security_eur,
    sc.total_cost_eur AS cost_salary_plus_ss,
    sc.severance_days_per_year,
    sc.seniority_years,
    sc.severance_provision_eur,
    ROUND(sc.annual_gross_salary_eur / 12, 2) AS monthly_salary,
    ROUND(sc.social_security_eur / 12, 2) AS monthly_ss,
    ROUND(ISNULL(sc.severance_provision_eur, 0) / 12, 2) AS monthly_severance,
    ROUND((sc.total_cost_eur + ISNULL(sc.severance_provision_eur, 0)) / 12, 2) AS monthly_total,
    sc.total_cost_eur + ISNULL(sc.severance_provision_eur, 0) AS annual_total_real_cost,
    CASE WHEN sc.total_cost_eur > 0
         THEN ROUND(ISNULL(sc.severance_provision_eur, 0) / sc.total_cost_eur * 100, 1)
         ELSE 0 END AS severance_pct_of_cost
FROM costing.gct_staff_costs sc
WHERE sc.is_active = 1;' 
GO

-- ##### FUNCIONES (0) — IF NOT EXISTS #####
GO

-- ##### PROCEDIMIENTOS (0) — CREATE OR ALTER #####
GO

-- ##### POLITICAS RLS (IF NOT EXISTS + EXEC) #####
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_financial_incident_financial_impacts')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_financial_incident_financial_impacts] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [financial].[incident_financial_impacts],
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [financial].[incident_financial_impacts] AFTER INSERT,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [financial].[incident_financial_impacts] AFTER UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [financial].[incident_financial_impacts] BEFORE UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [financial].[incident_financial_impacts] BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_financial_invoice_lines')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_financial_invoice_lines] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [financial].[invoice_lines]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_financial_payments')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_financial_payments] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [financial].[payments]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_financial_project_profitability')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_financial_project_profitability] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [financial].[project_profitability]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_financial_project_risk_scenarios')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_financial_project_risk_scenarios] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [financial].[project_risk_scenarios]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
