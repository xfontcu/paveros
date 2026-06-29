/* ============================================================================
   MODULO: procurement  —  archivo canonico (enjambre mitocondrial: 1 .sql por modulo)
   Generado FIELMENTE desde [PaverBD_STAGING] (la BD es la fuente de verdad) via SMO + RLS.
   Idempotente: tablas/vistas/funcs/triggers IF NOT EXISTS; procs CREATE OR ALTER;
   RLS IF NOT EXISTS + EXEC. APLICAR: sqlcmd -S localhost -E -d [PaverBD_STAGING] -I -f 65001 -b -i <archivo>
   Tras re-aplicar: re-baselinear dome_sentry de los procs cambiados.
   Inventario: 21 tablas, 5 vistas, 0 funcs, 4 procs, 12 RLS.
   Dependencias cruzadas (otros modulos) NO se crean aqui. Histórico = migration_history.
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO
-- ##### TABLAS (21) — IF NOT EXISTS + DRI/indices/triggers #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[contract_price_list]') AND type in (N'U'))
BEGIN
CREATE TABLE [procurement].[contract_price_list](
	[id] [uniqueidentifier] NOT NULL,
	[contract_id] [uniqueidentifier] NOT NULL,
	[service_code] [varchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[service_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[unit_price_eur] [decimal](10, 2) NOT NULL,
	[price_unit] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[min_quantity] [int] NULL,
	[valid_from] [date] NULL,
	[valid_to] [date] NULL,
	[is_active] [bit] NULL,
	[created_at] [datetime2](7) NOT NULL,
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
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[contract_price_list]') AND name = N'idx_FK_cpl_contract')
CREATE NONCLUSTERED INDEX [idx_FK_cpl_contract] ON [procurement].[contract_price_list]
(
	[contract_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__contract_pri__id__411B38CB]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[contract_price_list] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__contract___price__4303813D]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[contract_price_list] ADD  DEFAULT ('hora') FOR [price_unit]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__contract___is_ac__44EBC9AF]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[contract_price_list] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__contract___creat__4D56F27E]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[contract_price_list] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__contract___modif__1F71C2EB]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[contract_price_list] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__contract___is_de__34B88F42]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[contract_price_list] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_cpl_contract]') AND parent_object_id = OBJECT_ID(N'[procurement].[contract_price_list]'))
ALTER TABLE [procurement].[contract_price_list]  WITH CHECK ADD  CONSTRAINT [FK_cpl_contract] FOREIGN KEY([contract_id])
REFERENCES [procurement].[framework_contracts] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_cpl_contract]') AND parent_object_id = OBJECT_ID(N'[procurement].[contract_price_list]'))
ALTER TABLE [procurement].[contract_price_list] CHECK CONSTRAINT [FK_cpl_contract]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CHK_procurement_contract_price_list_min_quantity_nn]') AND parent_object_id = OBJECT_ID(N'[procurement].[contract_price_list]'))
ALTER TABLE [procurement].[contract_price_list]  WITH CHECK ADD  CONSTRAINT [CHK_procurement_contract_price_list_min_quantity_nn] CHECK  (([min_quantity]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CHK_procurement_contract_price_list_min_quantity_nn]') AND parent_object_id = OBJECT_ID(N'[procurement].[contract_price_list]'))
ALTER TABLE [procurement].[contract_price_list] CHECK CONSTRAINT [CHK_procurement_contract_price_list_min_quantity_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_cpl_price]') AND parent_object_id = OBJECT_ID(N'[procurement].[contract_price_list]'))
ALTER TABLE [procurement].[contract_price_list]  WITH CHECK ADD  CONSTRAINT [CK_cpl_price] CHECK  (([unit_price_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_cpl_price]') AND parent_object_id = OBJECT_ID(N'[procurement].[contract_price_list]'))
ALTER TABLE [procurement].[contract_price_list] CHECK CONSTRAINT [CK_cpl_price]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_cpl_unit]') AND parent_object_id = OBJECT_ID(N'[procurement].[contract_price_list]'))
ALTER TABLE [procurement].[contract_price_list]  WITH CHECK ADD  CONSTRAINT [CK_cpl_unit] CHECK  (([price_unit]='ml' OR [price_unit]='m2' OR [price_unit]='unidad' OR [price_unit]='lote' OR [price_unit]='kg' OR [price_unit]='pieza' OR [price_unit]='hora'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_cpl_unit]') AND parent_object_id = OBJECT_ID(N'[procurement].[contract_price_list]'))
ALTER TABLE [procurement].[contract_price_list] CHECK CONSTRAINT [CK_cpl_unit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[tr_contract_price_list_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_contract_price_list_audit] ON [procurement].[contract_price_list]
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
        VALUES (''contract_price_list'', ''procurement'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [procurement].[contract_price_list] ENABLE TRIGGER [tr_contract_price_list_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[TR_contract_price_list_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [procurement].[TR_contract_price_list_modified_at] ON [procurement].[contract_price_list] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [procurement].[contract_price_list] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [procurement].[contract_price_list] ENABLE TRIGGER [TR_contract_price_list_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[trg_audit_procurement_contract_price_list]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_procurement_contract_price_list] ON [procurement].[contract_price_list]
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
                    ''procurement.contract_price_list'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [procurement].[contract_price_list] ENABLE TRIGGER [trg_audit_procurement_contract_price_list]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[framework_contracts]') AND type in (N'U'))
BEGIN
CREATE TABLE [procurement].[framework_contracts](
	[id] [uniqueidentifier] NOT NULL,
	[contract_code] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[supplier_id] [uniqueidentifier] NOT NULL,
	[title] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[contract_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[start_date] [date] NOT NULL,
	[end_date] [date] NOT NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[total_value_eur] [decimal](12, 2) NULL,
	[consumed_value_eur] [decimal](12, 2) NULL,
	[payment_terms_days] [int] NULL,
	[notes] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](3) NOT NULL,
	[is_active] [bit] NULL,
	[company_id] [uniqueidentifier] NULL,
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
	[contract_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[framework_contracts]') AND name = N'idx_FK_procurement_framework_contracts_company')
CREATE NONCLUSTERED INDEX [idx_FK_procurement_framework_contracts_company] ON [procurement].[framework_contracts]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[framework_contracts]') AND name = N'IX_framework_contracts_supplier_id_fk')
CREATE NONCLUSTERED INDEX [IX_framework_contracts_supplier_id_fk] ON [procurement].[framework_contracts]
(
	[supplier_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__framework_co__id__32CD1974]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[framework_contracts] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__framework__contr__34B561E6]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[framework_contracts] ADD  DEFAULT ('marco') FOR [contract_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__framework__statu__3791CE91]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[framework_contracts] ADD  DEFAULT ('activo') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__framework__consu__397A1703]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[framework_contracts] ADD  DEFAULT ((0)) FOR [consumed_value_eur]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__framework__payme__3B625F75]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[framework_contracts] ADD  DEFAULT ((30)) FOR [payment_terms_days]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__framework__creat__3D4AA7E7]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[framework_contracts] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__framework__is_ac__3E3ECC20]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[framework_contracts] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__framework__modif__5F8C4800]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[framework_contracts] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__framework__is_de__35ACB37B]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[framework_contracts] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_framework_contracts_supplier_id_to_suppliers]') AND parent_object_id = OBJECT_ID(N'[procurement].[framework_contracts]'))
ALTER TABLE [procurement].[framework_contracts]  WITH CHECK ADD  CONSTRAINT [FK_framework_contracts_supplier_id_to_suppliers] FOREIGN KEY([supplier_id])
REFERENCES [master].[suppliers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_framework_contracts_supplier_id_to_suppliers]') AND parent_object_id = OBJECT_ID(N'[procurement].[framework_contracts]'))
ALTER TABLE [procurement].[framework_contracts] CHECK CONSTRAINT [FK_framework_contracts_supplier_id_to_suppliers]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_procurement_framework_contracts_company]') AND parent_object_id = OBJECT_ID(N'[procurement].[framework_contracts]'))
ALTER TABLE [procurement].[framework_contracts]  WITH CHECK ADD  CONSTRAINT [FK_procurement_framework_contracts_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_procurement_framework_contracts_company]') AND parent_object_id = OBJECT_ID(N'[procurement].[framework_contracts]'))
ALTER TABLE [procurement].[framework_contracts] CHECK CONSTRAINT [FK_procurement_framework_contracts_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CHK_procurement_framework_contracts_total_value_eur_nn]') AND parent_object_id = OBJECT_ID(N'[procurement].[framework_contracts]'))
ALTER TABLE [procurement].[framework_contracts]  WITH CHECK ADD  CONSTRAINT [CHK_procurement_framework_contracts_total_value_eur_nn] CHECK  (([total_value_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CHK_procurement_framework_contracts_total_value_eur_nn]') AND parent_object_id = OBJECT_ID(N'[procurement].[framework_contracts]'))
ALTER TABLE [procurement].[framework_contracts] CHECK CONSTRAINT [CHK_procurement_framework_contracts_total_value_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_fc_consumed]') AND parent_object_id = OBJECT_ID(N'[procurement].[framework_contracts]'))
ALTER TABLE [procurement].[framework_contracts]  WITH CHECK ADD  CONSTRAINT [CK_fc_consumed] CHECK  (([consumed_value_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_fc_consumed]') AND parent_object_id = OBJECT_ID(N'[procurement].[framework_contracts]'))
ALTER TABLE [procurement].[framework_contracts] CHECK CONSTRAINT [CK_fc_consumed]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_fc_dates]') AND parent_object_id = OBJECT_ID(N'[procurement].[framework_contracts]'))
ALTER TABLE [procurement].[framework_contracts]  WITH CHECK ADD  CONSTRAINT [CK_fc_dates] CHECK  (([end_date]>=[start_date]))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_fc_dates]') AND parent_object_id = OBJECT_ID(N'[procurement].[framework_contracts]'))
ALTER TABLE [procurement].[framework_contracts] CHECK CONSTRAINT [CK_fc_dates]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_fc_payment]') AND parent_object_id = OBJECT_ID(N'[procurement].[framework_contracts]'))
ALTER TABLE [procurement].[framework_contracts]  WITH CHECK ADD  CONSTRAINT [CK_fc_payment] CHECK  (([payment_terms_days]>(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_fc_payment]') AND parent_object_id = OBJECT_ID(N'[procurement].[framework_contracts]'))
ALTER TABLE [procurement].[framework_contracts] CHECK CONSTRAINT [CK_fc_payment]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_fc_status]') AND parent_object_id = OBJECT_ID(N'[procurement].[framework_contracts]'))
ALTER TABLE [procurement].[framework_contracts]  WITH CHECK ADD  CONSTRAINT [CK_fc_status] CHECK  (([status]='cancelado' OR [status]='vencido' OR [status]='activo' OR [status]='borrador'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_fc_status]') AND parent_object_id = OBJECT_ID(N'[procurement].[framework_contracts]'))
ALTER TABLE [procurement].[framework_contracts] CHECK CONSTRAINT [CK_fc_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_fc_type]') AND parent_object_id = OBJECT_ID(N'[procurement].[framework_contracts]'))
ALTER TABLE [procurement].[framework_contracts]  WITH CHECK ADD  CONSTRAINT [CK_fc_type] CHECK  (([contract_type]='anual' OR [contract_type]='puntual' OR [contract_type]='marco'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_fc_type]') AND parent_object_id = OBJECT_ID(N'[procurement].[framework_contracts]'))
ALTER TABLE [procurement].[framework_contracts] CHECK CONSTRAINT [CK_fc_type]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_framework_contracts_payment_terms_days_nonneg]') AND parent_object_id = OBJECT_ID(N'[procurement].[framework_contracts]'))
ALTER TABLE [procurement].[framework_contracts]  WITH CHECK ADD  CONSTRAINT [CK_framework_contracts_payment_terms_days_nonneg] CHECK  (([payment_terms_days] IS NULL OR [payment_terms_days]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_framework_contracts_payment_terms_days_nonneg]') AND parent_object_id = OBJECT_ID(N'[procurement].[framework_contracts]'))
ALTER TABLE [procurement].[framework_contracts] CHECK CONSTRAINT [CK_framework_contracts_payment_terms_days_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[tr_framework_contracts_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_framework_contracts_audit] ON [procurement].[framework_contracts]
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
        VALUES (''framework_contracts'', ''procurement'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [procurement].[framework_contracts] ENABLE TRIGGER [tr_framework_contracts_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[TR_framework_contracts_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [procurement].[TR_framework_contracts_modified_at] ON [procurement].[framework_contracts] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [procurement].[framework_contracts] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [procurement].[framework_contracts] ENABLE TRIGGER [TR_framework_contracts_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[trg_audit_procurement_framework_contracts]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_procurement_framework_contracts] ON [procurement].[framework_contracts]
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
                    ''procurement.framework_contracts'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [procurement].[framework_contracts] ENABLE TRIGGER [trg_audit_procurement_framework_contracts]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[goods_receipt_lines]') AND type in (N'U'))
BEGIN
CREATE TABLE [procurement].[goods_receipt_lines](
	[id] [uniqueidentifier] NOT NULL,
	[receipt_id] [uniqueidentifier] NOT NULL,
	[po_line_id] [uniqueidentifier] NOT NULL,
	[quantity_received] [decimal](12, 3) NOT NULL,
	[quantity_accepted] [decimal](12, 3) NOT NULL,
	[quantity_rejected] [decimal](12, 3) NOT NULL,
	[rejection_reason] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NULL,
	[lot_number] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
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
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[goods_receipt_lines]') AND name = N'idx_FK__goods_rec__po_li__703F70B1')
CREATE NONCLUSTERED INDEX [idx_FK__goods_rec__po_li__703F70B1] ON [procurement].[goods_receipt_lines]
(
	[po_line_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[goods_receipt_lines]') AND name = N'idx_FK__goods_rec__recei__6F4B4C78')
CREATE NONCLUSTERED INDEX [idx_FK__goods_rec__recei__6F4B4C78] ON [procurement].[goods_receipt_lines]
(
	[receipt_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__goods_receip__id__6E57283F]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[goods_receipt_lines] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__goods_rec__quant__713394EA]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[goods_receipt_lines] ADD  DEFAULT ((0)) FOR [quantity_accepted]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__goods_rec__quant__7227B923]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[goods_receipt_lines] ADD  DEFAULT ((0)) FOR [quantity_rejected]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__goods_rec__is_ac__731BDD5C]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[goods_receipt_lines] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__goods_rec__creat__74100195]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[goods_receipt_lines] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__goods_rec__modif__446E3D70]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[goods_receipt_lines] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__goods_rec__is_de__36A0D7B4]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[goods_receipt_lines] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK__goods_rec__po_li__703F70B1]') AND parent_object_id = OBJECT_ID(N'[procurement].[goods_receipt_lines]'))
ALTER TABLE [procurement].[goods_receipt_lines]  WITH CHECK ADD FOREIGN KEY([po_line_id])
REFERENCES [procurement].[purchase_order_lines] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK__goods_rec__recei__6F4B4C78]') AND parent_object_id = OBJECT_ID(N'[procurement].[goods_receipt_lines]'))
ALTER TABLE [procurement].[goods_receipt_lines]  WITH CHECK ADD FOREIGN KEY([receipt_id])
REFERENCES [procurement].[goods_receipts] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CHK_procurement_goods_receipt_lines_quantity_accepted_nn]') AND parent_object_id = OBJECT_ID(N'[procurement].[goods_receipt_lines]'))
ALTER TABLE [procurement].[goods_receipt_lines]  WITH CHECK ADD  CONSTRAINT [CHK_procurement_goods_receipt_lines_quantity_accepted_nn] CHECK  (([quantity_accepted]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CHK_procurement_goods_receipt_lines_quantity_accepted_nn]') AND parent_object_id = OBJECT_ID(N'[procurement].[goods_receipt_lines]'))
ALTER TABLE [procurement].[goods_receipt_lines] CHECK CONSTRAINT [CHK_procurement_goods_receipt_lines_quantity_accepted_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CHK_procurement_goods_receipt_lines_quantity_received_nn]') AND parent_object_id = OBJECT_ID(N'[procurement].[goods_receipt_lines]'))
ALTER TABLE [procurement].[goods_receipt_lines]  WITH CHECK ADD  CONSTRAINT [CHK_procurement_goods_receipt_lines_quantity_received_nn] CHECK  (([quantity_received]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CHK_procurement_goods_receipt_lines_quantity_received_nn]') AND parent_object_id = OBJECT_ID(N'[procurement].[goods_receipt_lines]'))
ALTER TABLE [procurement].[goods_receipt_lines] CHECK CONSTRAINT [CHK_procurement_goods_receipt_lines_quantity_received_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CHK_procurement_goods_receipt_lines_quantity_rejected_nn]') AND parent_object_id = OBJECT_ID(N'[procurement].[goods_receipt_lines]'))
ALTER TABLE [procurement].[goods_receipt_lines]  WITH CHECK ADD  CONSTRAINT [CHK_procurement_goods_receipt_lines_quantity_rejected_nn] CHECK  (([quantity_rejected]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CHK_procurement_goods_receipt_lines_quantity_rejected_nn]') AND parent_object_id = OBJECT_ID(N'[procurement].[goods_receipt_lines]'))
ALTER TABLE [procurement].[goods_receipt_lines] CHECK CONSTRAINT [CHK_procurement_goods_receipt_lines_quantity_rejected_nn]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[tr_goods_receipt_lines_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_goods_receipt_lines_audit] ON [procurement].[goods_receipt_lines]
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
        VALUES (''goods_receipt_lines'', ''procurement'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [procurement].[goods_receipt_lines] ENABLE TRIGGER [tr_goods_receipt_lines_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[TR_goods_receipt_lines_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [procurement].[TR_goods_receipt_lines_modified_at] ON [procurement].[goods_receipt_lines] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [procurement].[goods_receipt_lines] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [procurement].[goods_receipt_lines] ENABLE TRIGGER [TR_goods_receipt_lines_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[trg_audit_procurement_goods_receipt_lines]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_procurement_goods_receipt_lines] ON [procurement].[goods_receipt_lines]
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
                    ''procurement.goods_receipt_lines'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [procurement].[goods_receipt_lines] ENABLE TRIGGER [trg_audit_procurement_goods_receipt_lines]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[goods_receipts]') AND type in (N'U'))
BEGIN
CREATE TABLE [procurement].[goods_receipts](
	[id] [uniqueidentifier] NOT NULL,
	[receipt_number] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[po_id] [uniqueidentifier] NOT NULL,
	[supplier_id] [uniqueidentifier] NOT NULL,
	[receipt_date] [date] NOT NULL,
	[received_by] [uniqueidentifier] NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[receipt_number] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[goods_receipts]') AND name = N'IX_goods_receipts_company_id')
CREATE NONCLUSTERED INDEX [IX_goods_receipts_company_id] ON [procurement].[goods_receipts]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[goods_receipts]') AND name = N'IX_goods_receipts_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_goods_receipts_created_by_fk] ON [procurement].[goods_receipts]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[goods_receipts]') AND name = N'IX_goods_receipts_po_id')
CREATE NONCLUSTERED INDEX [IX_goods_receipts_po_id] ON [procurement].[goods_receipts]
(
	[po_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[goods_receipts]') AND name = N'IX_goods_receipts_supplier_id_fk')
CREATE NONCLUSTERED INDEX [IX_goods_receipts_supplier_id_fk] ON [procurement].[goods_receipts]
(
	[supplier_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__goods_receip__id__63D999CC]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[goods_receipts] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__goods_rec__recei__65C1E23E]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[goods_receipts] ADD  DEFAULT (CONVERT([date],getdate())) FOR [receipt_date]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__goods_rec__statu__66B60677]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[goods_receipts] ADD  DEFAULT ('pending_inspection') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__goods_rec__is_ac__69927322]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[goods_receipts] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__goods_rec__creat__6A86975B]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[goods_receipts] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__goods_rec__modif__6B7ABB94]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[goods_receipts] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__goods_rec__is_de__3794FBED]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[goods_receipts] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK__goods_rec__po_id__64CDBE05]') AND parent_object_id = OBJECT_ID(N'[procurement].[goods_receipts]'))
ALTER TABLE [procurement].[goods_receipts]  WITH CHECK ADD FOREIGN KEY([po_id])
REFERENCES [procurement].[purchase_orders] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_goods_receipts_created_by]') AND parent_object_id = OBJECT_ID(N'[procurement].[goods_receipts]'))
ALTER TABLE [procurement].[goods_receipts]  WITH CHECK ADD  CONSTRAINT [FK_goods_receipts_created_by] FOREIGN KEY([created_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_goods_receipts_created_by]') AND parent_object_id = OBJECT_ID(N'[procurement].[goods_receipts]'))
ALTER TABLE [procurement].[goods_receipts] CHECK CONSTRAINT [FK_goods_receipts_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_goods_receipts_supplier_id_to_suppliers]') AND parent_object_id = OBJECT_ID(N'[procurement].[goods_receipts]'))
ALTER TABLE [procurement].[goods_receipts]  WITH CHECK ADD  CONSTRAINT [FK_goods_receipts_supplier_id_to_suppliers] FOREIGN KEY([supplier_id])
REFERENCES [master].[suppliers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_goods_receipts_supplier_id_to_suppliers]') AND parent_object_id = OBJECT_ID(N'[procurement].[goods_receipts]'))
ALTER TABLE [procurement].[goods_receipts] CHECK CONSTRAINT [FK_goods_receipts_supplier_id_to_suppliers]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_procurement_goods_receipts_company]') AND parent_object_id = OBJECT_ID(N'[procurement].[goods_receipts]'))
ALTER TABLE [procurement].[goods_receipts]  WITH CHECK ADD  CONSTRAINT [FK_procurement_goods_receipts_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_procurement_goods_receipts_company]') AND parent_object_id = OBJECT_ID(N'[procurement].[goods_receipts]'))
ALTER TABLE [procurement].[goods_receipts] CHECK CONSTRAINT [FK_procurement_goods_receipts_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK__goods_rec__statu__67AA2AB0]') AND parent_object_id = OBJECT_ID(N'[procurement].[goods_receipts]'))
ALTER TABLE [procurement].[goods_receipts]  WITH CHECK ADD CHECK  (([status]='partial' OR [status]='rejected' OR [status]='accepted' OR [status]='pending_inspection'))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[tr_goods_receipts_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_goods_receipts_audit] ON [procurement].[goods_receipts]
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
        VALUES (''goods_receipts'', ''procurement'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [procurement].[goods_receipts] ENABLE TRIGGER [tr_goods_receipts_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[TR_goods_receipts_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [procurement].[TR_goods_receipts_modified_at] ON [procurement].[goods_receipts] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [procurement].[goods_receipts] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [procurement].[goods_receipts] ENABLE TRIGGER [TR_goods_receipts_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[trg_audit_procurement_goods_receipts]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_procurement_goods_receipts] ON [procurement].[goods_receipts]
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
                    ''procurement.goods_receipts'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [procurement].[goods_receipts] ENABLE TRIGGER [trg_audit_procurement_goods_receipts]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[material_substitutions]') AND type in (N'U'))
BEGIN
CREATE TABLE [procurement].[material_substitutions](
	[id] [uniqueidentifier] NOT NULL,
	[original_material_id] [uniqueidentifier] NOT NULL,
	[substitute_material_id] [uniqueidentifier] NOT NULL,
	[project_id] [uniqueidentifier] NULL,
	[reason] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[status] [varchar](15) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[requires_customer_approval] [bit] NOT NULL,
	[customer_approved] [bit] NULL,
	[customer_approved_at] [datetime2](7) NULL,
	[engineering_approved] [bit] NULL,
	[quality_approved] [bit] NULL,
	[cost_impact_eur] [decimal](10, 2) NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_mat_subs] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[material_substitutions]') AND name = N'idx_FK_ms_original')
CREATE NONCLUSTERED INDEX [idx_FK_ms_original] ON [procurement].[material_substitutions]
(
	[original_material_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[material_substitutions]') AND name = N'idx_FK_ms_substitute')
CREATE NONCLUSTERED INDEX [idx_FK_ms_substitute] ON [procurement].[material_substitutions]
(
	[substitute_material_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[material_substitutions]') AND name = N'IX_material_substitutions_project_id_fk')
CREATE NONCLUSTERED INDEX [IX_material_substitutions_project_id_fk] ON [procurement].[material_substitutions]
(
	[project_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__material_sub__id__09801FC7]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[material_substitutions] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__material___statu__0A744400]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[material_substitutions] ADD  DEFAULT ('proposed') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__material___requi__0B686839]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[material_substitutions] ADD  DEFAULT ((1)) FOR [requires_customer_approval]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__material___creat__0C5C8C72]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[material_substitutions] ADD  DEFAULT (getutcdate()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__material___modif__48DDECD2]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[material_substitutions] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__material___is_de__38892026]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[material_substitutions] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_material_substitutions_project_id]') AND parent_object_id = OBJECT_ID(N'[procurement].[material_substitutions]'))
ALTER TABLE [procurement].[material_substitutions]  WITH CHECK ADD  CONSTRAINT [FK_material_substitutions_project_id] FOREIGN KEY([project_id])
REFERENCES [engineering].[design_projects] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_material_substitutions_project_id]') AND parent_object_id = OBJECT_ID(N'[procurement].[material_substitutions]'))
ALTER TABLE [procurement].[material_substitutions] CHECK CONSTRAINT [FK_material_substitutions_project_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[fk_ms_original]') AND parent_object_id = OBJECT_ID(N'[procurement].[material_substitutions]'))
ALTER TABLE [procurement].[material_substitutions]  WITH CHECK ADD  CONSTRAINT [fk_ms_original] FOREIGN KEY([original_material_id])
REFERENCES [engineering].[raw_materials] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[fk_ms_original]') AND parent_object_id = OBJECT_ID(N'[procurement].[material_substitutions]'))
ALTER TABLE [procurement].[material_substitutions] CHECK CONSTRAINT [fk_ms_original]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[fk_ms_substitute]') AND parent_object_id = OBJECT_ID(N'[procurement].[material_substitutions]'))
ALTER TABLE [procurement].[material_substitutions]  WITH CHECK ADD  CONSTRAINT [fk_ms_substitute] FOREIGN KEY([substitute_material_id])
REFERENCES [engineering].[raw_materials] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[fk_ms_substitute]') AND parent_object_id = OBJECT_ID(N'[procurement].[material_substitutions]'))
ALTER TABLE [procurement].[material_substitutions] CHECK CONSTRAINT [fk_ms_substitute]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[ck_ms_reason]') AND parent_object_id = OBJECT_ID(N'[procurement].[material_substitutions]'))
ALTER TABLE [procurement].[material_substitutions]  WITH CHECK ADD  CONSTRAINT [ck_ms_reason] CHECK  (([reason]='engineering_change' OR [reason]='customer_request' OR [reason]='obsolescence' OR [reason]='lead_time' OR [reason]='quality_improvement' OR [reason]='cost_reduction' OR [reason]='unavailable'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[ck_ms_reason]') AND parent_object_id = OBJECT_ID(N'[procurement].[material_substitutions]'))
ALTER TABLE [procurement].[material_substitutions] CHECK CONSTRAINT [ck_ms_reason]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[ck_ms_status]') AND parent_object_id = OBJECT_ID(N'[procurement].[material_substitutions]'))
ALTER TABLE [procurement].[material_substitutions]  WITH CHECK ADD  CONSTRAINT [ck_ms_status] CHECK  (([status]='implemented' OR [status]='rejected' OR [status]='approved' OR [status]='evaluating' OR [status]='proposed'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[ck_ms_status]') AND parent_object_id = OBJECT_ID(N'[procurement].[material_substitutions]'))
ALTER TABLE [procurement].[material_substitutions] CHECK CONSTRAINT [ck_ms_status]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[tr_material_substitutions_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_material_substitutions_audit] ON [procurement].[material_substitutions]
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
        VALUES (''material_substitutions'', ''procurement'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [procurement].[material_substitutions] ENABLE TRIGGER [tr_material_substitutions_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[TR_material_substitutions_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [procurement].[TR_material_substitutions_modified_at] ON [procurement].[material_substitutions] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [procurement].[material_substitutions] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [procurement].[material_substitutions] ENABLE TRIGGER [TR_material_substitutions_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[trg_audit_procurement_material_substitutions]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_procurement_material_substitutions] ON [procurement].[material_substitutions]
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
                    ''procurement.material_substitutions'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [procurement].[material_substitutions] ENABLE TRIGGER [trg_audit_procurement_material_substitutions]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[price_revision_formulas]') AND type in (N'U'))
BEGIN
CREATE TABLE [procurement].[price_revision_formulas](
	[id] [uniqueidentifier] NOT NULL,
	[formula_name] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[supplier_id] [uniqueidentifier] NULL,
	[material_category] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[base_index_name] [varchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[revision_frequency] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[formula_expression] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[pct_increase_cap] [decimal](5, 2) NULL,
	[pct_decrease_floor] [decimal](5, 2) NULL,
	[effective_from] [date] NOT NULL,
	[effective_to] [date] NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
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
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[price_revision_formulas]') AND name = N'idx_FK_procurement_price_revision_formulas_company')
CREATE NONCLUSTERED INDEX [idx_FK_procurement_price_revision_formulas_company] ON [procurement].[price_revision_formulas]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__price_revisi__id__48F09966]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[price_revision_formulas] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__price_rev__revis__49E4BD9F]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[price_revision_formulas] ADD  DEFAULT ('quarterly') FOR [revision_frequency]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__price_rev__is_ac__4CC12A4A]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[price_revision_formulas] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__price_rev__creat__4DB54E83]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[price_revision_formulas] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__price_rev__modif__3D0225D2]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[price_revision_formulas] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__price_rev__is_de__397D445F]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[price_revision_formulas] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_procurement_price_revision_formulas_company]') AND parent_object_id = OBJECT_ID(N'[procurement].[price_revision_formulas]'))
ALTER TABLE [procurement].[price_revision_formulas]  WITH CHECK ADD  CONSTRAINT [FK_procurement_price_revision_formulas_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_procurement_price_revision_formulas_company]') AND parent_object_id = OBJECT_ID(N'[procurement].[price_revision_formulas]'))
ALTER TABLE [procurement].[price_revision_formulas] CHECK CONSTRAINT [FK_procurement_price_revision_formulas_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK__price_rev__revis__4AD8E1D8]') AND parent_object_id = OBJECT_ID(N'[procurement].[price_revision_formulas]'))
ALTER TABLE [procurement].[price_revision_formulas]  WITH CHECK ADD CHECK  (([revision_frequency]='annual' OR [revision_frequency]='semiannual' OR [revision_frequency]='quarterly' OR [revision_frequency]='monthly'))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[tr_price_revision_formulas_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_price_revision_formulas_audit] ON [procurement].[price_revision_formulas]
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
        VALUES (''price_revision_formulas'', ''procurement'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [procurement].[price_revision_formulas] ENABLE TRIGGER [tr_price_revision_formulas_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[TR_price_revision_formulas_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [procurement].[TR_price_revision_formulas_modified_at] ON [procurement].[price_revision_formulas] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [procurement].[price_revision_formulas] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [procurement].[price_revision_formulas] ENABLE TRIGGER [TR_price_revision_formulas_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[trg_audit_procurement_price_revision_formulas]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_procurement_price_revision_formulas] ON [procurement].[price_revision_formulas]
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
                    ''procurement.price_revision_formulas'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [procurement].[price_revision_formulas] ENABLE TRIGGER [trg_audit_procurement_price_revision_formulas]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[purchase_order_lines]') AND type in (N'U'))
BEGIN
CREATE TABLE [procurement].[purchase_order_lines](
	[id] [uniqueidentifier] NOT NULL,
	[po_id] [uniqueidentifier] NOT NULL,
	[line_number] [int] NOT NULL,
	[description] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[quantity] [decimal](12, 3) NOT NULL,
	[unit] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[unit_price] [decimal](12, 4) NOT NULL,
	[total_price]  AS ([quantity]*[unit_price]) PERSISTED,
	[received_qty] [decimal](12, 3) NOT NULL,
	[is_active] [bit] NOT NULL,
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
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[purchase_order_lines]') AND name = N'IX_po_lines_po')
CREATE NONCLUSTERED INDEX [IX_po_lines_po] ON [procurement].[purchase_order_lines]
(
	[po_id] ASC
)
INCLUDE([is_active]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__purchase_ord__id__595C0B59]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[purchase_order_lines] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__purchase_o__unit__5C387804]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[purchase_order_lines] ADD  DEFAULT ('pcs') FOR [unit]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__purchase___unit___5D2C9C3D]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[purchase_order_lines] ADD  DEFAULT ((0)) FOR [unit_price]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__purchase___recei__5E20C076]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[purchase_order_lines] ADD  DEFAULT ((0)) FOR [received_qty]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__purchase___is_ac__5F14E4AF]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[purchase_order_lines] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__purchase___creat__600908E8]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[purchase_order_lines] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__purchase___modif__7FC40D68]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[purchase_order_lines] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__purchase___is_de__3A716898]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[purchase_order_lines] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK__purchase___po_id__5A502F92]') AND parent_object_id = OBJECT_ID(N'[procurement].[purchase_order_lines]'))
ALTER TABLE [procurement].[purchase_order_lines]  WITH CHECK ADD FOREIGN KEY([po_id])
REFERENCES [procurement].[purchase_orders] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK__purchase___quant__5B4453CB]') AND parent_object_id = OBJECT_ID(N'[procurement].[purchase_order_lines]'))
ALTER TABLE [procurement].[purchase_order_lines]  WITH CHECK ADD CHECK  (([quantity]>(0)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_po_lines_unit_price]') AND parent_object_id = OBJECT_ID(N'[procurement].[purchase_order_lines]'))
ALTER TABLE [procurement].[purchase_order_lines]  WITH CHECK ADD  CONSTRAINT [CK_po_lines_unit_price] CHECK  (([unit_price]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_po_lines_unit_price]') AND parent_object_id = OBJECT_ID(N'[procurement].[purchase_order_lines]'))
ALTER TABLE [procurement].[purchase_order_lines] CHECK CONSTRAINT [CK_po_lines_unit_price]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_proc_pol_total_nonneg]') AND parent_object_id = OBJECT_ID(N'[procurement].[purchase_order_lines]'))
ALTER TABLE [procurement].[purchase_order_lines]  WITH CHECK ADD  CONSTRAINT [CK_proc_pol_total_nonneg] CHECK  (([total_price] IS NULL OR [total_price]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_proc_pol_total_nonneg]') AND parent_object_id = OBJECT_ID(N'[procurement].[purchase_order_lines]'))
ALTER TABLE [procurement].[purchase_order_lines] CHECK CONSTRAINT [CK_proc_pol_total_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_purchase_order_lines_line_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[procurement].[purchase_order_lines]'))
ALTER TABLE [procurement].[purchase_order_lines]  WITH CHECK ADD  CONSTRAINT [CK_purchase_order_lines_line_number_nonneg] CHECK  (([line_number] IS NULL OR [line_number]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_purchase_order_lines_line_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[procurement].[purchase_order_lines]'))
ALTER TABLE [procurement].[purchase_order_lines] CHECK CONSTRAINT [CK_purchase_order_lines_line_number_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_purchase_order_lines_quantity_nonneg]') AND parent_object_id = OBJECT_ID(N'[procurement].[purchase_order_lines]'))
ALTER TABLE [procurement].[purchase_order_lines]  WITH CHECK ADD  CONSTRAINT [CK_purchase_order_lines_quantity_nonneg] CHECK  (([quantity] IS NULL OR [quantity]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_purchase_order_lines_quantity_nonneg]') AND parent_object_id = OBJECT_ID(N'[procurement].[purchase_order_lines]'))
ALTER TABLE [procurement].[purchase_order_lines] CHECK CONSTRAINT [CK_purchase_order_lines_quantity_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[tr_purchase_order_lines_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_purchase_order_lines_audit] ON [procurement].[purchase_order_lines]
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
        VALUES (''purchase_order_lines'', ''procurement'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [procurement].[purchase_order_lines] ENABLE TRIGGER [tr_purchase_order_lines_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[TR_purchase_order_lines_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [procurement].[TR_purchase_order_lines_modified_at] ON [procurement].[purchase_order_lines] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [procurement].[purchase_order_lines] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [procurement].[purchase_order_lines] ENABLE TRIGGER [TR_purchase_order_lines_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[trg_audit_procurement_purchase_order_lines]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_procurement_purchase_order_lines] ON [procurement].[purchase_order_lines]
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
                    ''procurement.purchase_order_lines'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [procurement].[purchase_order_lines] ENABLE TRIGGER [trg_audit_procurement_purchase_order_lines]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[purchase_orders]') AND type in (N'U'))
BEGIN
CREATE TABLE [procurement].[purchase_orders](
	[id] [uniqueidentifier] NOT NULL,
	[po_number] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[supplier_id] [uniqueidentifier] NOT NULL,
	[department_id] [uniqueidentifier] NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[order_date] [date] NOT NULL,
	[expected_delivery_date] [date] NULL,
	[total_amount] [decimal](15, 2) NOT NULL,
	[currency] [char](3) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[payment_terms_days] [int] NULL,
	[approved_by] [uniqueidentifier] NULL,
	[approved_at] [datetime2](3) NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[modified_by] [uniqueidentifier] NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[is_demo_data] [bit] NOT NULL,
	[sys_start_time] [datetime2](7) NOT NULL,
	[sys_end_time] [datetime2](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[po_number] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[purchase_orders]') AND name = N'IX_purchase_orders_approved_by_fk')
CREATE NONCLUSTERED INDEX [IX_purchase_orders_approved_by_fk] ON [procurement].[purchase_orders]
(
	[approved_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[purchase_orders]') AND name = N'IX_purchase_orders_company_id')
CREATE NONCLUSTERED INDEX [IX_purchase_orders_company_id] ON [procurement].[purchase_orders]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[purchase_orders]') AND name = N'IX_purchase_orders_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_purchase_orders_created_by_fk] ON [procurement].[purchase_orders]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[purchase_orders]') AND name = N'IX_purchase_orders_department_id_fk')
CREATE NONCLUSTERED INDEX [IX_purchase_orders_department_id_fk] ON [procurement].[purchase_orders]
(
	[department_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[purchase_orders]') AND name = N'IX_purchase_orders_supplier_id_fk')
CREATE NONCLUSTERED INDEX [IX_purchase_orders_supplier_id_fk] ON [procurement].[purchase_orders]
(
	[supplier_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__purchase_ord__id__4DEA58AD]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[purchase_orders] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__purchase___statu__4FD2A11F]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[purchase_orders] ADD  DEFAULT ('draft') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__purchase___order__51BAE991]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[purchase_orders] ADD  DEFAULT (CONVERT([date],getdate())) FOR [order_date]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__purchase___total__52AF0DCA]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[purchase_orders] ADD  DEFAULT ((0)) FOR [total_amount]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__purchase___curre__53A33203]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[purchase_orders] ADD  DEFAULT ('EUR') FOR [currency]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__purchase___is_ac__5497563C]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[purchase_orders] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__purchase___creat__558B7A75]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[purchase_orders] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__purchase___modif__567F9EAE]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[purchase_orders] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__purchase___is_de__3B658CD1]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[purchase_orders] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__purchase___sys_s__3C59B10A]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[purchase_orders] ADD  DEFAULT (sysutcdatetime()) FOR [sys_start_time]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__purchase___sys_e__3D4DD543]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[purchase_orders] ADD  DEFAULT (CONVERT([datetime2](7),'9999-12-31 23:59:59.9999999')) FOR [sys_end_time]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_procurement_purchase_orders_company]') AND parent_object_id = OBJECT_ID(N'[procurement].[purchase_orders]'))
ALTER TABLE [procurement].[purchase_orders]  WITH CHECK ADD  CONSTRAINT [FK_procurement_purchase_orders_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_procurement_purchase_orders_company]') AND parent_object_id = OBJECT_ID(N'[procurement].[purchase_orders]'))
ALTER TABLE [procurement].[purchase_orders] CHECK CONSTRAINT [FK_procurement_purchase_orders_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_purchase_orders_approved_by]') AND parent_object_id = OBJECT_ID(N'[procurement].[purchase_orders]'))
ALTER TABLE [procurement].[purchase_orders]  WITH CHECK ADD  CONSTRAINT [FK_purchase_orders_approved_by] FOREIGN KEY([approved_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_purchase_orders_approved_by]') AND parent_object_id = OBJECT_ID(N'[procurement].[purchase_orders]'))
ALTER TABLE [procurement].[purchase_orders] CHECK CONSTRAINT [FK_purchase_orders_approved_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_purchase_orders_created_by]') AND parent_object_id = OBJECT_ID(N'[procurement].[purchase_orders]'))
ALTER TABLE [procurement].[purchase_orders]  WITH CHECK ADD  CONSTRAINT [FK_purchase_orders_created_by] FOREIGN KEY([created_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_purchase_orders_created_by]') AND parent_object_id = OBJECT_ID(N'[procurement].[purchase_orders]'))
ALTER TABLE [procurement].[purchase_orders] CHECK CONSTRAINT [FK_purchase_orders_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_purchase_orders_department_id]') AND parent_object_id = OBJECT_ID(N'[procurement].[purchase_orders]'))
ALTER TABLE [procurement].[purchase_orders]  WITH CHECK ADD  CONSTRAINT [FK_purchase_orders_department_id] FOREIGN KEY([department_id])
REFERENCES [box00_adn].[departments] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_purchase_orders_department_id]') AND parent_object_id = OBJECT_ID(N'[procurement].[purchase_orders]'))
ALTER TABLE [procurement].[purchase_orders] CHECK CONSTRAINT [FK_purchase_orders_department_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_purchase_orders_supplier_id_to_suppliers]') AND parent_object_id = OBJECT_ID(N'[procurement].[purchase_orders]'))
ALTER TABLE [procurement].[purchase_orders]  WITH CHECK ADD  CONSTRAINT [FK_purchase_orders_supplier_id_to_suppliers] FOREIGN KEY([supplier_id])
REFERENCES [master].[suppliers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_purchase_orders_supplier_id_to_suppliers]') AND parent_object_id = OBJECT_ID(N'[procurement].[purchase_orders]'))
ALTER TABLE [procurement].[purchase_orders] CHECK CONSTRAINT [FK_purchase_orders_supplier_id_to_suppliers]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK__purchase___statu__50C6C558]') AND parent_object_id = OBJECT_ID(N'[procurement].[purchase_orders]'))
ALTER TABLE [procurement].[purchase_orders]  WITH CHECK ADD CHECK  (([status]='cancelled' OR [status]='completed' OR [status]='partial_receipt' OR [status]='confirmed' OR [status]='submitted' OR [status]='draft'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_po_delivery_date_range]') AND parent_object_id = OBJECT_ID(N'[procurement].[purchase_orders]'))
ALTER TABLE [procurement].[purchase_orders]  WITH CHECK ADD  CONSTRAINT [CK_po_delivery_date_range] CHECK  (([expected_delivery_date] IS NULL OR [expected_delivery_date]>='2020-01-01' AND [expected_delivery_date]<=dateadd(year,(5),getdate())))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_po_delivery_date_range]') AND parent_object_id = OBJECT_ID(N'[procurement].[purchase_orders]'))
ALTER TABLE [procurement].[purchase_orders] CHECK CONSTRAINT [CK_po_delivery_date_range]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_proc_po_total_nonneg]') AND parent_object_id = OBJECT_ID(N'[procurement].[purchase_orders]'))
ALTER TABLE [procurement].[purchase_orders]  WITH CHECK ADD  CONSTRAINT [CK_proc_po_total_nonneg] CHECK  (([total_amount] IS NULL OR [total_amount]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_proc_po_total_nonneg]') AND parent_object_id = OBJECT_ID(N'[procurement].[purchase_orders]'))
ALTER TABLE [procurement].[purchase_orders] CHECK CONSTRAINT [CK_proc_po_total_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_purchase_orders_payment_terms_days_nonneg]') AND parent_object_id = OBJECT_ID(N'[procurement].[purchase_orders]'))
ALTER TABLE [procurement].[purchase_orders]  WITH CHECK ADD  CONSTRAINT [CK_purchase_orders_payment_terms_days_nonneg] CHECK  (([payment_terms_days] IS NULL OR [payment_terms_days]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_purchase_orders_payment_terms_days_nonneg]') AND parent_object_id = OBJECT_ID(N'[procurement].[purchase_orders]'))
ALTER TABLE [procurement].[purchase_orders] CHECK CONSTRAINT [CK_purchase_orders_payment_terms_days_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[tr_purchase_orders_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_purchase_orders_audit] ON [procurement].[purchase_orders]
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
        VALUES (''purchase_orders'', ''procurement'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [procurement].[purchase_orders] ENABLE TRIGGER [tr_purchase_orders_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[TR_purchase_orders_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [procurement].[TR_purchase_orders_modified_at] ON [procurement].[purchase_orders] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [procurement].[purchase_orders] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [procurement].[purchase_orders] ENABLE TRIGGER [TR_purchase_orders_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[trg_audit_procurement_purchase_orders]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_procurement_purchase_orders] ON [procurement].[purchase_orders]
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
                    ''procurement.purchase_orders'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [procurement].[purchase_orders] ENABLE TRIGGER [trg_audit_procurement_purchase_orders]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[purchase_orders_History]') AND type in (N'U'))
BEGIN
CREATE TABLE [procurement].[purchase_orders_History](
	[id] [uniqueidentifier] NOT NULL,
	[po_number] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[supplier_id] [uniqueidentifier] NOT NULL,
	[department_id] [uniqueidentifier] NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[order_date] [date] NOT NULL,
	[expected_delivery_date] [date] NULL,
	[total_amount] [decimal](15, 2) NOT NULL,
	[currency] [char](3) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[payment_terms_days] [int] NULL,
	[approved_by] [uniqueidentifier] NULL,
	[approved_at] [datetime2](3) NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[modified_by] [uniqueidentifier] NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[is_demo_data] [bit] NOT NULL,
	[sys_start_time] [datetime2](7) NOT NULL,
	[sys_end_time] [datetime2](7) NOT NULL
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[purchase_orders_History]') AND name = N'ix_purchase_orders_History')
CREATE CLUSTERED INDEX [ix_purchase_orders_History] ON [procurement].[purchase_orders_History]
(
	[sys_end_time] ASC,
	[sys_start_time] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[trg_audit_procurement_purchase_orders_History]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [procurement].[trg_audit_procurement_purchase_orders_History] ON [procurement].[purchase_orders_History]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''procurement.purchase_orders_History'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [procurement].[purchase_orders_History] ENABLE TRIGGER [trg_audit_procurement_purchase_orders_History]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[purchase_requisitions]') AND type in (N'U'))
BEGIN
CREATE TABLE [procurement].[purchase_requisitions](
	[id] [uniqueidentifier] NOT NULL,
	[requisition_code]  AS ('REQ-'+right('000000'+CONVERT([varchar](6),[req_seq]),(6))) PERSISTED,
	[req_seq] [int] IDENTITY(1,1) NOT NULL,
	[project_id] [uniqueidentifier] NULL,
	[manufacturing_order_id] [uniqueidentifier] NULL,
	[requester_id] [uniqueidentifier] NOT NULL,
	[department_id] [uniqueidentifier] NOT NULL,
	[urgency] [varchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[status] [varchar](15) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[required_date] [date] NULL,
	[approved_by] [uniqueidentifier] NULL,
	[approved_at] [datetime2](7) NULL,
	[purchase_order_id] [uniqueidentifier] NULL,
	[total_estimated_eur] [decimal](12, 2) NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
	[company_id] [uniqueidentifier] NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_purchase_req] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[purchase_requisitions]') AND name = N'idx_FK_pr_dept')
CREATE NONCLUSTERED INDEX [idx_FK_pr_dept] ON [procurement].[purchase_requisitions]
(
	[department_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[purchase_requisitions]') AND name = N'idx_FK_pr_requester')
CREATE NONCLUSTERED INDEX [idx_FK_pr_requester] ON [procurement].[purchase_requisitions]
(
	[requester_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[purchase_requisitions]') AND name = N'idx_FK_procurement_purchase_requisitions_compan')
CREATE NONCLUSTERED INDEX [idx_FK_procurement_purchase_requisitions_compan] ON [procurement].[purchase_requisitions]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[purchase_requisitions]') AND name = N'IX_purchase_requisitions_approved_by_fk')
CREATE NONCLUSTERED INDEX [IX_purchase_requisitions_approved_by_fk] ON [procurement].[purchase_requisitions]
(
	[approved_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[purchase_requisitions]') AND name = N'IX_purchase_requisitions_manufacturing_order_id_fk')
CREATE NONCLUSTERED INDEX [IX_purchase_requisitions_manufacturing_order_id_fk] ON [procurement].[purchase_requisitions]
(
	[manufacturing_order_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[purchase_requisitions]') AND name = N'IX_purchase_requisitions_project_id_fk')
CREATE NONCLUSTERED INDEX [IX_purchase_requisitions_project_id_fk] ON [procurement].[purchase_requisitions]
(
	[project_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[purchase_requisitions]') AND name = N'IX_purchase_requisitions_purchase_order_id_fk')
CREATE NONCLUSTERED INDEX [IX_purchase_requisitions_purchase_order_id_fk] ON [procurement].[purchase_requisitions]
(
	[purchase_order_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__purchase_req__id__70B471FD]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[purchase_requisitions] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__purchase___urgen__71A89636]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[purchase_requisitions] ADD  DEFAULT ('normal') FOR [urgency]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__purchase___statu__729CBA6F]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[purchase_requisitions] ADD  DEFAULT ('draft') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__purchase___creat__7390DEA8]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[purchase_requisitions] ADD  DEFAULT (getutcdate()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__purchase___modif__4DF7A7AA]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[purchase_requisitions] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__purchase___is_de__3E41F97C]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[purchase_requisitions] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[fk_pr_dept]') AND parent_object_id = OBJECT_ID(N'[procurement].[purchase_requisitions]'))
ALTER TABLE [procurement].[purchase_requisitions]  WITH CHECK ADD  CONSTRAINT [fk_pr_dept] FOREIGN KEY([department_id])
REFERENCES [box00_adn].[departments] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[fk_pr_dept]') AND parent_object_id = OBJECT_ID(N'[procurement].[purchase_requisitions]'))
ALTER TABLE [procurement].[purchase_requisitions] CHECK CONSTRAINT [fk_pr_dept]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[fk_pr_requester]') AND parent_object_id = OBJECT_ID(N'[procurement].[purchase_requisitions]'))
ALTER TABLE [procurement].[purchase_requisitions]  WITH CHECK ADD  CONSTRAINT [fk_pr_requester] FOREIGN KEY([requester_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[fk_pr_requester]') AND parent_object_id = OBJECT_ID(N'[procurement].[purchase_requisitions]'))
ALTER TABLE [procurement].[purchase_requisitions] CHECK CONSTRAINT [fk_pr_requester]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_procurement_purchase_requisitions_company]') AND parent_object_id = OBJECT_ID(N'[procurement].[purchase_requisitions]'))
ALTER TABLE [procurement].[purchase_requisitions]  WITH CHECK ADD  CONSTRAINT [FK_procurement_purchase_requisitions_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_procurement_purchase_requisitions_company]') AND parent_object_id = OBJECT_ID(N'[procurement].[purchase_requisitions]'))
ALTER TABLE [procurement].[purchase_requisitions] CHECK CONSTRAINT [FK_procurement_purchase_requisitions_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_purchase_requisitions_approved_by]') AND parent_object_id = OBJECT_ID(N'[procurement].[purchase_requisitions]'))
ALTER TABLE [procurement].[purchase_requisitions]  WITH CHECK ADD  CONSTRAINT [FK_purchase_requisitions_approved_by] FOREIGN KEY([approved_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_purchase_requisitions_approved_by]') AND parent_object_id = OBJECT_ID(N'[procurement].[purchase_requisitions]'))
ALTER TABLE [procurement].[purchase_requisitions] CHECK CONSTRAINT [FK_purchase_requisitions_approved_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_purchase_requisitions_manufacturing_order_id_to_manufacturing_orders]') AND parent_object_id = OBJECT_ID(N'[procurement].[purchase_requisitions]'))
ALTER TABLE [procurement].[purchase_requisitions]  WITH CHECK ADD  CONSTRAINT [FK_purchase_requisitions_manufacturing_order_id_to_manufacturing_orders] FOREIGN KEY([manufacturing_order_id])
REFERENCES [maintenance].[manufacturing_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_purchase_requisitions_manufacturing_order_id_to_manufacturing_orders]') AND parent_object_id = OBJECT_ID(N'[procurement].[purchase_requisitions]'))
ALTER TABLE [procurement].[purchase_requisitions] CHECK CONSTRAINT [FK_purchase_requisitions_manufacturing_order_id_to_manufacturing_orders]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_purchase_requisitions_project_id]') AND parent_object_id = OBJECT_ID(N'[procurement].[purchase_requisitions]'))
ALTER TABLE [procurement].[purchase_requisitions]  WITH CHECK ADD  CONSTRAINT [FK_purchase_requisitions_project_id] FOREIGN KEY([project_id])
REFERENCES [engineering].[design_projects] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_purchase_requisitions_project_id]') AND parent_object_id = OBJECT_ID(N'[procurement].[purchase_requisitions]'))
ALTER TABLE [procurement].[purchase_requisitions] CHECK CONSTRAINT [FK_purchase_requisitions_project_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_purchase_requisitions_purchase_order_id]') AND parent_object_id = OBJECT_ID(N'[procurement].[purchase_requisitions]'))
ALTER TABLE [procurement].[purchase_requisitions]  WITH CHECK ADD  CONSTRAINT [FK_purchase_requisitions_purchase_order_id] FOREIGN KEY([purchase_order_id])
REFERENCES [procurement].[purchase_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_purchase_requisitions_purchase_order_id]') AND parent_object_id = OBJECT_ID(N'[procurement].[purchase_requisitions]'))
ALTER TABLE [procurement].[purchase_requisitions] CHECK CONSTRAINT [FK_purchase_requisitions_purchase_order_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CHK_procurement_purchase_requisitions_total_estimated_eur_nn]') AND parent_object_id = OBJECT_ID(N'[procurement].[purchase_requisitions]'))
ALTER TABLE [procurement].[purchase_requisitions]  WITH CHECK ADD  CONSTRAINT [CHK_procurement_purchase_requisitions_total_estimated_eur_nn] CHECK  (([total_estimated_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CHK_procurement_purchase_requisitions_total_estimated_eur_nn]') AND parent_object_id = OBJECT_ID(N'[procurement].[purchase_requisitions]'))
ALTER TABLE [procurement].[purchase_requisitions] CHECK CONSTRAINT [CHK_procurement_purchase_requisitions_total_estimated_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[ck_pr_status]') AND parent_object_id = OBJECT_ID(N'[procurement].[purchase_requisitions]'))
ALTER TABLE [procurement].[purchase_requisitions]  WITH CHECK ADD  CONSTRAINT [ck_pr_status] CHECK  (([status]='cancelled' OR [status]='received' OR [status]='ordered' OR [status]='rejected' OR [status]='approved' OR [status]='pending_approval' OR [status]='draft'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[ck_pr_status]') AND parent_object_id = OBJECT_ID(N'[procurement].[purchase_requisitions]'))
ALTER TABLE [procurement].[purchase_requisitions] CHECK CONSTRAINT [ck_pr_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[ck_pr_urgency]') AND parent_object_id = OBJECT_ID(N'[procurement].[purchase_requisitions]'))
ALTER TABLE [procurement].[purchase_requisitions]  WITH CHECK ADD  CONSTRAINT [ck_pr_urgency] CHECK  (([urgency]='critical' OR [urgency]='high' OR [urgency]='normal' OR [urgency]='low'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[ck_pr_urgency]') AND parent_object_id = OBJECT_ID(N'[procurement].[purchase_requisitions]'))
ALTER TABLE [procurement].[purchase_requisitions] CHECK CONSTRAINT [ck_pr_urgency]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[tr_purchase_requisitions_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_purchase_requisitions_audit] ON [procurement].[purchase_requisitions]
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
        VALUES (''purchase_requisitions'', ''procurement'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [procurement].[purchase_requisitions] ENABLE TRIGGER [tr_purchase_requisitions_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[TR_purchase_requisitions_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [procurement].[TR_purchase_requisitions_modified_at] ON [procurement].[purchase_requisitions] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [procurement].[purchase_requisitions] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [procurement].[purchase_requisitions] ENABLE TRIGGER [TR_purchase_requisitions_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[trg_audit_procurement_purchase_requisitions]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_procurement_purchase_requisitions] ON [procurement].[purchase_requisitions]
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
                    ''procurement.purchase_requisitions'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [procurement].[purchase_requisitions] ENABLE TRIGGER [trg_audit_procurement_purchase_requisitions]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[requisition_lines]') AND type in (N'U'))
BEGIN
CREATE TABLE [procurement].[requisition_lines](
	[id] [uniqueidentifier] NOT NULL,
	[requisition_id] [uniqueidentifier] NOT NULL,
	[material_id] [uniqueidentifier] NULL,
	[description] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[quantity] [decimal](10, 2) NOT NULL,
	[unit] [varchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[estimated_unit_price_eur] [decimal](10, 2) NULL,
	[estimated_total_eur]  AS ([quantity]*isnull([estimated_unit_price_eur],(0))) PERSISTED,
	[preferred_supplier_id] [uniqueidentifier] NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_req_lines] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[requisition_lines]') AND name = N'idx_FK_rl_req')
CREATE NONCLUSTERED INDEX [idx_FK_rl_req] ON [procurement].[requisition_lines]
(
	[requisition_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[requisition_lines]') AND name = N'IX_requisition_lines_material_id_fk')
CREATE NONCLUSTERED INDEX [IX_requisition_lines_material_id_fk] ON [procurement].[requisition_lines]
(
	[material_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__requisition___id__7A3DDC37]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[requisition_lines] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__requisitio__unit__7B320070]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[requisition_lines] ADD  DEFAULT ('pcs') FOR [unit]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__requisiti__creat__6E57F396]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[requisition_lines] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__requisiti__modif__63E6E8C9]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[requisition_lines] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__requisiti__is_de__3F361DB5]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[requisition_lines] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_requisition_lines_material_id_to_materials]') AND parent_object_id = OBJECT_ID(N'[procurement].[requisition_lines]'))
ALTER TABLE [procurement].[requisition_lines]  WITH CHECK ADD  CONSTRAINT [FK_requisition_lines_material_id_to_materials] FOREIGN KEY([material_id])
REFERENCES [master].[materials] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_requisition_lines_material_id_to_materials]') AND parent_object_id = OBJECT_ID(N'[procurement].[requisition_lines]'))
ALTER TABLE [procurement].[requisition_lines] CHECK CONSTRAINT [FK_requisition_lines_material_id_to_materials]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[fk_rl_req]') AND parent_object_id = OBJECT_ID(N'[procurement].[requisition_lines]'))
ALTER TABLE [procurement].[requisition_lines]  WITH CHECK ADD  CONSTRAINT [fk_rl_req] FOREIGN KEY([requisition_id])
REFERENCES [procurement].[purchase_requisitions] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[fk_rl_req]') AND parent_object_id = OBJECT_ID(N'[procurement].[requisition_lines]'))
ALTER TABLE [procurement].[requisition_lines] CHECK CONSTRAINT [fk_rl_req]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CHK_procurement_requisition_lines_estimated_total_eur_nn]') AND parent_object_id = OBJECT_ID(N'[procurement].[requisition_lines]'))
ALTER TABLE [procurement].[requisition_lines]  WITH CHECK ADD  CONSTRAINT [CHK_procurement_requisition_lines_estimated_total_eur_nn] CHECK  (([estimated_total_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CHK_procurement_requisition_lines_estimated_total_eur_nn]') AND parent_object_id = OBJECT_ID(N'[procurement].[requisition_lines]'))
ALTER TABLE [procurement].[requisition_lines] CHECK CONSTRAINT [CHK_procurement_requisition_lines_estimated_total_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CHK_procurement_requisition_lines_estimated_unit_price_eur_nn]') AND parent_object_id = OBJECT_ID(N'[procurement].[requisition_lines]'))
ALTER TABLE [procurement].[requisition_lines]  WITH CHECK ADD  CONSTRAINT [CHK_procurement_requisition_lines_estimated_unit_price_eur_nn] CHECK  (([estimated_unit_price_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CHK_procurement_requisition_lines_estimated_unit_price_eur_nn]') AND parent_object_id = OBJECT_ID(N'[procurement].[requisition_lines]'))
ALTER TABLE [procurement].[requisition_lines] CHECK CONSTRAINT [CHK_procurement_requisition_lines_estimated_unit_price_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_requisition_lines_quantity_nonneg]') AND parent_object_id = OBJECT_ID(N'[procurement].[requisition_lines]'))
ALTER TABLE [procurement].[requisition_lines]  WITH CHECK ADD  CONSTRAINT [CK_requisition_lines_quantity_nonneg] CHECK  (([quantity] IS NULL OR [quantity]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_requisition_lines_quantity_nonneg]') AND parent_object_id = OBJECT_ID(N'[procurement].[requisition_lines]'))
ALTER TABLE [procurement].[requisition_lines] CHECK CONSTRAINT [CK_requisition_lines_quantity_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_requisition_qty]') AND parent_object_id = OBJECT_ID(N'[procurement].[requisition_lines]'))
ALTER TABLE [procurement].[requisition_lines]  WITH CHECK ADD  CONSTRAINT [CK_requisition_qty] CHECK  (([quantity]>(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_requisition_qty]') AND parent_object_id = OBJECT_ID(N'[procurement].[requisition_lines]'))
ALTER TABLE [procurement].[requisition_lines] CHECK CONSTRAINT [CK_requisition_qty]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[tr_requisition_lines_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_requisition_lines_audit] ON [procurement].[requisition_lines]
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
        VALUES (''requisition_lines'', ''procurement'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [procurement].[requisition_lines] ENABLE TRIGGER [tr_requisition_lines_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[TR_requisition_lines_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [procurement].[TR_requisition_lines_modified_at] ON [procurement].[requisition_lines] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [procurement].[requisition_lines] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [procurement].[requisition_lines] ENABLE TRIGGER [TR_requisition_lines_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[trg_audit_procurement_requisition_lines]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_procurement_requisition_lines] ON [procurement].[requisition_lines]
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
                    ''procurement.requisition_lines'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [procurement].[requisition_lines] ENABLE TRIGGER [trg_audit_procurement_requisition_lines]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[subcontract_certificates]') AND type in (N'U'))
BEGIN
CREATE TABLE [procurement].[subcontract_certificates](
	[id] [uniqueidentifier] NOT NULL,
	[order_id] [uniqueidentifier] NOT NULL,
	[shipment_id] [uniqueidentifier] NULL,
	[certificate_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[certificate_code] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[result_value] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[result_ok] [bit] NULL,
	[specification_met] [bit] NULL,
	[file_path] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[verified_by] [uniqueidentifier] NULL,
	[verified_at] [datetime2](7) NULL,
	[document_chain_id] [uniqueidentifier] NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_cert_code] UNIQUE NONCLUSTERED 
(
	[certificate_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[subcontract_certificates]') AND name = N'IX_subcontract_certificates_document_chain_id_fk')
CREATE NONCLUSTERED INDEX [IX_subcontract_certificates_document_chain_id_fk] ON [procurement].[subcontract_certificates]
(
	[document_chain_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[subcontract_certificates]') AND name = N'IX_subcontract_certificates_order_id')
CREATE NONCLUSTERED INDEX [IX_subcontract_certificates_order_id] ON [procurement].[subcontract_certificates]
(
	[order_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[subcontract_certificates]') AND name = N'IX_subcontract_certificates_shipment_id')
CREATE NONCLUSTERED INDEX [IX_subcontract_certificates_shipment_id] ON [procurement].[subcontract_certificates]
(
	[shipment_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__subcontract___id__7EF86FB3]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[subcontract_certificates] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__subcontra__certi__7FEC93EC]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[subcontract_certificates] ADD  DEFAULT ('dureza') FOR [certificate_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__subcontra__creat__01D4DC5E]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[subcontract_certificates] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__subcontra__modif__6B880A91]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[subcontract_certificates] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__subcontra__is_de__402A41EE]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[subcontract_certificates] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_cert_order]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_certificates]'))
ALTER TABLE [procurement].[subcontract_certificates]  WITH CHECK ADD  CONSTRAINT [FK_cert_order] FOREIGN KEY([order_id])
REFERENCES [procurement].[subcontract_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_cert_order]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_certificates]'))
ALTER TABLE [procurement].[subcontract_certificates] CHECK CONSTRAINT [FK_cert_order]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_cert_shipment]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_certificates]'))
ALTER TABLE [procurement].[subcontract_certificates]  WITH CHECK ADD  CONSTRAINT [FK_cert_shipment] FOREIGN KEY([shipment_id])
REFERENCES [procurement].[subcontract_shipments] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_cert_shipment]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_certificates]'))
ALTER TABLE [procurement].[subcontract_certificates] CHECK CONSTRAINT [FK_cert_shipment]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_subcontract_certificates_document_chain_id]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_certificates]'))
ALTER TABLE [procurement].[subcontract_certificates]  WITH CHECK ADD  CONSTRAINT [FK_subcontract_certificates_document_chain_id] FOREIGN KEY([document_chain_id])
REFERENCES [quality].[document_chain] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_subcontract_certificates_document_chain_id]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_certificates]'))
ALTER TABLE [procurement].[subcontract_certificates] CHECK CONSTRAINT [FK_subcontract_certificates_document_chain_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_cert_type]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_certificates]'))
ALTER TABLE [procurement].[subcontract_certificates]  WITH CHECK ADD  CONSTRAINT [CK_cert_type] CHECK  (([certificate_type]='material' OR [certificate_type]='dimensional' OR [certificate_type]='recubrimiento' OR [certificate_type]='dureza'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_cert_type]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_certificates]'))
ALTER TABLE [procurement].[subcontract_certificates] CHECK CONSTRAINT [CK_cert_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[tr_subcontract_certificates_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_subcontract_certificates_audit] ON [procurement].[subcontract_certificates]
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
        VALUES (''subcontract_certificates'', ''procurement'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [procurement].[subcontract_certificates] ENABLE TRIGGER [tr_subcontract_certificates_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[TR_subcontract_certificates_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [procurement].[TR_subcontract_certificates_modified_at] ON [procurement].[subcontract_certificates] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [procurement].[subcontract_certificates] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [procurement].[subcontract_certificates] ENABLE TRIGGER [TR_subcontract_certificates_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[trg_audit_procurement_subcontract_certificates]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_procurement_subcontract_certificates] ON [procurement].[subcontract_certificates]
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
                    ''procurement.subcontract_certificates'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [procurement].[subcontract_certificates] ENABLE TRIGGER [trg_audit_procurement_subcontract_certificates]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[subcontract_order_tracking]') AND type in (N'U'))
BEGIN
CREATE TABLE [procurement].[subcontract_order_tracking](
	[id] [uniqueidentifier] NOT NULL,
	[order_id] [uniqueidentifier] NOT NULL,
	[event_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[event_at] [datetime2](7) NOT NULL,
	[event_by] [uniqueidentifier] NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[payload_json] [nvarchar](2000) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [PK_subc_order_tracking] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[subcontract_order_tracking]') AND name = N'IX_procurement_subcontract_order_tracking_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_procurement_subcontract_order_tracking_company_id_fk] ON [procurement].[subcontract_order_tracking]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[subcontract_order_tracking]') AND name = N'IX_procurement_subcontract_order_tracking_event_by_fk')
CREATE NONCLUSTERED INDEX [IX_procurement_subcontract_order_tracking_event_by_fk] ON [procurement].[subcontract_order_tracking]
(
	[event_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[subcontract_order_tracking]') AND name = N'IX_subc_order_tracking_event_type')
CREATE NONCLUSTERED INDEX [IX_subc_order_tracking_event_type] ON [procurement].[subcontract_order_tracking]
(
	[event_type] ASC,
	[event_at] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[subcontract_order_tracking]') AND name = N'IX_subc_order_tracking_order_id')
CREATE NONCLUSTERED INDEX [IX_subc_order_tracking_order_id] ON [procurement].[subcontract_order_tracking]
(
	[order_id] ASC,
	[event_at] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__subcontract___id__5841C2A1]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[subcontract_order_tracking] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__subcontra__event__5935E6DA]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[subcontract_order_tracking] ADD  DEFAULT (sysutcdatetime()) FOR [event_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__subcontra__creat__5A2A0B13]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[subcontract_order_tracking] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF_subcontract_order_tracking_is_demo_data_session]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[subcontract_order_tracking] ADD  CONSTRAINT [DF_subcontract_order_tracking_is_demo_data_session]  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_subc_order_tracking_company]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_order_tracking]'))
ALTER TABLE [procurement].[subcontract_order_tracking]  WITH CHECK ADD  CONSTRAINT [FK_subc_order_tracking_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_subc_order_tracking_company]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_order_tracking]'))
ALTER TABLE [procurement].[subcontract_order_tracking] CHECK CONSTRAINT [FK_subc_order_tracking_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_subc_order_tracking_order]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_order_tracking]'))
ALTER TABLE [procurement].[subcontract_order_tracking]  WITH CHECK ADD  CONSTRAINT [FK_subc_order_tracking_order] FOREIGN KEY([order_id])
REFERENCES [procurement].[subcontract_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_subc_order_tracking_order]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_order_tracking]'))
ALTER TABLE [procurement].[subcontract_order_tracking] CHECK CONSTRAINT [FK_subc_order_tracking_order]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_subc_order_tracking_staff]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_order_tracking]'))
ALTER TABLE [procurement].[subcontract_order_tracking]  WITH CHECK ADD  CONSTRAINT [FK_subc_order_tracking_staff] FOREIGN KEY([event_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_subc_order_tracking_staff]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_order_tracking]'))
ALTER TABLE [procurement].[subcontract_order_tracking] CHECK CONSTRAINT [FK_subc_order_tracking_staff]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CHK_subc_ot_event_type]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_order_tracking]'))
ALTER TABLE [procurement].[subcontract_order_tracking]  WITH CHECK ADD  CONSTRAINT [CHK_subc_ot_event_type] CHECK  (([event_type]='cancelled' OR [event_type]='rejected' OR [event_type]='verified' OR [event_type]='qc_fail' OR [event_type]='qc_pass' OR [event_type]='received' OR [event_type]='in_progress' OR [event_type]='confirmed' OR [event_type]='sent' OR [event_type]='created'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CHK_subc_ot_event_type]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_order_tracking]'))
ALTER TABLE [procurement].[subcontract_order_tracking] CHECK CONSTRAINT [CHK_subc_ot_event_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[trg_audit_procurement_subcontract_order_tracking]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [procurement].[trg_audit_procurement_subcontract_order_tracking] ON [procurement].[subcontract_order_tracking]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''procurement.subcontract_order_tracking'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [procurement].[subcontract_order_tracking] ENABLE TRIGGER [trg_audit_procurement_subcontract_order_tracking]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[subcontract_orders]') AND type in (N'U'))
BEGIN
CREATE TABLE [procurement].[subcontract_orders](
	[id] [uniqueidentifier] NOT NULL,
	[order_code] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[wo_id] [uniqueidentifier] NULL,
	[component_def_id] [uniqueidentifier] NULL,
	[supplier_id] [uniqueidentifier] NULL,
	[supplier_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[service_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[specification] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[quantity] [int] NOT NULL,
	[unit_price_eur] [decimal](12, 2) NULL,
	[total_eur] [decimal](12, 2) NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[delivery_date_requested] [date] NULL,
	[delivery_date_confirmed] [date] NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[sent_at] [datetime2](7) NULL,
	[sent_by] [uniqueidentifier] NULL,
	[received_at] [datetime2](7) NULL,
	[received_qty] [int] NULL,
	[rejected_qty] [int] NULL,
	[rejection_reason] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[qc_at] [datetime2](7) NULL,
	[qc_result] [varchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[qc_inspector_id] [uniqueidentifier] NULL,
	[is_demo_data] [bit] NOT NULL,
	[sys_start_time] [datetime2](7) NOT NULL,
	[sys_end_time] [datetime2](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_suborder_code] UNIQUE NONCLUSTERED 
(
	[order_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[subcontract_orders]') AND name = N'IX_subcontract_orders_company_id')
CREATE NONCLUSTERED INDEX [IX_subcontract_orders_company_id] ON [procurement].[subcontract_orders]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[subcontract_orders]') AND name = N'IX_subcontract_orders_component_def_id_fk')
CREATE NONCLUSTERED INDEX [IX_subcontract_orders_component_def_id_fk] ON [procurement].[subcontract_orders]
(
	[component_def_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[subcontract_orders]') AND name = N'IX_subcontract_orders_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_subcontract_orders_created_by_fk] ON [procurement].[subcontract_orders]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[subcontract_orders]') AND name = N'IX_subcontract_orders_status')
CREATE NONCLUSTERED INDEX [IX_subcontract_orders_status] ON [procurement].[subcontract_orders]
(
	[status] ASC
)
INCLUDE([supplier_name],[delivery_date_requested]) 
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[subcontract_orders]') AND name = N'IX_subcontract_orders_supplier_id_fk')
CREATE NONCLUSTERED INDEX [IX_subcontract_orders_supplier_id_fk] ON [procurement].[subcontract_orders]
(
	[supplier_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[subcontract_orders]') AND name = N'IX_subcontract_orders_wo_id_fk')
CREATE NONCLUSTERED INDEX [IX_subcontract_orders_wo_id_fk] ON [procurement].[subcontract_orders]
(
	[wo_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__subcontract___id__69092E94]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[subcontract_orders] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__subcontra__servi__6AF17706]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[subcontract_orders] ADD  DEFAULT ('otro') FOR [service_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__subcontra__quant__6CD9BF78]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[subcontract_orders] ADD  DEFAULT ((1)) FOR [quantity]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__subcontra__statu__6DCDE3B1]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[subcontract_orders] ADD  DEFAULT ('borrador') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__subcontra__creat__6FB62C23]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[subcontract_orders] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__subcontra__modif__70AA505C]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[subcontract_orders] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__subcontra__is_ac__719E7495]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[subcontract_orders] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__subcontra__is_de__411E6627]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[subcontract_orders] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__subcontra__sys_s__42128A60]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[subcontract_orders] ADD  DEFAULT (sysutcdatetime()) FOR [sys_start_time]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__subcontra__sys_e__4306AE99]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[subcontract_orders] ADD  DEFAULT (CONVERT([datetime2](7),'9999-12-31 23:59:59.9999999')) FOR [sys_end_time]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_procurement_subcontract_orders_company]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_orders]'))
ALTER TABLE [procurement].[subcontract_orders]  WITH CHECK ADD  CONSTRAINT [FK_procurement_subcontract_orders_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_procurement_subcontract_orders_company]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_orders]'))
ALTER TABLE [procurement].[subcontract_orders] CHECK CONSTRAINT [FK_procurement_subcontract_orders_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_subcontract_orders_component_def_id_to_die_components]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_orders]'))
ALTER TABLE [procurement].[subcontract_orders]  WITH CHECK ADD  CONSTRAINT [FK_subcontract_orders_component_def_id_to_die_components] FOREIGN KEY([component_def_id])
REFERENCES [engineering].[die_components] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_subcontract_orders_component_def_id_to_die_components]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_orders]'))
ALTER TABLE [procurement].[subcontract_orders] CHECK CONSTRAINT [FK_subcontract_orders_component_def_id_to_die_components]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_subcontract_orders_created_by]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_orders]'))
ALTER TABLE [procurement].[subcontract_orders]  WITH CHECK ADD  CONSTRAINT [FK_subcontract_orders_created_by] FOREIGN KEY([created_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_subcontract_orders_created_by]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_orders]'))
ALTER TABLE [procurement].[subcontract_orders] CHECK CONSTRAINT [FK_subcontract_orders_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_subcontract_orders_supplier_id_to_suppliers]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_orders]'))
ALTER TABLE [procurement].[subcontract_orders]  WITH CHECK ADD  CONSTRAINT [FK_subcontract_orders_supplier_id_to_suppliers] FOREIGN KEY([supplier_id])
REFERENCES [master].[suppliers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_subcontract_orders_supplier_id_to_suppliers]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_orders]'))
ALTER TABLE [procurement].[subcontract_orders] CHECK CONSTRAINT [FK_subcontract_orders_supplier_id_to_suppliers]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_subcontract_orders_wo_id]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_orders]'))
ALTER TABLE [procurement].[subcontract_orders]  WITH CHECK ADD  CONSTRAINT [FK_subcontract_orders_wo_id] FOREIGN KEY([wo_id])
REFERENCES [maintenance].[work_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_subcontract_orders_wo_id]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_orders]'))
ALTER TABLE [procurement].[subcontract_orders] CHECK CONSTRAINT [FK_subcontract_orders_wo_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CHK_procurement_subcontract_orders_total_eur_nn]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_orders]'))
ALTER TABLE [procurement].[subcontract_orders]  WITH CHECK ADD  CONSTRAINT [CHK_procurement_subcontract_orders_total_eur_nn] CHECK  (([total_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CHK_procurement_subcontract_orders_total_eur_nn]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_orders]'))
ALTER TABLE [procurement].[subcontract_orders] CHECK CONSTRAINT [CHK_procurement_subcontract_orders_total_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_subcontract_orders_quantity_nonneg]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_orders]'))
ALTER TABLE [procurement].[subcontract_orders]  WITH CHECK ADD  CONSTRAINT [CK_subcontract_orders_quantity_nonneg] CHECK  (([quantity] IS NULL OR [quantity]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_subcontract_orders_quantity_nonneg]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_orders]'))
ALTER TABLE [procurement].[subcontract_orders] CHECK CONSTRAINT [CK_subcontract_orders_quantity_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_subcontract_price]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_orders]'))
ALTER TABLE [procurement].[subcontract_orders]  WITH CHECK ADD  CONSTRAINT [CK_subcontract_price] CHECK  (([unit_price_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_subcontract_price]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_orders]'))
ALTER TABLE [procurement].[subcontract_orders] CHECK CONSTRAINT [CK_subcontract_price]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_subcontract_qty]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_orders]'))
ALTER TABLE [procurement].[subcontract_orders]  WITH CHECK ADD  CONSTRAINT [CK_subcontract_qty] CHECK  (([quantity]>(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_subcontract_qty]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_orders]'))
ALTER TABLE [procurement].[subcontract_orders] CHECK CONSTRAINT [CK_subcontract_qty]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_suborder_status]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_orders]'))
ALTER TABLE [procurement].[subcontract_orders]  WITH CHECK ADD  CONSTRAINT [CK_suborder_status] CHECK  (([status]='rechazado' OR [status]='verificado' OR [status]='recibido' OR [status]='en_proceso' OR [status]='confirmado' OR [status]='enviado' OR [status]='borrador'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_suborder_status]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_orders]'))
ALTER TABLE [procurement].[subcontract_orders] CHECK CONSTRAINT [CK_suborder_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_suborder_svc]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_orders]'))
ALTER TABLE [procurement].[subcontract_orders]  WITH CHECK ADD  CONSTRAINT [CK_suborder_svc] CHECK  (([service_type]='otro' OR [service_type]='mecanizado' OR [service_type]='rectificado' OR [service_type]='recubrimiento' OR [service_type]='tratamiento_termico'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_suborder_svc]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_orders]'))
ALTER TABLE [procurement].[subcontract_orders] CHECK CONSTRAINT [CK_suborder_svc]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[tr_subcontract_orders_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_subcontract_orders_audit] ON [procurement].[subcontract_orders]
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
        VALUES (''subcontract_orders'', ''procurement'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [procurement].[subcontract_orders] ENABLE TRIGGER [tr_subcontract_orders_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[TR_subcontract_orders_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [procurement].[TR_subcontract_orders_modified_at] ON [procurement].[subcontract_orders] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [procurement].[subcontract_orders] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [procurement].[subcontract_orders] ENABLE TRIGGER [TR_subcontract_orders_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[trg_audit_procurement_subcontract_orders]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_procurement_subcontract_orders] ON [procurement].[subcontract_orders]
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
                    ''procurement.subcontract_orders'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [procurement].[subcontract_orders] ENABLE TRIGGER [trg_audit_procurement_subcontract_orders]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[subcontract_orders_History]') AND type in (N'U'))
BEGIN
CREATE TABLE [procurement].[subcontract_orders_History](
	[id] [uniqueidentifier] NOT NULL,
	[order_code] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[wo_id] [uniqueidentifier] NULL,
	[component_def_id] [uniqueidentifier] NULL,
	[supplier_id] [uniqueidentifier] NULL,
	[supplier_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[service_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[specification] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[quantity] [int] NOT NULL,
	[unit_price_eur] [decimal](12, 2) NULL,
	[total_eur] [decimal](12, 2) NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[delivery_date_requested] [date] NULL,
	[delivery_date_confirmed] [date] NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[sent_at] [datetime2](7) NULL,
	[sent_by] [uniqueidentifier] NULL,
	[received_at] [datetime2](7) NULL,
	[received_qty] [int] NULL,
	[rejected_qty] [int] NULL,
	[rejection_reason] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[qc_at] [datetime2](7) NULL,
	[qc_result] [varchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[qc_inspector_id] [uniqueidentifier] NULL,
	[is_demo_data] [bit] NOT NULL,
	[sys_start_time] [datetime2](7) NOT NULL,
	[sys_end_time] [datetime2](7) NOT NULL
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[subcontract_orders_History]') AND name = N'ix_subcontract_orders_History')
CREATE CLUSTERED INDEX [ix_subcontract_orders_History] ON [procurement].[subcontract_orders_History]
(
	[sys_end_time] ASC,
	[sys_start_time] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[trg_audit_procurement_subcontract_orders_History]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [procurement].[trg_audit_procurement_subcontract_orders_History] ON [procurement].[subcontract_orders_History]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''procurement.subcontract_orders_History'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [procurement].[subcontract_orders_History] ENABLE TRIGGER [trg_audit_procurement_subcontract_orders_History]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[subcontract_shipments]') AND type in (N'U'))
BEGIN
CREATE TABLE [procurement].[subcontract_shipments](
	[id] [uniqueidentifier] NOT NULL,
	[order_id] [uniqueidentifier] NOT NULL,
	[shipment_type] [varchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[shipment_code] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[quantity] [int] NOT NULL,
	[weight_kg] [decimal](10, 2) NULL,
	[carrier] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[shipped_at] [datetime2](7) NOT NULL,
	[received_at] [datetime2](7) NULL,
	[received_by] [uniqueidentifier] NULL,
	[condition_notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[document_chain_id] [uniqueidentifier] NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_shipment_code] UNIQUE NONCLUSTERED 
(
	[shipment_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[subcontract_shipments]') AND name = N'idx_FK_shipment_order')
CREATE NONCLUSTERED INDEX [idx_FK_shipment_order] ON [procurement].[subcontract_shipments]
(
	[order_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[subcontract_shipments]') AND name = N'IX_subcontract_shipments_document_chain_id_fk')
CREATE NONCLUSTERED INDEX [IX_subcontract_shipments_document_chain_id_fk] ON [procurement].[subcontract_shipments]
(
	[document_chain_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__subcontract___id__756F0579]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[subcontract_shipments] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__subcontra__shipm__766329B2]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[subcontract_shipments] ADD  DEFAULT ('salida') FOR [shipment_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__subcontra__quant__784B7224]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[subcontract_shipments] ADD  DEFAULT ((1)) FOR [quantity]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__subcontra__shipp__793F965D]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[subcontract_shipments] ADD  DEFAULT (sysutcdatetime()) FOR [shipped_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__subcontra__creat__7A33BA96]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[subcontract_shipments] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__subcontra__modif__54A4A539]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[subcontract_shipments] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__subcontra__is_de__43FAD2D2]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[subcontract_shipments] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_shipment_order]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_shipments]'))
ALTER TABLE [procurement].[subcontract_shipments]  WITH CHECK ADD  CONSTRAINT [FK_shipment_order] FOREIGN KEY([order_id])
REFERENCES [procurement].[subcontract_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_shipment_order]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_shipments]'))
ALTER TABLE [procurement].[subcontract_shipments] CHECK CONSTRAINT [FK_shipment_order]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_subcontract_shipments_document_chain_id]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_shipments]'))
ALTER TABLE [procurement].[subcontract_shipments]  WITH CHECK ADD  CONSTRAINT [FK_subcontract_shipments_document_chain_id] FOREIGN KEY([document_chain_id])
REFERENCES [quality].[document_chain] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_subcontract_shipments_document_chain_id]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_shipments]'))
ALTER TABLE [procurement].[subcontract_shipments] CHECK CONSTRAINT [FK_subcontract_shipments_document_chain_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_shipment_type]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_shipments]'))
ALTER TABLE [procurement].[subcontract_shipments]  WITH CHECK ADD  CONSTRAINT [CK_shipment_type] CHECK  (([shipment_type]='entrada' OR [shipment_type]='salida'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_shipment_type]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_shipments]'))
ALTER TABLE [procurement].[subcontract_shipments] CHECK CONSTRAINT [CK_shipment_type]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_subcontract_ship_qty]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_shipments]'))
ALTER TABLE [procurement].[subcontract_shipments]  WITH CHECK ADD  CONSTRAINT [CK_subcontract_ship_qty] CHECK  (([quantity]>(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_subcontract_ship_qty]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_shipments]'))
ALTER TABLE [procurement].[subcontract_shipments] CHECK CONSTRAINT [CK_subcontract_ship_qty]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_subcontract_shipments_quantity_nonneg]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_shipments]'))
ALTER TABLE [procurement].[subcontract_shipments]  WITH CHECK ADD  CONSTRAINT [CK_subcontract_shipments_quantity_nonneg] CHECK  (([quantity] IS NULL OR [quantity]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_subcontract_shipments_quantity_nonneg]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_shipments]'))
ALTER TABLE [procurement].[subcontract_shipments] CHECK CONSTRAINT [CK_subcontract_shipments_quantity_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_subcontract_shipments_weight_kg_nonneg]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_shipments]'))
ALTER TABLE [procurement].[subcontract_shipments]  WITH CHECK ADD  CONSTRAINT [CK_subcontract_shipments_weight_kg_nonneg] CHECK  (([weight_kg] IS NULL OR [weight_kg]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_subcontract_shipments_weight_kg_nonneg]') AND parent_object_id = OBJECT_ID(N'[procurement].[subcontract_shipments]'))
ALTER TABLE [procurement].[subcontract_shipments] CHECK CONSTRAINT [CK_subcontract_shipments_weight_kg_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[tr_subcontract_shipments_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_subcontract_shipments_audit] ON [procurement].[subcontract_shipments]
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
        VALUES (''subcontract_shipments'', ''procurement'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [procurement].[subcontract_shipments] ENABLE TRIGGER [tr_subcontract_shipments_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[TR_subcontract_shipments_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [procurement].[TR_subcontract_shipments_modified_at] ON [procurement].[subcontract_shipments] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [procurement].[subcontract_shipments] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [procurement].[subcontract_shipments] ENABLE TRIGGER [TR_subcontract_shipments_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[trg_audit_procurement_subcontract_shipments]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_procurement_subcontract_shipments] ON [procurement].[subcontract_shipments]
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
                    ''procurement.subcontract_shipments'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [procurement].[subcontract_shipments] ENABLE TRIGGER [trg_audit_procurement_subcontract_shipments]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[supplier_comparison_drafts]') AND type in (N'U'))
BEGIN
CREATE TABLE [procurement].[supplier_comparison_drafts](
	[id] [uniqueidentifier] NOT NULL,
	[draft_code] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[title] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[request_date] [date] NOT NULL,
	[material_type] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[quantity] [decimal](12, 3) NULL,
	[target_price_eur] [decimal](12, 2) NULL,
	[required_lead_days] [int] NULL,
	[winner_supplier_id] [uniqueidentifier] NULL,
	[decision_rationale] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[approved_by_staff_id] [uniqueidentifier] NULL,
	[approved_at] [datetime2](7) NULL,
	[status] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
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
	[draft_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__supplier_com__id__5C125385]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[supplier_comparison_drafts] ADD  DEFAULT (newid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__supplier___reque__5D0677BE]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[supplier_comparison_drafts] ADD  DEFAULT (CONVERT([date],sysutcdatetime())) FOR [request_date]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__supplier___statu__5DFA9BF7]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[supplier_comparison_drafts] ADD  DEFAULT ('draft') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__supplier___is_ac__5EEEC030]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[supplier_comparison_drafts] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__supplier___creat__5FE2E469]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[supplier_comparison_drafts] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__supplier___modif__60D708A2]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[supplier_comparison_drafts] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__supplier___is_de__61CB2CDB]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[supplier_comparison_drafts] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK__supplier___statu__6BA99CD0]') AND parent_object_id = OBJECT_ID(N'[procurement].[supplier_comparison_drafts]'))
ALTER TABLE [procurement].[supplier_comparison_drafts]  WITH CHECK ADD CHECK  (([status]='expired' OR [status]='rejected' OR [status]='approved' OR [status]='evaluating' OR [status]='received' OR [status]='requesting' OR [status]='draft'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_supplier_comp_quantity_nonneg]') AND parent_object_id = OBJECT_ID(N'[procurement].[supplier_comparison_drafts]'))
ALTER TABLE [procurement].[supplier_comparison_drafts]  WITH CHECK ADD  CONSTRAINT [CK_supplier_comp_quantity_nonneg] CHECK  (([quantity]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_supplier_comp_quantity_nonneg]') AND parent_object_id = OBJECT_ID(N'[procurement].[supplier_comparison_drafts]'))
ALTER TABLE [procurement].[supplier_comparison_drafts] CHECK CONSTRAINT [CK_supplier_comp_quantity_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[trg_audit_procurement_supplier_comparison_drafts]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [procurement].[trg_audit_procurement_supplier_comparison_drafts] ON [procurement].[supplier_comparison_drafts]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''procurement.supplier_comparison_drafts'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [procurement].[supplier_comparison_drafts] ENABLE TRIGGER [trg_audit_procurement_supplier_comparison_drafts]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[supplier_comparison_quotes]') AND type in (N'U'))
BEGIN
CREATE TABLE [procurement].[supplier_comparison_quotes](
	[id] [uniqueidentifier] NOT NULL,
	[draft_id] [uniqueidentifier] NOT NULL,
	[supplier_id] [uniqueidentifier] NOT NULL,
	[quote_received_at] [datetime2](7) NULL,
	[unit_price_eur] [decimal](12, 4) NULL,
	[total_price_eur] [decimal](12, 2) NULL,
	[lead_time_days] [int] NULL,
	[payment_terms_days] [int] NULL,
	[warranty_months] [int] NULL,
	[notes] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[ranked_position] [int] NULL,
	[score_total] [decimal](5, 2) NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[supplier_comparison_quotes]') AND name = N'IX_procurement_supplier_comparison_quotes_supplier_id_fk')
CREATE NONCLUSTERED INDEX [IX_procurement_supplier_comparison_quotes_supplier_id_fk] ON [procurement].[supplier_comparison_quotes]
(
	[supplier_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[supplier_comparison_quotes]') AND name = N'IX_quotes_draft')
CREATE NONCLUSTERED INDEX [IX_quotes_draft] ON [procurement].[supplier_comparison_quotes]
(
	[draft_id] ASC,
	[ranked_position] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__supplier_com__id__62BF5114]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[supplier_comparison_quotes] ADD  DEFAULT (newid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__supplier___is_ac__63B3754D]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[supplier_comparison_quotes] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__supplier___creat__64A79986]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[supplier_comparison_quotes] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__supplier___is_de__659BBDBF]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[supplier_comparison_quotes] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_quotes_draft]') AND parent_object_id = OBJECT_ID(N'[procurement].[supplier_comparison_quotes]'))
ALTER TABLE [procurement].[supplier_comparison_quotes]  WITH CHECK ADD  CONSTRAINT [FK_quotes_draft] FOREIGN KEY([draft_id])
REFERENCES [procurement].[supplier_comparison_drafts] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_quotes_draft]') AND parent_object_id = OBJECT_ID(N'[procurement].[supplier_comparison_quotes]'))
ALTER TABLE [procurement].[supplier_comparison_quotes] CHECK CONSTRAINT [FK_quotes_draft]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_quotes_supplier]') AND parent_object_id = OBJECT_ID(N'[procurement].[supplier_comparison_quotes]'))
ALTER TABLE [procurement].[supplier_comparison_quotes]  WITH CHECK ADD  CONSTRAINT [FK_quotes_supplier] FOREIGN KEY([supplier_id])
REFERENCES [master].[suppliers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_quotes_supplier]') AND parent_object_id = OBJECT_ID(N'[procurement].[supplier_comparison_quotes]'))
ALTER TABLE [procurement].[supplier_comparison_quotes] CHECK CONSTRAINT [FK_quotes_supplier]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[supplier_incidents]') AND type in (N'U'))
BEGIN
CREATE TABLE [procurement].[supplier_incidents](
	[id] [uniqueidentifier] NOT NULL,
	[supplier_id] [uniqueidentifier] NOT NULL,
	[purchase_order_id] [uniqueidentifier] NULL,
	[incident_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[severity] [varchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[financial_impact_eur] [decimal](10, 2) NULL,
	[production_impact_hours] [decimal](6, 1) NULL,
	[status] [varchar](15) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[corrective_action] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[closed_at] [datetime2](7) NULL,
	[affects_rating] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[company_id] [uniqueidentifier] NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_supplier_incidents] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[supplier_incidents]') AND name = N'idx_FK_procurement_supplier_incidents_company')
CREATE NONCLUSTERED INDEX [idx_FK_procurement_supplier_incidents_company] ON [procurement].[supplier_incidents]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[supplier_incidents]') AND name = N'idx_FK_si_supplier')
CREATE NONCLUSTERED INDEX [idx_FK_si_supplier] ON [procurement].[supplier_incidents]
(
	[supplier_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[supplier_incidents]') AND name = N'IX_supplier_incidents_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_supplier_incidents_created_by_fk] ON [procurement].[supplier_incidents]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[supplier_incidents]') AND name = N'IX_supplier_incidents_purchase_order_id_fk')
CREATE NONCLUSTERED INDEX [IX_supplier_incidents_purchase_order_id_fk] ON [procurement].[supplier_incidents]
(
	[purchase_order_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__supplier_inc__id__7F029154]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[supplier_incidents] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__supplier___sever__7FF6B58D]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[supplier_incidents] ADD  DEFAULT ('minor') FOR [severity]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__supplier___statu__00EAD9C6]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[supplier_incidents] ADD  DEFAULT ('open') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__supplier___affec__01DEFDFF]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[supplier_incidents] ADD  DEFAULT ((1)) FOR [affects_rating]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__supplier___creat__02D32238]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[supplier_incidents] ADD  DEFAULT (getutcdate()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__supplier___modif__6E64773C]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[supplier_incidents] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__supplier___is_de__44EEF70B]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[supplier_incidents] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_procurement_supplier_incidents_company]') AND parent_object_id = OBJECT_ID(N'[procurement].[supplier_incidents]'))
ALTER TABLE [procurement].[supplier_incidents]  WITH CHECK ADD  CONSTRAINT [FK_procurement_supplier_incidents_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_procurement_supplier_incidents_company]') AND parent_object_id = OBJECT_ID(N'[procurement].[supplier_incidents]'))
ALTER TABLE [procurement].[supplier_incidents] CHECK CONSTRAINT [FK_procurement_supplier_incidents_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[fk_si_supplier]') AND parent_object_id = OBJECT_ID(N'[procurement].[supplier_incidents]'))
ALTER TABLE [procurement].[supplier_incidents]  WITH CHECK ADD  CONSTRAINT [fk_si_supplier] FOREIGN KEY([supplier_id])
REFERENCES [master].[suppliers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[fk_si_supplier]') AND parent_object_id = OBJECT_ID(N'[procurement].[supplier_incidents]'))
ALTER TABLE [procurement].[supplier_incidents] CHECK CONSTRAINT [fk_si_supplier]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_supplier_incidents_created_by]') AND parent_object_id = OBJECT_ID(N'[procurement].[supplier_incidents]'))
ALTER TABLE [procurement].[supplier_incidents]  WITH CHECK ADD  CONSTRAINT [FK_supplier_incidents_created_by] FOREIGN KEY([created_by])
REFERENCES [dome_iam].[users] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_supplier_incidents_created_by]') AND parent_object_id = OBJECT_ID(N'[procurement].[supplier_incidents]'))
ALTER TABLE [procurement].[supplier_incidents] CHECK CONSTRAINT [FK_supplier_incidents_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_supplier_incidents_purchase_order_id]') AND parent_object_id = OBJECT_ID(N'[procurement].[supplier_incidents]'))
ALTER TABLE [procurement].[supplier_incidents]  WITH CHECK ADD  CONSTRAINT [FK_supplier_incidents_purchase_order_id] FOREIGN KEY([purchase_order_id])
REFERENCES [procurement].[purchase_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_supplier_incidents_purchase_order_id]') AND parent_object_id = OBJECT_ID(N'[procurement].[supplier_incidents]'))
ALTER TABLE [procurement].[supplier_incidents] CHECK CONSTRAINT [FK_supplier_incidents_purchase_order_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[ck_si_severity]') AND parent_object_id = OBJECT_ID(N'[procurement].[supplier_incidents]'))
ALTER TABLE [procurement].[supplier_incidents]  WITH CHECK ADD  CONSTRAINT [ck_si_severity] CHECK  (([severity]='critical' OR [severity]='major' OR [severity]='minor'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[ck_si_severity]') AND parent_object_id = OBJECT_ID(N'[procurement].[supplier_incidents]'))
ALTER TABLE [procurement].[supplier_incidents] CHECK CONSTRAINT [ck_si_severity]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[ck_si_status]') AND parent_object_id = OBJECT_ID(N'[procurement].[supplier_incidents]'))
ALTER TABLE [procurement].[supplier_incidents]  WITH CHECK ADD  CONSTRAINT [ck_si_status] CHECK  (([status]='escalated' OR [status]='closed' OR [status]='corrective' OR [status]='investigating' OR [status]='open'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[ck_si_status]') AND parent_object_id = OBJECT_ID(N'[procurement].[supplier_incidents]'))
ALTER TABLE [procurement].[supplier_incidents] CHECK CONSTRAINT [ck_si_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[ck_si_type]') AND parent_object_id = OBJECT_ID(N'[procurement].[supplier_incidents]'))
ALTER TABLE [procurement].[supplier_incidents]  WITH CHECK ADD  CONSTRAINT [ck_si_type] CHECK  (([incident_type]='other' OR [incident_type]='packaging' OR [incident_type]='price_discrepancy' OR [incident_type]='documentation' OR [incident_type]='quality_defect' OR [incident_type]='wrong_material' OR [incident_type]='wrong_quantity' OR [incident_type]='late_delivery'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[ck_si_type]') AND parent_object_id = OBJECT_ID(N'[procurement].[supplier_incidents]'))
ALTER TABLE [procurement].[supplier_incidents] CHECK CONSTRAINT [ck_si_type]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_supplier_incidents_production_impact_hours_nonneg]') AND parent_object_id = OBJECT_ID(N'[procurement].[supplier_incidents]'))
ALTER TABLE [procurement].[supplier_incidents]  WITH CHECK ADD  CONSTRAINT [CK_supplier_incidents_production_impact_hours_nonneg] CHECK  (([production_impact_hours] IS NULL OR [production_impact_hours]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_supplier_incidents_production_impact_hours_nonneg]') AND parent_object_id = OBJECT_ID(N'[procurement].[supplier_incidents]'))
ALTER TABLE [procurement].[supplier_incidents] CHECK CONSTRAINT [CK_supplier_incidents_production_impact_hours_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[tr_supplier_incidents_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_supplier_incidents_audit] ON [procurement].[supplier_incidents]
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
        VALUES (''supplier_incidents'', ''procurement'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [procurement].[supplier_incidents] ENABLE TRIGGER [tr_supplier_incidents_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[TR_supplier_incidents_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [procurement].[TR_supplier_incidents_modified_at] ON [procurement].[supplier_incidents] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [procurement].[supplier_incidents] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [procurement].[supplier_incidents] ENABLE TRIGGER [TR_supplier_incidents_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[trg_audit_procurement_supplier_incidents]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_procurement_supplier_incidents] ON [procurement].[supplier_incidents]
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
                    ''procurement.supplier_incidents'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [procurement].[supplier_incidents] ENABLE TRIGGER [trg_audit_procurement_supplier_incidents]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[supplier_ratings]') AND type in (N'U'))
BEGIN
CREATE TABLE [procurement].[supplier_ratings](
	[id] [uniqueidentifier] NOT NULL,
	[supplier_id] [uniqueidentifier] NOT NULL,
	[evaluation_date] [date] NOT NULL,
	[quality_score] [decimal](5, 2) NOT NULL,
	[delivery_score] [decimal](5, 2) NOT NULL,
	[price_score] [decimal](5, 2) NOT NULL,
	[communication_score] [decimal](5, 2) NOT NULL,
	[overall_score]  AS ((([quality_score]*(0.4)+[delivery_score]*(0.3))+[price_score]*(0.2))+[communication_score]*(0.1)),
	[evaluator_id] [uniqueidentifier] NULL,
	[period_start] [date] NULL,
	[period_end] [date] NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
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
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[supplier_ratings]') AND name = N'IX_supplier_ratings_company')
CREATE NONCLUSTERED INDEX [IX_supplier_ratings_company] ON [procurement].[supplier_ratings]
(
	[company_id] ASC,
	[is_active] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[supplier_ratings]') AND name = N'IX_supplier_ratings_evaluator_id')
CREATE NONCLUSTERED INDEX [IX_supplier_ratings_evaluator_id] ON [procurement].[supplier_ratings]
(
	[evaluator_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[procurement].[supplier_ratings]') AND name = N'IX_supplier_ratings_supplier')
CREATE NONCLUSTERED INDEX [IX_supplier_ratings_supplier] ON [procurement].[supplier_ratings]
(
	[supplier_id] ASC
)
INCLUDE([is_active],[overall_score]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__supplier_rat__id__418481C8]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[supplier_ratings] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__supplier___commu__455512AC]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[supplier_ratings] ADD  DEFAULT ((50)) FOR [communication_score]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__supplier___is_ac__48317F57]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[supplier_ratings] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__supplier___creat__4925A390]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[supplier_ratings] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__supplier___modif__4A19C7C9]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[supplier_ratings] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__supplier___is_de__45E31B44]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[supplier_ratings] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_procurement_supplier_ratings_company]') AND parent_object_id = OBJECT_ID(N'[procurement].[supplier_ratings]'))
ALTER TABLE [procurement].[supplier_ratings]  WITH CHECK ADD  CONSTRAINT [FK_procurement_supplier_ratings_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_procurement_supplier_ratings_company]') AND parent_object_id = OBJECT_ID(N'[procurement].[supplier_ratings]'))
ALTER TABLE [procurement].[supplier_ratings] CHECK CONSTRAINT [FK_procurement_supplier_ratings_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_supplier_ratings_evaluator_id]') AND parent_object_id = OBJECT_ID(N'[procurement].[supplier_ratings]'))
ALTER TABLE [procurement].[supplier_ratings]  WITH CHECK ADD  CONSTRAINT [FK_supplier_ratings_evaluator_id] FOREIGN KEY([evaluator_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_supplier_ratings_evaluator_id]') AND parent_object_id = OBJECT_ID(N'[procurement].[supplier_ratings]'))
ALTER TABLE [procurement].[supplier_ratings] CHECK CONSTRAINT [FK_supplier_ratings_evaluator_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_supplier_ratings_supplier_id]') AND parent_object_id = OBJECT_ID(N'[procurement].[supplier_ratings]'))
ALTER TABLE [procurement].[supplier_ratings]  WITH CHECK ADD  CONSTRAINT [FK_supplier_ratings_supplier_id] FOREIGN KEY([supplier_id])
REFERENCES [master].[suppliers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_supplier_ratings_supplier_id]') AND parent_object_id = OBJECT_ID(N'[procurement].[supplier_ratings]'))
ALTER TABLE [procurement].[supplier_ratings] CHECK CONSTRAINT [FK_supplier_ratings_supplier_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK__supplier___commu__464936E5]') AND parent_object_id = OBJECT_ID(N'[procurement].[supplier_ratings]'))
ALTER TABLE [procurement].[supplier_ratings]  WITH CHECK ADD CHECK  (([communication_score]>=(0) AND [communication_score]<=(100)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK__supplier___deliv__436CCA3A]') AND parent_object_id = OBJECT_ID(N'[procurement].[supplier_ratings]'))
ALTER TABLE [procurement].[supplier_ratings]  WITH CHECK ADD CHECK  (([delivery_score]>=(0) AND [delivery_score]<=(100)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK__supplier___price__4460EE73]') AND parent_object_id = OBJECT_ID(N'[procurement].[supplier_ratings]'))
ALTER TABLE [procurement].[supplier_ratings]  WITH CHECK ADD CHECK  (([price_score]>=(0) AND [price_score]<=(100)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK__supplier___quali__4278A601]') AND parent_object_id = OBJECT_ID(N'[procurement].[supplier_ratings]'))
ALTER TABLE [procurement].[supplier_ratings]  WITH CHECK ADD CHECK  (([quality_score]>=(0) AND [quality_score]<=(100)))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[tr_supplier_ratings_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_supplier_ratings_audit] ON [procurement].[supplier_ratings]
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
        VALUES (''supplier_ratings'', ''procurement'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [procurement].[supplier_ratings] ENABLE TRIGGER [tr_supplier_ratings_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[TR_supplier_ratings_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [procurement].[TR_supplier_ratings_modified_at] ON [procurement].[supplier_ratings] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [procurement].[supplier_ratings] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [procurement].[supplier_ratings] ENABLE TRIGGER [TR_supplier_ratings_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[trg_audit_procurement_supplier_ratings]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_procurement_supplier_ratings] ON [procurement].[supplier_ratings]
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
                    ''procurement.supplier_ratings'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [procurement].[supplier_ratings] ENABLE TRIGGER [trg_audit_procurement_supplier_ratings]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[vendor_references]') AND type in (N'U'))
BEGIN
CREATE TABLE [procurement].[vendor_references](
	[id] [uniqueidentifier] NOT NULL,
	[supplier_id] [uniqueidentifier] NOT NULL,
	[internal_ref] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[vendor_part_number] [varchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[vendor_description] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NULL,
	[lead_time_days] [int] NULL,
	[min_order_qty] [decimal](12, 3) NULL,
	[price_per_unit] [decimal](12, 4) NULL,
	[currency] [char](3) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[valid_from] [date] NULL,
	[valid_to] [date] NULL,
	[is_preferred] [bit] NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_vendor_ref] UNIQUE NONCLUSTERED 
(
	[supplier_id] ASC,
	[vendor_part_number] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__vendor_refer__id__77E09279]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[vendor_references] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__vendor_re__curre__78D4B6B2]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[vendor_references] ADD  DEFAULT ('EUR') FOR [currency]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__vendor_re__is_pr__79C8DAEB]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[vendor_references] ADD  DEFAULT ((0)) FOR [is_preferred]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__vendor_re__is_ac__7ABCFF24]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[vendor_references] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__vendor_re__creat__7BB1235D]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[vendor_references] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__vendor_re__modif__5A5D7E8F]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[vendor_references] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[procurement].[DF__vendor_re__is_de__46D73F7D]') AND type = 'D')
BEGIN
ALTER TABLE [procurement].[vendor_references] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_vendor_references_supplier_id]') AND parent_object_id = OBJECT_ID(N'[procurement].[vendor_references]'))
ALTER TABLE [procurement].[vendor_references]  WITH CHECK ADD  CONSTRAINT [FK_vendor_references_supplier_id] FOREIGN KEY([supplier_id])
REFERENCES [master].[suppliers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[procurement].[FK_vendor_references_supplier_id]') AND parent_object_id = OBJECT_ID(N'[procurement].[vendor_references]'))
ALTER TABLE [procurement].[vendor_references] CHECK CONSTRAINT [FK_vendor_references_supplier_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CHK_procurement_vendor_references_price_per_unit_nn]') AND parent_object_id = OBJECT_ID(N'[procurement].[vendor_references]'))
ALTER TABLE [procurement].[vendor_references]  WITH CHECK ADD  CONSTRAINT [CHK_procurement_vendor_references_price_per_unit_nn] CHECK  (([price_per_unit]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CHK_procurement_vendor_references_price_per_unit_nn]') AND parent_object_id = OBJECT_ID(N'[procurement].[vendor_references]'))
ALTER TABLE [procurement].[vendor_references] CHECK CONSTRAINT [CHK_procurement_vendor_references_price_per_unit_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_vendor_references_lead_time_days_nonneg]') AND parent_object_id = OBJECT_ID(N'[procurement].[vendor_references]'))
ALTER TABLE [procurement].[vendor_references]  WITH CHECK ADD  CONSTRAINT [CK_vendor_references_lead_time_days_nonneg] CHECK  (([lead_time_days] IS NULL OR [lead_time_days]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[procurement].[CK_vendor_references_lead_time_days_nonneg]') AND parent_object_id = OBJECT_ID(N'[procurement].[vendor_references]'))
ALTER TABLE [procurement].[vendor_references] CHECK CONSTRAINT [CK_vendor_references_lead_time_days_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[tr_vendor_references_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_vendor_references_audit] ON [procurement].[vendor_references]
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
        VALUES (''vendor_references'', ''procurement'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [procurement].[vendor_references] ENABLE TRIGGER [tr_vendor_references_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[TR_vendor_references_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [procurement].[TR_vendor_references_modified_at] ON [procurement].[vendor_references] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [procurement].[vendor_references] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [procurement].[vendor_references] ENABLE TRIGGER [TR_vendor_references_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[procurement].[trg_audit_procurement_vendor_references]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_procurement_vendor_references] ON [procurement].[vendor_references]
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
                    ''procurement.vendor_references'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [procurement].[vendor_references] ENABLE TRIGGER [trg_audit_procurement_vendor_references]
GO

-- ##### VISTAS (5) — IF NOT EXISTS #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[procurement].[v_contract_status]'))
EXEC dbo.sp_executesql @statement = N'CREATE   VIEW procurement.v_contract_status AS
SELECT
    fc.id,
    fc.contract_code,
    fc.supplier_id,
    s.name AS supplier_name,
    fc.title,
    fc.contract_type,
    fc.start_date,
    fc.end_date,
    fc.status,
    fc.total_value_eur,
    fc.consumed_value_eur,
    fc.payment_terms_days,
    fc.notes,
    fc.created_at,
    fc.is_active,
    fc.company_id,
    DATEDIFF(DAY, GETDATE(), fc.end_date) AS days_to_expiry,
    CASE WHEN DATEDIFF(DAY, GETDATE(), fc.end_date) <= 30 AND fc.status = ''activo'' THEN 1 ELSE 0 END AS expiring_soon,
    CASE
        WHEN fc.total_value_eur > 0 THEN CAST(fc.consumed_value_eur * 100.0 / fc.total_value_eur AS DECIMAL(5,2))
        ELSE 0
    END AS consumed_pct
FROM procurement.framework_contracts fc
LEFT JOIN master.suppliers s ON s.id = fc.supplier_id
WHERE fc.is_active = 1' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[procurement].[v_open_purchase_orders]'))
EXEC dbo.sp_executesql @statement = N'
CREATE   VIEW procurement.v_open_purchase_orders AS
SELECT po.id, po.po_number, po.supplier_id, s.name AS supplier_name,
       po.status, po.order_date, po.expected_delivery_date, po.total_amount,
       po.currency, po.company_id,
       DATEDIFF(DAY, po.order_date, GETDATE()) AS days_since_order
FROM procurement.purchase_orders po
LEFT JOIN master.suppliers s ON po.supplier_id = s.id
WHERE po.status NOT IN (''completed'',''cancelled'') AND po.is_active = 1;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[procurement].[v_pending_receipts]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW procurement.v_pending_receipts AS
SELECT
  o.id              AS order_id,
  o.order_code,
  o.supplier_name,
  o.service_type,
  o.specification,
  o.quantity,
  o.delivery_date_requested,
  o.delivery_date_confirmed,
  o.status,
  DATEDIFF(DAY, COALESCE(o.delivery_date_confirmed, o.delivery_date_requested), CAST(GETUTCDATE() AS DATE)) AS days_since_expected,
  CASE
    WHEN COALESCE(o.delivery_date_confirmed, o.delivery_date_requested) < CAST(GETUTCDATE() AS DATE) THEN 1
    ELSE 0
  END AS is_overdue
FROM procurement.subcontract_orders o
WHERE o.is_active = 1
  AND o.status IN (''enviado'',''confirmado'',''en_proceso'');
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[procurement].[v_subcontract_tracking]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW procurement.v_subcontract_tracking AS
SELECT
  o.id              AS order_id,
  o.order_code,
  o.company_id,
  o.supplier_name,
  o.service_type,
  o.specification,
  o.quantity,
  o.total_eur,
  o.status,
  o.delivery_date_requested,
  o.delivery_date_confirmed,
  o.created_at,
  -- Shipments summary
  (SELECT COUNT(*) FROM procurement.subcontract_shipments s WHERE s.order_id = o.id AND s.shipment_type = ''salida'') AS shipments_out,
  (SELECT COUNT(*) FROM procurement.subcontract_shipments s WHERE s.order_id = o.id AND s.shipment_type = ''entrada'') AS shipments_in,
  (SELECT MAX(s.shipped_at) FROM procurement.subcontract_shipments s WHERE s.order_id = o.id AND s.shipment_type = ''salida'') AS last_shipped_at,
  (SELECT MAX(s.received_at) FROM procurement.subcontract_shipments s WHERE s.order_id = o.id AND s.shipment_type = ''entrada'') AS last_received_at,
  -- Certificates summary
  (SELECT COUNT(*) FROM procurement.subcontract_certificates c WHERE c.order_id = o.id) AS total_certificates,
  (SELECT COUNT(*) FROM procurement.subcontract_certificates c WHERE c.order_id = o.id AND c.result_ok = 1) AS certificates_ok,
  -- Days overdue
  CASE
    WHEN o.status IN (''enviado'',''confirmado'',''en_proceso'') AND o.delivery_date_requested < CAST(GETUTCDATE() AS DATE)
    THEN DATEDIFF(DAY, o.delivery_date_requested, CAST(GETUTCDATE() AS DATE))
    ELSE 0
  END AS days_overdue
FROM procurement.subcontract_orders o
WHERE o.is_active = 1;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[procurement].[v_supplier_kraljic_matrix]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW [procurement].[v_supplier_kraljic_matrix] AS
SELECT
    s.id                            AS supplier_id,
    s.code,
    s.name,
    s.kraljic_category,              -- LEVERAGE, STRATEGIC, NON_CRITICAL, BOTTLENECK
    s.risk_level,                     -- LOW, MEDIUM, HIGH, CRITICAL
    s.financial_risk,
    s.geographic_risk,
    s.is_homologated,
    s.lead_time_days,
    s.avg_lead_deviation_days,
    NULL                              AS company_id,  -- suppliers compartidos entre 3 empresas grupo
    -- MÃƒÂ©tricas comerciales agregadas (ÃƒÂºltimo aÃƒÂ±o)
    COUNT(DISTINCT po.id)            AS purchase_orders_12m,
    SUM(pol.total_price)             AS total_volume_eur_12m,
    CAST(NULL AS DECIMAL(5,2))       AS avg_delivery_days_actual_12m,  -- TODO: aÃƒÂ±adir columna en prÃƒÂ³xima migraciÃƒÂ³n
    -- Calidad
    (SELECT COUNT(*) FROM quality.incoming_inspections ii
     WHERE ii.supplier_id = s.id AND ii.result = ''rejected''
       AND ii.created_at >= DATEADD(MONTH, -12, GETDATE())) AS rejected_lots_12m,
    (SELECT COUNT(*) FROM quality.incoming_inspections ii
     WHERE ii.supplier_id = s.id
       AND ii.created_at >= DATEADD(MONTH, -12, GETDATE())) AS total_lots_12m,
    -- PPM defect rate (cÃƒÂ¡lculo si hay datos)
    CASE
        WHEN (SELECT COUNT(*) FROM quality.incoming_inspections ii
              WHERE ii.supplier_id = s.id
                AND ii.created_at >= DATEADD(MONTH, -12, GETDATE())) > 0
        THEN CAST(
            (SELECT COUNT(*) FROM quality.incoming_inspections ii
             WHERE ii.supplier_id = s.id AND ii.result = ''rejected''
               AND ii.created_at >= DATEADD(MONTH, -12, GETDATE())) * 1000000.0 /
            (SELECT COUNT(*) FROM quality.incoming_inspections ii
             WHERE ii.supplier_id = s.id
               AND ii.created_at >= DATEADD(MONTH, -12, GETDATE()))
            AS DECIMAL(10,2))
        ELSE NULL
    END                              AS ppm_defect_rate,
    s.is_active
FROM master.suppliers s
LEFT JOIN procurement.purchase_orders po ON po.supplier_id = s.id
    AND po.created_at >= DATEADD(MONTH, -12, GETDATE())
LEFT JOIN procurement.purchase_order_lines pol ON pol.po_id = po.id
WHERE s.is_active = 1
GROUP BY
    s.id, s.code, s.name, s.kraljic_category, s.risk_level,
    s.financial_risk, s.geographic_risk, s.is_homologated,
    s.lead_time_days, s.avg_lead_deviation_days, s.is_active;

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

CREATE OR ALTER PROCEDURE [procurement].[sp_receive_goods]
  @order_id      uniqueidentifier,
  @received_qty  int,
  @rejected_qty  int              = 0,
  @reason        nvarchar(500)    = NULL
AS
SET NOCOUNT ON;
SET XACT_ABORT ON;
BEGIN TRY
  BEGIN TRANSACTION;

  IF NOT EXISTS (
    SELECT 1 FROM procurement.subcontract_orders
    WHERE id = @order_id
      AND status IN ('enviado','confirmado','en_proceso')
      AND is_active = 1
  )
    THROW 50002, 'La PO no existe o no estÃƒÂ¡ en estado enviado/confirmado/en_proceso.', 1;

  DECLARE @ordered_qty int;
  SELECT @ordered_qty = quantity FROM procurement.subcontract_orders WHERE id = @order_id;

  IF @received_qty + @rejected_qty > @ordered_qty * 2   -- margen holgado para devoluciones parciales
    THROW 50003, 'Suma de received_qty + rejected_qty supera el doble de la cantidad pedida. Revisa los valores.', 1;

  UPDATE procurement.subcontract_orders
  SET status           = 'recibido',
      received_at      = SYSUTCDATETIME(),
      received_qty     = @received_qty,
      rejected_qty     = @rejected_qty,
      rejection_reason = @reason,
      modified_at      = SYSUTCDATETIME()
  WHERE id = @order_id;

  COMMIT TRANSACTION;
  SELECT @order_id AS order_id, 'recibido' AS new_status,
         @received_qty AS received_qty, @rejected_qty AS rejected_qty;
END TRY
BEGIN CATCH
  IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
  THROW;
END CATCH;


GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE OR ALTER PROCEDURE [procurement].[sp_send_to_supplier]
  @order_id   uniqueidentifier,
  @sent_at    datetime2        = NULL,   -- NULL = SYSUTCDATETIME()
  @signed_by  uniqueidentifier = NULL    -- staff_id del emisor
AS
SET NOCOUNT ON;
SET XACT_ABORT ON;
BEGIN TRY
  BEGIN TRANSACTION;

  -- ValidaciÃƒÂ³n: debe estar en borrador
  IF NOT EXISTS (
    SELECT 1 FROM procurement.subcontract_orders
    WHERE id = @order_id AND status = 'borrador' AND is_active = 1
  )
    THROW 50001, 'La PO no existe, no estÃƒÂ¡ activa o no estÃƒÂ¡ en estado borrador.', 1;

  DECLARE @at datetime2 = COALESCE(@sent_at, SYSUTCDATETIME());

  UPDATE procurement.subcontract_orders
  SET status     = 'enviado',
      sent_at    = @at,
      sent_by    = @signed_by,
      modified_at = SYSUTCDATETIME()
  WHERE id = @order_id;

  -- El trigger TR_subcontract_orders_lifecycle crea el hito automÃƒÂ¡ticamente.
  -- AquÃƒÂ­ aÃƒÂ±adimos el sent_by explÃƒÂ­citamente en el hito mÃƒÂ¡s reciente:
  UPDATE procurement.subcontract_order_tracking
  SET event_by = @signed_by,
      event_at = @at
  WHERE order_id  = @order_id
    AND event_type = 'sent'
    AND event_at >= DATEADD(second, -5, SYSUTCDATETIME()); -- solo el reciÃƒÂ©n insertado

  COMMIT TRANSACTION;
  SELECT @order_id AS order_id, 'enviado' AS new_status, @at AS sent_at;
END TRY
BEGIN CATCH
  IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
  THROW;
END CATCH;


GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

-- =============================================================================
-- SP 1: procurement.sp_spare_reorder_check
-- =============================================================================
-- Escanea maintenance.stock_levels vs maintenance.spare_part_minimum_stock.
-- Por cada componente con available_quantity < minimum_qty que NO tenga ya
-- una requisiciÃ³n en estado draft/pending_approval para ese componente,
-- crea una purchase_requisition (cabecera) + una requisition_line en procurement.
-- req_seq es IDENTITY â†’ NO se inserta (lo genera SQL Server).
--
-- DECISIÃ“N MATERIAL_ID (OpciÃ³n A â€” confirmada read-only 2026-06-14):
--   engineering.die_components.material_id es FK a master.materials.id.
--   VerificaciÃ³n: 1227/1227 die_components activos tienen material_id con
--   match exacto en master.materials (0 sin match). Los candidatos con stock
--   bajo tambiÃ©n resuelven correctamente (Acero 1.2379 D2 confirmado).
--   procurement.requisition_lines.material_id tambiÃ©n es FK a master.materials.
--   Por tanto: se usa dc.material_id directamente en la lÃ­nea de requisiciÃ³n.
--   La OpciÃ³n B (solo cabecera) queda descartada porque el enlace existe y
--   estÃ¡ 100% poblado.
--
-- TABLA CORRECTA: procurement.requisition_lines (NO purchase_requisition_lines).
--   Columnas reales: id, requisition_id, material_id, description, quantity,
--   unit varchar(10) default 'pcs', estimated_unit_price_eur,
--   estimated_total_eur, preferred_supplier_id, created_at, created_by nvarchar,
--   modified_at, modified_by, is_demo_data.  SIN is_active.
--
-- REQUESTER_ID: FK solo a box00_adn.staff (FK fk_pr_requester confirmada).
--   ParÃ¡metro renombrado a @requester_staff_id.
--
-- REQUISITION_CODE: COLUMNA COMPUTED â€” 'REQ-'+right('000000'+req_seq,6).
--   NO se inserta manualmente. SQL Server la autogenera a partir de req_seq (IDENTITY).
--   El intento previo de insertar 'RQ-YYMM-XX' era incorrecto: error 271.
-- =============================================================================

CREATE OR ALTER PROCEDURE procurement.sp_spare_reorder_check
    @requester_staff_id UNIQUEIDENTIFIER,          -- FK box00_adn.staff (obligatorio)
    @company_id         UNIQUEIDENTIFIER,           -- company de contexto (RLS)
    @is_demo_data       BIT = 1,                    -- FAIL-SAFE: 1=demo, 0=ledger real
    @dry_run            BIT = 0,                    -- 1=solo devuelve lo que crearÃ­a, sin INSERT
    @rows_created       INT = 0 OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    -- -------------------------------------------------------------------------
    -- ValidaciÃ³n de parÃ¡metros de entrada
    -- -------------------------------------------------------------------------
    IF @requester_staff_id IS NULL
        THROW 50001, 'sp_spare_reorder_check: @requester_staff_id es obligatorio.', 1;

    IF @company_id IS NULL
        THROW 50002, 'sp_spare_reorder_check: @company_id es obligatorio.', 1;

    -- Validar que @requester_staff_id exista en box00_adn.staff (Ãºnica FK vÃ¡lida de purchase_requisitions.requester_id)
    IF NOT EXISTS (
        SELECT 1 FROM box00_adn.staff WHERE id = @requester_staff_id AND is_active = 1
    )
        THROW 50003, 'sp_spare_reorder_check: @requester_staff_id no existe en box00_adn.staff activos.', 1;

    -- -------------------------------------------------------------------------
    -- CPR dept_id para esta company (departamento Compras)
    -- -------------------------------------------------------------------------
    DECLARE @dept_cpr UNIQUEIDENTIFIER;
    SELECT TOP 1 @dept_cpr = id
    FROM   box00_adn.departments
    WHERE  code       = 'CPR'
      AND  company_id = @company_id
      AND  is_active  = 1;

    IF @dept_cpr IS NULL
        THROW 50004, 'sp_spare_reorder_check: departamento CPR no encontrado para esta company.', 1;

    -- -------------------------------------------------------------------------
    -- Tabla de trabajo: componentes por debajo del mÃ­nimo sin PR pendiente
    -- material_id = dc.material_id (FK a master.materials, 100% poblado)
    -- -------------------------------------------------------------------------
    DECLARE @candidates TABLE (
        component_def_id  UNIQUEIDENTIFIER NOT NULL,
        material_id       UNIQUEIDENTIFIER NOT NULL,   -- dc.material_id â†’ master.materials
        component_desc    NVARCHAR(500)    NULL,
        reorder_qty       INT              NOT NULL,
        available_qty     INT              NOT NULL,
        minimum_qty       INT              NOT NULL
    );

    INSERT INTO @candidates (component_def_id, material_id, component_desc, reorder_qty, available_qty, minimum_qty)
    SELECT
        ms.component_def_id,
        dc.material_id,
        dc.description,
        ms.reorder_qty,
        ISNULL(sl.available_quantity, 0) AS available_qty,
        ms.minimum_qty
    FROM   maintenance.spare_part_minimum_stock ms
    JOIN   engineering.die_components dc
           ON dc.id = ms.component_def_id
          AND dc.is_active = 1
    LEFT JOIN maintenance.stock_levels sl
           ON sl.component_def_id = ms.component_def_id
          AND sl.company_id       = @company_id
          AND sl.is_active        = 1
    WHERE  ms.is_active  = 1
      AND  ISNULL(sl.available_quantity, 0) < ms.minimum_qty
      -- No crear si ya hay una PR abierta (draft/pending_approval) para ese componente
      -- BÃºsqueda en procurement.requisition_lines (nombre real de la tabla)
      AND  NOT EXISTS (
               SELECT 1
               FROM   procurement.purchase_requisitions pr
               JOIN   procurement.requisition_lines rl
                      ON rl.requisition_id = pr.id
               JOIN   engineering.die_components dc2
                      ON dc2.material_id = rl.material_id
               WHERE  dc2.id        = ms.component_def_id
                 AND  pr.status     IN ('draft', 'pending_approval')
                 AND  pr.company_id = @company_id
           );

    -- -------------------------------------------------------------------------
    -- Si @dry_run=1, devolver candidates y salir sin INSERT
    -- -------------------------------------------------------------------------
    IF @dry_run = 1
    BEGIN
        SELECT
            c.component_def_id,
            c.material_id,
            c.available_qty,
            c.minimum_qty,
            c.reorder_qty,
            'draft' AS would_create_status
        FROM @candidates c;
        RETURN;
    END;

    -- -------------------------------------------------------------------------
    -- INSERT purchase_requisitions (cabecera) + requisition_lines (lÃ­nea)
    -- req_seq es IDENTITY â†’ NO se incluye en el INSERT
    -- -------------------------------------------------------------------------
    DECLARE @now DATETIME2 = SYSDATETIME();
    SET @rows_created = 0;

    DECLARE @comp_id     UNIQUEIDENTIFIER;
    DECLARE @mat_id      UNIQUEIDENTIFIER;
    DECLARE @comp_desc   NVARCHAR(500);
    DECLARE @req_qty     INT;
    DECLARE @avail_qty   INT;
    DECLARE @min_qty     INT;
    DECLARE @new_pr_id   UNIQUEIDENTIFIER;

    DECLARE cur_candidates CURSOR LOCAL FAST_FORWARD FOR
        SELECT component_def_id, material_id, component_desc, reorder_qty, available_qty, minimum_qty
        FROM @candidates;

    OPEN cur_candidates;
    FETCH NEXT FROM cur_candidates INTO @comp_id, @mat_id, @comp_desc, @req_qty, @avail_qty, @min_qty;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        SET @new_pr_id = NEWID();

        -- requisition_code es COLUMNA COMPUTED: 'REQ-'+right('000000'+req_seq,6)
        -- Se autogenera a partir de req_seq (IDENTITY). NO se inserta manualmente.

        -- Cabecera de requisiciÃ³n
        -- req_seq (IDENTITY) y requisition_code (COMPUTED desde req_seq) se omiten
        INSERT INTO procurement.purchase_requisitions (
            id,
            requester_id,
            department_id,
            urgency,
            status,
            required_date,
            notes,
            company_id,
            created_at,
            created_by,
            is_demo_data
        )
        VALUES (
            @new_pr_id,
            @requester_staff_id,           -- FK box00_adn.staff (validado arriba)
            @dept_cpr,
            'normal',
            'draft',
            DATEADD(DAY, 14, CAST(@now AS DATE)),
            N'Reorden automÃ¡tico por stock bajo mÃ­nimo. Componente: ' +
                ISNULL(@comp_desc, CAST(@comp_id AS NVARCHAR(36))) +
                N' | Disponible: ' + CAST(@avail_qty AS NVARCHAR(10)) +
                N' | MÃ­nimo: '     + CAST(@min_qty  AS NVARCHAR(10)) +
                N' | Generado por sp_spare_reorder_check.',
            @company_id,
            @now,
            CAST(@requester_staff_id AS NVARCHAR(256)),
            @is_demo_data
        );

        -- LÃ­nea de requisiciÃ³n en procurement.REQUISITION_LINES (nombre real)
        -- material_id = dc.material_id â†’ master.materials (OpciÃ³n A confirmada)
        -- Columnas reales: id, requisition_id, material_id, description, quantity,
        --   unit, estimated_unit_price_eur, estimated_total_eur, created_at,
        --   created_by nvarchar(256), modified_at, modified_by, is_demo_data
        -- SIN is_active (no existe en esta tabla)
        INSERT INTO procurement.requisition_lines (
            id,
            requisition_id,
            material_id,
            description,
            quantity,
            unit,
            created_at,
            created_by,
            is_demo_data
        )
        VALUES (
            NEWID(),
            @new_pr_id,
            @mat_id,                       -- dc.material_id â†’ FK master.materials validada
            ISNULL(@comp_desc, N'Repuesto de troquel â€” reorden automÃ¡tico por stock bajo mÃ­nimo'),
            CAST(@req_qty AS DECIMAL(18,2)),
            'pcs',
            @now,
            CAST(@requester_staff_id AS NVARCHAR(256)),
            @is_demo_data
        );

        SET @rows_created = @rows_created + 1;

        FETCH NEXT FROM cur_candidates INTO @comp_id, @mat_id, @comp_desc, @req_qty, @avail_qty, @min_qty;
    END;

    CLOSE cur_candidates;
    DEALLOCATE cur_candidates;

    -- Devolver resumen
    SELECT @rows_created AS requisitions_created, @is_demo_data AS is_demo_data_flag;
END;

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE OR ALTER PROCEDURE [procurement].[sp_supplier_quality_check]
  @order_id      uniqueidentifier,
  @verdict       varchar(10),           -- 'pass' | 'fail'
  @inspector_id  uniqueidentifier = NULL
AS
SET NOCOUNT ON;
SET XACT_ABORT ON;
BEGIN TRY
  BEGIN TRANSACTION;

  IF @verdict NOT IN ('pass','fail')
    THROW 50004, 'verdict debe ser ''pass'' o ''fail''.', 1;

  IF NOT EXISTS (
    SELECT 1 FROM procurement.subcontract_orders
    WHERE id = @order_id AND status = 'recibido' AND is_active = 1
  )
    THROW 50005, 'La PO no existe o no estÃƒÂ¡ en estado recibido.', 1;

  DECLARE @new_status varchar(20) = CASE @verdict WHEN 'pass' THEN 'verificado' ELSE 'rechazado' END;

  UPDATE procurement.subcontract_orders
  SET status           = @new_status,
      qc_at            = SYSUTCDATETIME(),
      qc_result        = @verdict,
      qc_inspector_id  = @inspector_id,
      modified_at      = SYSUTCDATETIME()
  WHERE id = @order_id;

  -- Actualizar event_by en el hito reciÃƒÂ©n creado por el trigger
  UPDATE procurement.subcontract_order_tracking
  SET event_by = @inspector_id
  WHERE order_id  = @order_id
    AND event_type = CASE @verdict WHEN 'pass' THEN 'verified' ELSE 'rejected' END
    AND event_at >= DATEADD(second, -5, SYSUTCDATETIME());

  COMMIT TRANSACTION;
  SELECT @order_id AS order_id, @new_status AS new_status,
         @verdict AS qc_result, SYSUTCDATETIME() AS qc_at;
END TRY
BEGIN CATCH
  IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
  THROW;
END CATCH;


GO

-- ##### POLITICAS RLS (IF NOT EXISTS + EXEC) #####
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_block_supplier_drafts')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_block_supplier_drafts] 
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [procurement].[supplier_comparison_drafts]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_procurement_framework_contracts')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_procurement_framework_contracts] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [procurement].[framework_contracts]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_procurement_goods_receipts')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_procurement_goods_receipts] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [procurement].[goods_receipts]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_procurement_price_revision_formulas')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_procurement_price_revision_formulas] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [procurement].[price_revision_formulas]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_procurement_purchase_orders')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_procurement_purchase_orders] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [procurement].[purchase_orders]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_procurement_purchase_orders_History')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_procurement_purchase_orders_History] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [procurement].[purchase_orders_History],
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [procurement].[purchase_orders_History] AFTER INSERT,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [procurement].[purchase_orders_History] AFTER UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [procurement].[purchase_orders_History] BEFORE UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [procurement].[purchase_orders_History] BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_procurement_purchase_requisitions')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_procurement_purchase_requisitions] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [procurement].[purchase_requisitions]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_procurement_subcontract_orders')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_procurement_subcontract_orders] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [procurement].[subcontract_orders]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_procurement_subcontract_orders_History')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_procurement_subcontract_orders_History] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [procurement].[subcontract_orders_History],
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [procurement].[subcontract_orders_History] AFTER INSERT,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [procurement].[subcontract_orders_History] AFTER UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [procurement].[subcontract_orders_History] BEFORE UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [procurement].[subcontract_orders_History] BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_procurement_supplier_incidents')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_procurement_supplier_incidents] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [procurement].[supplier_incidents]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_procurement_supplier_ratings')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_procurement_supplier_ratings] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [procurement].[supplier_ratings]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_subc_order_tracking')
EXEC('CREATE SECURITY POLICY [procurement].[sp_rls_subc_order_tracking] 
ADD FILTER PREDICATE [dbo].[fn_rls_company_and_demo]([company_id],[is_demo_data]) ON [procurement].[subcontract_order_tracking],
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [procurement].[subcontract_order_tracking] AFTER INSERT,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [procurement].[subcontract_order_tracking] AFTER UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [procurement].[subcontract_order_tracking] BEFORE UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [procurement].[subcontract_order_tracking] BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
