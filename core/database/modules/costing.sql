/* ============================================================================
   MODULO: costing  —  archivo canonico (enjambre mitocondrial: 1 .sql por modulo)
   Generado FIELMENTE desde [PaverBD_STAGING] (la BD es la fuente de verdad) via SMO + RLS.
   Idempotente: tablas/vistas/funcs/triggers IF NOT EXISTS; procs CREATE OR ALTER;
   RLS IF NOT EXISTS + EXEC. APLICAR: sqlcmd -S localhost -E -d [PaverBD_STAGING] -I -f 65001 -b -i <archivo>
   Tras re-aplicar: re-baselinear dome_sentry de los procs cambiados.
   Inventario: 11 tablas, 13 vistas, 0 funcs, 1 procs, 7 RLS.
   Dependencias cruzadas (otros modulos) NO se crean aqui. Histórico = migration_history.
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO
-- ##### TABLAS (11) — IF NOT EXISTS + DRI/indices/triggers #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[annual_expenses]') AND type in (N'U'))
BEGIN
CREATE TABLE [costing].[annual_expenses](
	[id] [uniqueidentifier] NOT NULL,
	[cost_center_id] [uniqueidentifier] NOT NULL,
	[fiscal_year] [int] NOT NULL,
	[expense_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[amount_eur] [decimal](12, 4) NOT NULL,
	[description] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [PK_annual_expenses] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[costing].[annual_expenses]') AND name = N'IX_annual_expenses_cost_center_id')
CREATE NONCLUSTERED INDEX [IX_annual_expenses_cost_center_id] ON [costing].[annual_expenses]
(
	[cost_center_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__annual_expen__id__5C4D869D]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[annual_expenses] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__annual_ex__creat__5E35CF0F]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[annual_expenses] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__annual_ex__modif__5F29F348]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[annual_expenses] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__annual_ex__is_ac__601E1781]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[annual_expenses] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[costing].[FK_annual_expenses_center]') AND parent_object_id = OBJECT_ID(N'[costing].[annual_expenses]'))
ALTER TABLE [costing].[annual_expenses]  WITH CHECK ADD  CONSTRAINT [FK_annual_expenses_center] FOREIGN KEY([cost_center_id])
REFERENCES [costing].[cost_centers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[costing].[FK_annual_expenses_center]') AND parent_object_id = OBJECT_ID(N'[costing].[annual_expenses]'))
ALTER TABLE [costing].[annual_expenses] CHECK CONSTRAINT [FK_annual_expenses_center]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[CK_annual_expenses_amount]') AND parent_object_id = OBJECT_ID(N'[costing].[annual_expenses]'))
ALTER TABLE [costing].[annual_expenses]  WITH CHECK ADD  CONSTRAINT [CK_annual_expenses_amount] CHECK  (([amount_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[CK_annual_expenses_amount]') AND parent_object_id = OBJECT_ID(N'[costing].[annual_expenses]'))
ALTER TABLE [costing].[annual_expenses] CHECK CONSTRAINT [CK_annual_expenses_amount]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[CK_annual_expenses_type]') AND parent_object_id = OBJECT_ID(N'[costing].[annual_expenses]'))
ALTER TABLE [costing].[annual_expenses]  WITH CHECK ADD  CONSTRAINT [CK_annual_expenses_type] CHECK  (([expense_type]='otro' OR [expense_type]='leasing' OR [expense_type]='informatica' OR [expense_type]='telefono' OR [expense_type]='consumibles' OR [expense_type]='programas' OR [expense_type]='seguros' OR [expense_type]='luz' OR [expense_type]='alquiler'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[CK_annual_expenses_type]') AND parent_object_id = OBJECT_ID(N'[costing].[annual_expenses]'))
ALTER TABLE [costing].[annual_expenses] CHECK CONSTRAINT [CK_annual_expenses_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[costing].[tr_annual_expenses_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_annual_expenses_audit] ON [costing].[annual_expenses]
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
        VALUES (''annual_expenses'', ''costing'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [costing].[annual_expenses] ENABLE TRIGGER [tr_annual_expenses_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[costing].[TR_annual_expenses_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [costing].[TR_annual_expenses_modified_at] ON [costing].[annual_expenses] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [costing].[annual_expenses] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [costing].[annual_expenses] ENABLE TRIGGER [TR_annual_expenses_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[costing].[trg_audit_costing_annual_expenses]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_costing_annual_expenses] ON [costing].[annual_expenses]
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
                ''costing.annual_expenses'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [costing].[annual_expenses] ENABLE TRIGGER [trg_audit_costing_annual_expenses]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[cost_centers]') AND type in (N'U'))
BEGIN
CREATE TABLE [costing].[cost_centers](
	[id] [uniqueidentifier] NOT NULL,
	[center_code] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[center_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[center_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[department_id] [uniqueidentifier] NULL,
	[created_at] [datetime2](7) NOT NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [PK_cost_centers] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_cost_centers_code] UNIQUE NONCLUSTERED 
(
	[company_id] ASC,
	[center_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[costing].[cost_centers]') AND name = N'IX_cost_centers_department_id')
CREATE NONCLUSTERED INDEX [IX_cost_centers_department_id] ON [costing].[cost_centers]
(
	[department_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__cost_centers__id__493AB229]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[cost_centers] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__cost_cent__creat__4C171ED4]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[cost_centers] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__cost_cent__modif__4D0B430D]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[cost_centers] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__cost_cent__is_ac__4DFF6746]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[cost_centers] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[costing].[FK_cost_centers_dept]') AND parent_object_id = OBJECT_ID(N'[costing].[cost_centers]'))
ALTER TABLE [costing].[cost_centers]  WITH CHECK ADD  CONSTRAINT [FK_cost_centers_dept] FOREIGN KEY([department_id])
REFERENCES [box00_adn].[departments] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[costing].[FK_cost_centers_dept]') AND parent_object_id = OBJECT_ID(N'[costing].[cost_centers]'))
ALTER TABLE [costing].[cost_centers] CHECK CONSTRAINT [FK_cost_centers_dept]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[costing].[FK_costing_cost_centers_company]') AND parent_object_id = OBJECT_ID(N'[costing].[cost_centers]'))
ALTER TABLE [costing].[cost_centers]  WITH CHECK ADD  CONSTRAINT [FK_costing_cost_centers_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[costing].[FK_costing_cost_centers_company]') AND parent_object_id = OBJECT_ID(N'[costing].[cost_centers]'))
ALTER TABLE [costing].[cost_centers] CHECK CONSTRAINT [FK_costing_cost_centers_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[CK_cost_centers_type]') AND parent_object_id = OBJECT_ID(N'[costing].[cost_centers]'))
ALTER TABLE [costing].[cost_centers]  WITH CHECK ADD  CONSTRAINT [CK_cost_centers_type] CHECK  (([center_type]='overhead' OR [center_type]='indirecto' OR [center_type]='directo'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[CK_cost_centers_type]') AND parent_object_id = OBJECT_ID(N'[costing].[cost_centers]'))
ALTER TABLE [costing].[cost_centers] CHECK CONSTRAINT [CK_cost_centers_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[costing].[tr_cost_centers_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_cost_centers_audit] ON [costing].[cost_centers]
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
        VALUES (''cost_centers'', ''costing'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [costing].[cost_centers] ENABLE TRIGGER [tr_cost_centers_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[costing].[TR_cost_centers_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [costing].[TR_cost_centers_modified_at] ON [costing].[cost_centers] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [costing].[cost_centers] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [costing].[cost_centers] ENABLE TRIGGER [TR_cost_centers_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[costing].[trg_audit_costing_cost_centers]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_costing_cost_centers] ON [costing].[cost_centers]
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
                ''costing.cost_centers'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [costing].[cost_centers] ENABLE TRIGGER [trg_audit_costing_cost_centers]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[gct_assets]') AND type in (N'U'))
BEGIN
CREATE TABLE [costing].[gct_assets](
	[id] [uniqueidentifier] NOT NULL,
	[machine_id] [uniqueidentifier] NULL,
	[department_id] [uniqueidentifier] NOT NULL,
	[asset_name] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[purchase_price_eur] [decimal](12, 2) NOT NULL,
	[useful_life_years] [int] NOT NULL,
	[annual_depreciation_eur]  AS (case when [useful_life_years]>(0) then CONVERT([decimal](12,2),[purchase_price_eur]/[useful_life_years]) else CONVERT([decimal](12,2),(0.00)) end) PERSISTED,
	[purchase_date] [date] NULL,
	[notes] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](3) NOT NULL,
	[modified_at] [datetime2](3) NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [pk_gct_assets] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[costing].[gct_assets]') AND name = N'IX_gct_assets_machine_id')
CREATE NONCLUSTERED INDEX [IX_gct_assets_machine_id] ON [costing].[gct_assets]
(
	[machine_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[costing].[gct_assets]') AND name = N'ix_gctasset_company')
CREATE NONCLUSTERED INDEX [ix_gctasset_company] ON [costing].[gct_assets]
(
	[company_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[costing].[gct_assets]') AND name = N'ix_gctasset_dept')
CREATE NONCLUSTERED INDEX [ix_gctasset_dept] ON [costing].[gct_assets]
(
	[department_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__gct_assets__id__1BC8ED34]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[gct_assets] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__gct_asset__purch__1CBD116D]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[gct_assets] ADD  DEFAULT ((0.00)) FOR [purchase_price_eur]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__gct_asset__usefu__1DB135A6]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[gct_assets] ADD  DEFAULT ((5)) FOR [useful_life_years]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__gct_asset__creat__1EA559DF]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[gct_assets] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__gct_asset__is_ac__1F997E18]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[gct_assets] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[costing].[FK_costing_gct_assets_company]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_assets]'))
ALTER TABLE [costing].[gct_assets]  WITH CHECK ADD  CONSTRAINT [FK_costing_gct_assets_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[costing].[FK_costing_gct_assets_company]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_assets]'))
ALTER TABLE [costing].[gct_assets] CHECK CONSTRAINT [FK_costing_gct_assets_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[costing].[fk_gctasset_department]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_assets]'))
ALTER TABLE [costing].[gct_assets]  WITH CHECK ADD  CONSTRAINT [fk_gctasset_department] FOREIGN KEY([department_id])
REFERENCES [box00_adn].[departments] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[costing].[fk_gctasset_department]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_assets]'))
ALTER TABLE [costing].[gct_assets] CHECK CONSTRAINT [fk_gctasset_department]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[costing].[fk_gctasset_machine]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_assets]'))
ALTER TABLE [costing].[gct_assets]  WITH CHECK ADD  CONSTRAINT [fk_gctasset_machine] FOREIGN KEY([machine_id])
REFERENCES [master].[machines] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[costing].[fk_gctasset_machine]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_assets]'))
ALTER TABLE [costing].[gct_assets] CHECK CONSTRAINT [fk_gctasset_machine]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[ck_gctasset_life]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_assets]'))
ALTER TABLE [costing].[gct_assets]  WITH CHECK ADD  CONSTRAINT [ck_gctasset_life] CHECK  (([useful_life_years]>=(0) AND [useful_life_years]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[ck_gctasset_life]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_assets]'))
ALTER TABLE [costing].[gct_assets] CHECK CONSTRAINT [ck_gctasset_life]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[ck_gctasset_price]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_assets]'))
ALTER TABLE [costing].[gct_assets]  WITH CHECK ADD  CONSTRAINT [ck_gctasset_price] CHECK  (([purchase_price_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[ck_gctasset_price]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_assets]'))
ALTER TABLE [costing].[gct_assets] CHECK CONSTRAINT [ck_gctasset_price]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[costing].[tr_gct_assets_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_gct_assets_audit] ON [costing].[gct_assets]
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
        VALUES (''gct_assets'', ''costing'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [costing].[gct_assets] ENABLE TRIGGER [tr_gct_assets_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[costing].[TR_gct_assets_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [costing].[TR_gct_assets_modified_at] ON [costing].[gct_assets] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [costing].[gct_assets] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [costing].[gct_assets] ENABLE TRIGGER [TR_gct_assets_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[costing].[trg_audit_costing_gct_assets]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_costing_gct_assets] ON [costing].[gct_assets]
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
                ''costing.gct_assets'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [costing].[gct_assets] ENABLE TRIGGER [trg_audit_costing_gct_assets]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[gct_config]') AND type in (N'U'))
BEGIN
CREATE TABLE [costing].[gct_config](
	[id] [uniqueidentifier] NOT NULL,
	[department_id] [uniqueidentifier] NULL,
	[fiscal_year] [int] NOT NULL,
	[working_days] [decimal](7, 2) NOT NULL,
	[hours_per_day] [decimal](3, 1) NOT NULL,
	[efficiency_factor] [decimal](5, 4) NOT NULL,
	[direct_staff_count] [int] NOT NULL,
	[indirect_staff_count] [int] NOT NULL,
	[profit_target_eur] [decimal](12, 2) NOT NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](3) NOT NULL,
	[modified_at] [datetime2](3) NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [pk_gct_config] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_gctcfg_dept_company_year] UNIQUE NONCLUSTERED 
(
	[department_id] ASC,
	[company_id] ASC,
	[fiscal_year] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[costing].[gct_config]') AND name = N'ix_gctcfg_company_year')
CREATE NONCLUSTERED INDEX [ix_gctcfg_company_year] ON [costing].[gct_config]
(
	[company_id] ASC,
	[fiscal_year] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__gct_config__id__7F2CAE86]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[gct_config] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__gct_confi__worki__0020D2BF]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[gct_config] ADD  DEFAULT ((218.8)) FOR [working_days]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__gct_confi__hours__0114F6F8]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[gct_config] ADD  DEFAULT ((8.0)) FOR [hours_per_day]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__gct_confi__effic__02091B31]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[gct_config] ADD  DEFAULT ((0.8800)) FOR [efficiency_factor]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__gct_confi__direc__02FD3F6A]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[gct_config] ADD  DEFAULT ((0)) FOR [direct_staff_count]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__gct_confi__indir__03F163A3]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[gct_config] ADD  DEFAULT ((0)) FOR [indirect_staff_count]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__gct_confi__profi__04E587DC]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[gct_config] ADD  DEFAULT ((0.00)) FOR [profit_target_eur]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__gct_confi__creat__05D9AC15]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[gct_config] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__gct_confi__is_ac__06CDD04E]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[gct_config] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[costing].[FK_costing_gct_config_company]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_config]'))
ALTER TABLE [costing].[gct_config]  WITH CHECK ADD  CONSTRAINT [FK_costing_gct_config_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[costing].[FK_costing_gct_config_company]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_config]'))
ALTER TABLE [costing].[gct_config] CHECK CONSTRAINT [FK_costing_gct_config_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[costing].[fk_gctcfg_department]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_config]'))
ALTER TABLE [costing].[gct_config]  WITH CHECK ADD  CONSTRAINT [fk_gctcfg_department] FOREIGN KEY([department_id])
REFERENCES [box00_adn].[departments] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[costing].[fk_gctcfg_department]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_config]'))
ALTER TABLE [costing].[gct_config] CHECK CONSTRAINT [fk_gctcfg_department]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[CK_gct_config_direct_staff_count_nonneg]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_config]'))
ALTER TABLE [costing].[gct_config]  WITH CHECK ADD  CONSTRAINT [CK_gct_config_direct_staff_count_nonneg] CHECK  (([direct_staff_count] IS NULL OR [direct_staff_count]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[CK_gct_config_direct_staff_count_nonneg]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_config]'))
ALTER TABLE [costing].[gct_config] CHECK CONSTRAINT [CK_gct_config_direct_staff_count_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[CK_gct_config_indirect_staff_count_nonneg]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_config]'))
ALTER TABLE [costing].[gct_config]  WITH CHECK ADD  CONSTRAINT [CK_gct_config_indirect_staff_count_nonneg] CHECK  (([indirect_staff_count] IS NULL OR [indirect_staff_count]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[CK_gct_config_indirect_staff_count_nonneg]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_config]'))
ALTER TABLE [costing].[gct_config] CHECK CONSTRAINT [CK_gct_config_indirect_staff_count_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[CK_gct_config_working_days_nonneg]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_config]'))
ALTER TABLE [costing].[gct_config]  WITH CHECK ADD  CONSTRAINT [CK_gct_config_working_days_nonneg] CHECK  (([working_days] IS NULL OR [working_days]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[CK_gct_config_working_days_nonneg]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_config]'))
ALTER TABLE [costing].[gct_config] CHECK CONSTRAINT [CK_gct_config_working_days_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[ck_gctcfg_efficiency]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_config]'))
ALTER TABLE [costing].[gct_config]  WITH CHECK ADD  CONSTRAINT [ck_gctcfg_efficiency] CHECK  (([efficiency_factor]>(0) AND [efficiency_factor]<=(1)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[ck_gctcfg_efficiency]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_config]'))
ALTER TABLE [costing].[gct_config] CHECK CONSTRAINT [ck_gctcfg_efficiency]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[ck_gctcfg_fiscal_year]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_config]'))
ALTER TABLE [costing].[gct_config]  WITH CHECK ADD  CONSTRAINT [ck_gctcfg_fiscal_year] CHECK  (([fiscal_year]>=(2020) AND [fiscal_year]<=(2050)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[ck_gctcfg_fiscal_year]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_config]'))
ALTER TABLE [costing].[gct_config] CHECK CONSTRAINT [ck_gctcfg_fiscal_year]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[ck_gctcfg_hours]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_config]'))
ALTER TABLE [costing].[gct_config]  WITH CHECK ADD  CONSTRAINT [ck_gctcfg_hours] CHECK  (([hours_per_day]>(0) AND [hours_per_day]<=(24)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[ck_gctcfg_hours]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_config]'))
ALTER TABLE [costing].[gct_config] CHECK CONSTRAINT [ck_gctcfg_hours]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[ck_gctcfg_working_days]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_config]'))
ALTER TABLE [costing].[gct_config]  WITH CHECK ADD  CONSTRAINT [ck_gctcfg_working_days] CHECK  (([working_days]>(0) AND [working_days]<=(365)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[ck_gctcfg_working_days]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_config]'))
ALTER TABLE [costing].[gct_config] CHECK CONSTRAINT [ck_gctcfg_working_days]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[costing].[tr_gct_config_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_gct_config_audit] ON [costing].[gct_config]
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
        VALUES (''gct_config'', ''costing'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [costing].[gct_config] ENABLE TRIGGER [tr_gct_config_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[costing].[TR_gct_config_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [costing].[TR_gct_config_modified_at] ON [costing].[gct_config] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [costing].[gct_config] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [costing].[gct_config] ENABLE TRIGGER [TR_gct_config_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[costing].[trg_audit_costing_gct_config]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_costing_gct_config] ON [costing].[gct_config]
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
                ''costing.gct_config'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [costing].[gct_config] ENABLE TRIGGER [trg_audit_costing_gct_config]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[gct_expenses]') AND type in (N'U'))
BEGIN
CREATE TABLE [costing].[gct_expenses](
	[id] [uniqueidentifier] NOT NULL,
	[department_id] [uniqueidentifier] NULL,
	[fiscal_year] [int] NOT NULL,
	[expense_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[expense_name] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[annual_amount_eur] [decimal](12, 2) NOT NULL,
	[is_direct] [bit] NOT NULL,
	[notes] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](3) NOT NULL,
	[modified_at] [datetime2](3) NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [pk_gct_expenses] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[costing].[gct_expenses]') AND name = N'ix_gctexp_company_year')
CREATE NONCLUSTERED INDEX [ix_gctexp_company_year] ON [costing].[gct_expenses]
(
	[company_id] ASC,
	[fiscal_year] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[costing].[gct_expenses]') AND name = N'ix_gctexp_dept_year')
CREATE NONCLUSTERED INDEX [ix_gctexp_dept_year] ON [costing].[gct_expenses]
(
	[department_id] ASC,
	[fiscal_year] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__gct_expenses__id__273A9FE0]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[gct_expenses] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__gct_expen__expen__282EC419]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[gct_expenses] ADD  DEFAULT ('otro') FOR [expense_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__gct_expen__annua__2922E852]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[gct_expenses] ADD  DEFAULT ((0.00)) FOR [annual_amount_eur]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__gct_expen__is_di__2A170C8B]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[gct_expenses] ADD  DEFAULT ((0)) FOR [is_direct]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__gct_expen__creat__2B0B30C4]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[gct_expenses] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__gct_expen__is_ac__2BFF54FD]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[gct_expenses] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[costing].[FK_costing_gct_expenses_company]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_expenses]'))
ALTER TABLE [costing].[gct_expenses]  WITH CHECK ADD  CONSTRAINT [FK_costing_gct_expenses_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[costing].[FK_costing_gct_expenses_company]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_expenses]'))
ALTER TABLE [costing].[gct_expenses] CHECK CONSTRAINT [FK_costing_gct_expenses_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[costing].[fk_gctexp_department]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_expenses]'))
ALTER TABLE [costing].[gct_expenses]  WITH CHECK ADD  CONSTRAINT [fk_gctexp_department] FOREIGN KEY([department_id])
REFERENCES [box00_adn].[departments] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[costing].[fk_gctexp_department]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_expenses]'))
ALTER TABLE [costing].[gct_expenses] CHECK CONSTRAINT [fk_gctexp_department]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[ck_gctexp_amount]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_expenses]'))
ALTER TABLE [costing].[gct_expenses]  WITH CHECK ADD  CONSTRAINT [ck_gctexp_amount] CHECK  (([annual_amount_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[ck_gctexp_amount]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_expenses]'))
ALTER TABLE [costing].[gct_expenses] CHECK CONSTRAINT [ck_gctexp_amount]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[ck_gctexp_fiscal_year]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_expenses]'))
ALTER TABLE [costing].[gct_expenses]  WITH CHECK ADD  CONSTRAINT [ck_gctexp_fiscal_year] CHECK  (([fiscal_year]>=(2020) AND [fiscal_year]<=(2050)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[ck_gctexp_fiscal_year]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_expenses]'))
ALTER TABLE [costing].[gct_expenses] CHECK CONSTRAINT [ck_gctexp_fiscal_year]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[ck_gctexp_type]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_expenses]'))
ALTER TABLE [costing].[gct_expenses]  WITH CHECK ADD  CONSTRAINT [ck_gctexp_type] CHECK  (([expense_type]='otro' OR [expense_type]='transporte' OR [expense_type]='subcontratacion' OR [expense_type]='herramientas' OR [expense_type]='mantenimiento' OR [expense_type]='epi' OR [expense_type]='formacion' OR [expense_type]='leasing' OR [expense_type]='informatica' OR [expense_type]='telefono' OR [expense_type]='consumibles' OR [expense_type]='programas' OR [expense_type]='seguros' OR [expense_type]='luz' OR [expense_type]='alquiler'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[ck_gctexp_type]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_expenses]'))
ALTER TABLE [costing].[gct_expenses] CHECK CONSTRAINT [ck_gctexp_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[costing].[tr_gct_expenses_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_gct_expenses_audit] ON [costing].[gct_expenses]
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
        VALUES (''gct_expenses'', ''costing'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [costing].[gct_expenses] ENABLE TRIGGER [tr_gct_expenses_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[costing].[TR_gct_expenses_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [costing].[TR_gct_expenses_modified_at] ON [costing].[gct_expenses] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [costing].[gct_expenses] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [costing].[gct_expenses] ENABLE TRIGGER [TR_gct_expenses_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[costing].[trg_audit_costing_gct_expenses]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_costing_gct_expenses] ON [costing].[gct_expenses]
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
                ''costing.gct_expenses'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [costing].[gct_expenses] ENABLE TRIGGER [trg_audit_costing_gct_expenses]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[gct_staff_costs]') AND type in (N'U'))
BEGIN
CREATE TABLE [costing].[gct_staff_costs](
	[id] [uniqueidentifier] NOT NULL,
	[staff_id] [uniqueidentifier] NULL,
	[department_id] [uniqueidentifier] NOT NULL,
	[fiscal_year] [int] NOT NULL,
	[employee_name] [nvarchar](150) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_direct] [bit] NOT NULL,
	[annual_gross_salary_eur] [decimal](12, 2) NOT NULL,
	[social_security_pct] [decimal](5, 2) NOT NULL,
	[social_security_eur]  AS (CONVERT([decimal](12,2),([annual_gross_salary_eur]*[social_security_pct])/(100.0))) PERSISTED,
	[total_cost_eur]  AS (CONVERT([decimal](12,2),[annual_gross_salary_eur]+([annual_gross_salary_eur]*[social_security_pct])/(100.0))) PERSISTED,
	[created_at] [datetime2](3) NOT NULL,
	[modified_at] [datetime2](3) NULL,
	[is_active] [bit] NOT NULL,
	[severance_days_per_year] [int] NOT NULL,
	[seniority_years] [int] NOT NULL,
	[severance_provision_eur] [decimal](12, 2) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [pk_gct_staff_costs] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[costing].[gct_staff_costs]') AND name = N'idx_FK_costing_gct_staff_costs_company')
CREATE NONCLUSTERED INDEX [idx_FK_costing_gct_staff_costs_company] ON [costing].[gct_staff_costs]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[costing].[gct_staff_costs]') AND name = N'IX_gct_staff_costs_staff_id_fk')
CREATE NONCLUSTERED INDEX [IX_gct_staff_costs_staff_id_fk] ON [costing].[gct_staff_costs]
(
	[staff_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[costing].[gct_staff_costs]') AND name = N'ix_gctstaff_dept_year')
CREATE NONCLUSTERED INDEX [ix_gctstaff_dept_year] ON [costing].[gct_staff_costs]
(
	[department_id] ASC,
	[fiscal_year] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__gct_staff_co__id__0F63164F]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[gct_staff_costs] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__gct_staff__is_di__10573A88]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[gct_staff_costs] ADD  DEFAULT ((1)) FOR [is_direct]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__gct_staff__annua__114B5EC1]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[gct_staff_costs] ADD  DEFAULT ((0.00)) FOR [annual_gross_salary_eur]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__gct_staff__socia__123F82FA]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[gct_staff_costs] ADD  DEFAULT ((33.00)) FOR [social_security_pct]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__gct_staff__creat__1333A733]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[gct_staff_costs] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__gct_staff__is_ac__1427CB6C]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[gct_staff_costs] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__gct_staff__sever__343573A2]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[gct_staff_costs] ADD  DEFAULT ((20)) FOR [severance_days_per_year]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__gct_staff__senio__352997DB]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[gct_staff_costs] ADD  DEFAULT ((1)) FOR [seniority_years]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__gct_staff__sever__361DBC14]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[gct_staff_costs] ADD  DEFAULT ((0)) FOR [severance_provision_eur]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[costing].[FK_costing_gct_staff_costs_company]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_staff_costs]'))
ALTER TABLE [costing].[gct_staff_costs]  WITH CHECK ADD  CONSTRAINT [FK_costing_gct_staff_costs_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[costing].[FK_costing_gct_staff_costs_company]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_staff_costs]'))
ALTER TABLE [costing].[gct_staff_costs] CHECK CONSTRAINT [FK_costing_gct_staff_costs_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[costing].[FK_gct_staff_costs_staff_id]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_staff_costs]'))
ALTER TABLE [costing].[gct_staff_costs]  WITH CHECK ADD  CONSTRAINT [FK_gct_staff_costs_staff_id] FOREIGN KEY([staff_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[costing].[FK_gct_staff_costs_staff_id]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_staff_costs]'))
ALTER TABLE [costing].[gct_staff_costs] CHECK CONSTRAINT [FK_gct_staff_costs_staff_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[costing].[fk_gctstaff_department]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_staff_costs]'))
ALTER TABLE [costing].[gct_staff_costs]  WITH CHECK ADD  CONSTRAINT [fk_gctstaff_department] FOREIGN KEY([department_id])
REFERENCES [box00_adn].[departments] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[costing].[fk_gctstaff_department]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_staff_costs]'))
ALTER TABLE [costing].[gct_staff_costs] CHECK CONSTRAINT [fk_gctstaff_department]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[CHK_costing_gct_staff_costs_total_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_staff_costs]'))
ALTER TABLE [costing].[gct_staff_costs]  WITH CHECK ADD  CONSTRAINT [CHK_costing_gct_staff_costs_total_cost_eur_nn] CHECK  (([total_cost_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[CHK_costing_gct_staff_costs_total_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_staff_costs]'))
ALTER TABLE [costing].[gct_staff_costs] CHECK CONSTRAINT [CHK_costing_gct_staff_costs_total_cost_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[CK_gct_staff_costs_severance_provision_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_staff_costs]'))
ALTER TABLE [costing].[gct_staff_costs]  WITH CHECK ADD  CONSTRAINT [CK_gct_staff_costs_severance_provision_eur_nonneg] CHECK  (([severance_provision_eur] IS NULL OR [severance_provision_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[CK_gct_staff_costs_severance_provision_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_staff_costs]'))
ALTER TABLE [costing].[gct_staff_costs] CHECK CONSTRAINT [CK_gct_staff_costs_severance_provision_eur_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[ck_gctstaff_fiscal_year]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_staff_costs]'))
ALTER TABLE [costing].[gct_staff_costs]  WITH CHECK ADD  CONSTRAINT [ck_gctstaff_fiscal_year] CHECK  (([fiscal_year]>=(2020) AND [fiscal_year]<=(2050)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[ck_gctstaff_fiscal_year]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_staff_costs]'))
ALTER TABLE [costing].[gct_staff_costs] CHECK CONSTRAINT [ck_gctstaff_fiscal_year]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[ck_gctstaff_salary]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_staff_costs]'))
ALTER TABLE [costing].[gct_staff_costs]  WITH CHECK ADD  CONSTRAINT [ck_gctstaff_salary] CHECK  (([annual_gross_salary_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[ck_gctstaff_salary]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_staff_costs]'))
ALTER TABLE [costing].[gct_staff_costs] CHECK CONSTRAINT [ck_gctstaff_salary]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[ck_gctstaff_ss_pct]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_staff_costs]'))
ALTER TABLE [costing].[gct_staff_costs]  WITH CHECK ADD  CONSTRAINT [ck_gctstaff_ss_pct] CHECK  (([social_security_pct]>=(0) AND [social_security_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[ck_gctstaff_ss_pct]') AND parent_object_id = OBJECT_ID(N'[costing].[gct_staff_costs]'))
ALTER TABLE [costing].[gct_staff_costs] CHECK CONSTRAINT [ck_gctstaff_ss_pct]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[costing].[tr_gct_staff_costs_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_gct_staff_costs_audit] ON [costing].[gct_staff_costs]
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
        VALUES (''gct_staff_costs'', ''costing'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [costing].[gct_staff_costs] ENABLE TRIGGER [tr_gct_staff_costs_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[costing].[TR_gct_staff_costs_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [costing].[TR_gct_staff_costs_modified_at] ON [costing].[gct_staff_costs] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [costing].[gct_staff_costs] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [costing].[gct_staff_costs] ENABLE TRIGGER [TR_gct_staff_costs_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[costing].[trg_audit_costing_gct_staff_costs]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_costing_gct_staff_costs] ON [costing].[gct_staff_costs]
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
                ''costing.gct_staff_costs'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [costing].[gct_staff_costs] ENABLE TRIGGER [trg_audit_costing_gct_staff_costs]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[hourly_rate_config]') AND type in (N'U'))
BEGIN
CREATE TABLE [costing].[hourly_rate_config](
	[id] [uniqueidentifier] NOT NULL,
	[fiscal_year] [int] NOT NULL,
	[working_days] [int] NOT NULL,
	[hours_per_day] [decimal](4, 2) NOT NULL,
	[efficiency_factor] [decimal](5, 4) NOT NULL,
	[total_direct_staff] [int] NOT NULL,
	[total_indirect_staff] [int] NOT NULL,
	[target_profit_eur] [decimal](12, 4) NOT NULL,
	[calculated_hourly_rate] [decimal](10, 4) NULL,
	[created_at] [datetime2](7) NOT NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [PK_hourly_rate_config] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_hourly_rate_year] UNIQUE NONCLUSTERED 
(
	[company_id] ASC,
	[fiscal_year] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__hourly_rate___id__52C41C63]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[hourly_rate_config] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__hourly_ra__hours__54AC64D5]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[hourly_rate_config] ADD  DEFAULT ((8.00)) FOR [hours_per_day]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__hourly_ra__effic__55A0890E]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[hourly_rate_config] ADD  DEFAULT ((0.8800)) FOR [efficiency_factor]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__hourly_ra__targe__5694AD47]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[hourly_rate_config] ADD  DEFAULT ((0)) FOR [target_profit_eur]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__hourly_ra__creat__5788D180]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[hourly_rate_config] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__hourly_ra__modif__587CF5B9]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[hourly_rate_config] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__hourly_ra__is_ac__597119F2]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[hourly_rate_config] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[costing].[FK_costing_hourly_rate_config_company]') AND parent_object_id = OBJECT_ID(N'[costing].[hourly_rate_config]'))
ALTER TABLE [costing].[hourly_rate_config]  WITH CHECK ADD  CONSTRAINT [FK_costing_hourly_rate_config_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[costing].[FK_costing_hourly_rate_config_company]') AND parent_object_id = OBJECT_ID(N'[costing].[hourly_rate_config]'))
ALTER TABLE [costing].[hourly_rate_config] CHECK CONSTRAINT [FK_costing_hourly_rate_config_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[CHK_costing_hourly_rate_config_total_direct_staff_nn]') AND parent_object_id = OBJECT_ID(N'[costing].[hourly_rate_config]'))
ALTER TABLE [costing].[hourly_rate_config]  WITH CHECK ADD  CONSTRAINT [CHK_costing_hourly_rate_config_total_direct_staff_nn] CHECK  (([total_direct_staff]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[CHK_costing_hourly_rate_config_total_direct_staff_nn]') AND parent_object_id = OBJECT_ID(N'[costing].[hourly_rate_config]'))
ALTER TABLE [costing].[hourly_rate_config] CHECK CONSTRAINT [CHK_costing_hourly_rate_config_total_direct_staff_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[CHK_costing_hourly_rate_config_total_indirect_staff_nn]') AND parent_object_id = OBJECT_ID(N'[costing].[hourly_rate_config]'))
ALTER TABLE [costing].[hourly_rate_config]  WITH CHECK ADD  CONSTRAINT [CHK_costing_hourly_rate_config_total_indirect_staff_nn] CHECK  (([total_indirect_staff]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[CHK_costing_hourly_rate_config_total_indirect_staff_nn]') AND parent_object_id = OBJECT_ID(N'[costing].[hourly_rate_config]'))
ALTER TABLE [costing].[hourly_rate_config] CHECK CONSTRAINT [CHK_costing_hourly_rate_config_total_indirect_staff_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[CK_hourly_rate_config_working_days_nonneg]') AND parent_object_id = OBJECT_ID(N'[costing].[hourly_rate_config]'))
ALTER TABLE [costing].[hourly_rate_config]  WITH CHECK ADD  CONSTRAINT [CK_hourly_rate_config_working_days_nonneg] CHECK  (([working_days] IS NULL OR [working_days]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[CK_hourly_rate_config_working_days_nonneg]') AND parent_object_id = OBJECT_ID(N'[costing].[hourly_rate_config]'))
ALTER TABLE [costing].[hourly_rate_config] CHECK CONSTRAINT [CK_hourly_rate_config_working_days_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[costing].[tr_hourly_rate_config_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_hourly_rate_config_audit] ON [costing].[hourly_rate_config]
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
        VALUES (''hourly_rate_config'', ''costing'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [costing].[hourly_rate_config] ENABLE TRIGGER [tr_hourly_rate_config_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[costing].[TR_hourly_rate_config_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [costing].[TR_hourly_rate_config_modified_at] ON [costing].[hourly_rate_config] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [costing].[hourly_rate_config] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [costing].[hourly_rate_config] ENABLE TRIGGER [TR_hourly_rate_config_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[costing].[trg_audit_costing_hourly_rate_config]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_costing_hourly_rate_config] ON [costing].[hourly_rate_config]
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
                ''costing.hourly_rate_config'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [costing].[hourly_rate_config] ENABLE TRIGGER [trg_audit_costing_hourly_rate_config]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[machining_rate_factors]') AND type in (N'U'))
BEGIN
CREATE TABLE [costing].[machining_rate_factors](
	[id] [uniqueidentifier] NOT NULL,
	[operation_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[material_group] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[machine_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[rate_per_unit] [decimal](10, 4) NOT NULL,
	[rate_unit] [varchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[setup_time_minutes] [int] NOT NULL,
	[description] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_mrf] UNIQUE NONCLUSTERED 
(
	[company_id] ASC,
	[operation_type] ASC,
	[material_group] ASC,
	[machine_type] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__machining_ra__id__60A82766]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[machining_rate_factors] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__machining__rate___619C4B9F]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[machining_rate_factors] ADD  DEFAULT ('cm3') FOR [rate_unit]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__machining__setup__62906FD8]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[machining_rate_factors] ADD  DEFAULT ((30)) FOR [setup_time_minutes]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__machining__is_ac__6478B84A]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[machining_rate_factors] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__machining__creat__656CDC83]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[machining_rate_factors] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__machining__modif__15B34E87]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[machining_rate_factors] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[costing].[FK_costing_machining_rate_factors_company]') AND parent_object_id = OBJECT_ID(N'[costing].[machining_rate_factors]'))
ALTER TABLE [costing].[machining_rate_factors]  WITH CHECK ADD  CONSTRAINT [FK_costing_machining_rate_factors_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[costing].[FK_costing_machining_rate_factors_company]') AND parent_object_id = OBJECT_ID(N'[costing].[machining_rate_factors]'))
ALTER TABLE [costing].[machining_rate_factors] CHECK CONSTRAINT [FK_costing_machining_rate_factors_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[CK_machining_rate_factors_setup_time_minutes_nonneg]') AND parent_object_id = OBJECT_ID(N'[costing].[machining_rate_factors]'))
ALTER TABLE [costing].[machining_rate_factors]  WITH CHECK ADD  CONSTRAINT [CK_machining_rate_factors_setup_time_minutes_nonneg] CHECK  (([setup_time_minutes] IS NULL OR [setup_time_minutes]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[CK_machining_rate_factors_setup_time_minutes_nonneg]') AND parent_object_id = OBJECT_ID(N'[costing].[machining_rate_factors]'))
ALTER TABLE [costing].[machining_rate_factors] CHECK CONSTRAINT [CK_machining_rate_factors_setup_time_minutes_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[CK_rate_machine_type]') AND parent_object_id = OBJECT_ID(N'[costing].[machining_rate_factors]'))
ALTER TABLE [costing].[machining_rate_factors]  WITH CHECK ADD  CONSTRAINT [CK_rate_machine_type] CHECK  (([machine_type]='saw' OR [machine_type]='rectificadora' OR [machine_type]='edm_wire' OR [machine_type]='edm_penetracion' OR [machine_type]='edm_hilo' OR [machine_type]='cnc_mill' OR [machine_type]='cnc_5ejes' OR [machine_type]='cnc_3ejes' OR [machine_type]='cmm' OR [machine_type]='cam_station' OR [machine_type]='bench'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[CK_rate_machine_type]') AND parent_object_id = OBJECT_ID(N'[costing].[machining_rate_factors]'))
ALTER TABLE [costing].[machining_rate_factors] CHECK CONSTRAINT [CK_rate_machine_type]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[CK_rate_operation_type]') AND parent_object_id = OBJECT_ID(N'[costing].[machining_rate_factors]'))
ALTER TABLE [costing].[machining_rate_factors]  WITH CHECK ADD  CONSTRAINT [CK_rate_operation_type] CHECK  (([operation_type]='taladrado' OR [operation_type]='rectificado' OR [operation_type]='prog_edm' OR [operation_type]='prog_cnc' OR [operation_type]='prep_raw' OR [operation_type]='metro' OR [operation_type]='fitting' OR [operation_type]='finish_mill' OR [operation_type]='edm_wire' OR [operation_type]='edm_penetracion' OR [operation_type]='edm_hilo' OR [operation_type]='desbaste' OR [operation_type]='acabado'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[CK_rate_operation_type]') AND parent_object_id = OBJECT_ID(N'[costing].[machining_rate_factors]'))
ALTER TABLE [costing].[machining_rate_factors] CHECK CONSTRAINT [CK_rate_operation_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[costing].[tr_machining_rate_factors_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_machining_rate_factors_audit] ON [costing].[machining_rate_factors]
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
        VALUES (''machining_rate_factors'', ''costing'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [costing].[machining_rate_factors] ENABLE TRIGGER [tr_machining_rate_factors_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[costing].[TR_machining_rate_factors_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [costing].[TR_machining_rate_factors_modified_at] ON [costing].[machining_rate_factors] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [costing].[machining_rate_factors] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [costing].[machining_rate_factors] ENABLE TRIGGER [TR_machining_rate_factors_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[costing].[trg_audit_costing_machining_rate_factors]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_costing_machining_rate_factors] ON [costing].[machining_rate_factors]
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
                ''costing.machining_rate_factors'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [costing].[machining_rate_factors] ENABLE TRIGGER [trg_audit_costing_machining_rate_factors]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[rate_factor_feedback]') AND type in (N'U'))
BEGIN
CREATE TABLE [costing].[rate_factor_feedback](
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[rate_factor_id] [uniqueidentifier] NOT NULL,
	[work_order_id] [uniqueidentifier] NOT NULL,
	[operation_type] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[material_group] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[machine_type] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[estimated_minutes] [decimal](10, 2) NOT NULL,
	[actual_minutes] [decimal](10, 2) NOT NULL,
	[deviation_pct]  AS (round(case when [estimated_minutes]>(0) then (([actual_minutes]-[estimated_minutes])/[estimated_minutes])*(100) else (0) end,(2))) PERSISTED,
	[adjustment_applied] [decimal](8, 4) NULL,
	[new_rate_per_unit] [decimal](12, 4) NULL,
	[learning_iteration] [int] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [varchar](100) COLLATE Modern_Spanish_CI_AS NULL,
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
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[costing].[rate_factor_feedback]') AND name = N'IX_rate_factor_feedback_work_order_id_fk')
CREATE NONCLUSTERED INDEX [IX_rate_factor_feedback_work_order_id_fk] ON [costing].[rate_factor_feedback]
(
	[work_order_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[costing].[rate_factor_feedback]') AND name = N'IX_rate_feedback_factor')
CREATE NONCLUSTERED INDEX [IX_rate_feedback_factor] ON [costing].[rate_factor_feedback]
(
	[rate_factor_id] ASC,
	[created_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__rate_fact__learn__3FFCF760]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[rate_factor_feedback] ADD  DEFAULT ((1)) FOR [learning_iteration]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__rate_fact__creat__40F11B99]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[rate_factor_feedback] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__rate_fact__modif__19B8E995]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[rate_factor_feedback] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[costing].[FK_rate_factor_feedback_rate_factor_id]') AND parent_object_id = OBJECT_ID(N'[costing].[rate_factor_feedback]'))
ALTER TABLE [costing].[rate_factor_feedback]  WITH CHECK ADD  CONSTRAINT [FK_rate_factor_feedback_rate_factor_id] FOREIGN KEY([rate_factor_id])
REFERENCES [costing].[machining_rate_factors] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[costing].[FK_rate_factor_feedback_rate_factor_id]') AND parent_object_id = OBJECT_ID(N'[costing].[rate_factor_feedback]'))
ALTER TABLE [costing].[rate_factor_feedback] CHECK CONSTRAINT [FK_rate_factor_feedback_rate_factor_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[costing].[FK_rate_factor_feedback_work_order_id_to_work_orders]') AND parent_object_id = OBJECT_ID(N'[costing].[rate_factor_feedback]'))
ALTER TABLE [costing].[rate_factor_feedback]  WITH CHECK ADD  CONSTRAINT [FK_rate_factor_feedback_work_order_id_to_work_orders] FOREIGN KEY([work_order_id])
REFERENCES [maintenance].[work_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[costing].[FK_rate_factor_feedback_work_order_id_to_work_orders]') AND parent_object_id = OBJECT_ID(N'[costing].[rate_factor_feedback]'))
ALTER TABLE [costing].[rate_factor_feedback] CHECK CONSTRAINT [FK_rate_factor_feedback_work_order_id_to_work_orders]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[CK_rate_factor_feedback_actual_minutes_nonneg]') AND parent_object_id = OBJECT_ID(N'[costing].[rate_factor_feedback]'))
ALTER TABLE [costing].[rate_factor_feedback]  WITH CHECK ADD  CONSTRAINT [CK_rate_factor_feedback_actual_minutes_nonneg] CHECK  (([actual_minutes] IS NULL OR [actual_minutes]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[CK_rate_factor_feedback_actual_minutes_nonneg]') AND parent_object_id = OBJECT_ID(N'[costing].[rate_factor_feedback]'))
ALTER TABLE [costing].[rate_factor_feedback] CHECK CONSTRAINT [CK_rate_factor_feedback_actual_minutes_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[CK_rate_factor_feedback_estimated_minutes_nonneg]') AND parent_object_id = OBJECT_ID(N'[costing].[rate_factor_feedback]'))
ALTER TABLE [costing].[rate_factor_feedback]  WITH CHECK ADD  CONSTRAINT [CK_rate_factor_feedback_estimated_minutes_nonneg] CHECK  (([estimated_minutes] IS NULL OR [estimated_minutes]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[CK_rate_factor_feedback_estimated_minutes_nonneg]') AND parent_object_id = OBJECT_ID(N'[costing].[rate_factor_feedback]'))
ALTER TABLE [costing].[rate_factor_feedback] CHECK CONSTRAINT [CK_rate_factor_feedback_estimated_minutes_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[costing].[tr_rate_factor_feedback_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_rate_factor_feedback_audit] ON [costing].[rate_factor_feedback]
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
        VALUES (''rate_factor_feedback'', ''costing'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [costing].[rate_factor_feedback] ENABLE TRIGGER [tr_rate_factor_feedback_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[costing].[TR_rate_factor_feedback_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [costing].[TR_rate_factor_feedback_modified_at] ON [costing].[rate_factor_feedback] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [costing].[rate_factor_feedback] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [costing].[rate_factor_feedback] ENABLE TRIGGER [TR_rate_factor_feedback_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[costing].[trg_audit_costing_rate_factor_feedback]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_costing_rate_factor_feedback] ON [costing].[rate_factor_feedback]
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
                ''costing.rate_factor_feedback'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [costing].[rate_factor_feedback] ENABLE TRIGGER [trg_audit_costing_rate_factor_feedback]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[salary_components]') AND type in (N'U'))
BEGIN
CREATE TABLE [costing].[salary_components](
	[id] [uniqueidentifier] NOT NULL,
	[staff_id] [uniqueidentifier] NOT NULL,
	[fiscal_year] [int] NOT NULL,
	[base_salary_eur] [decimal](12, 4) NOT NULL,
	[social_security_pct] [decimal](5, 2) NOT NULL,
	[social_security_eur]  AS (([base_salary_eur]*[social_security_pct])/(100.0)) PERSISTED,
	[is_direct_labor] [bit] NOT NULL,
	[cost_center_id] [uniqueidentifier] NULL,
	[created_at] [datetime2](7) NOT NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [PK_salary_components] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_salary_staff_year] UNIQUE NONCLUSTERED 
(
	[staff_id] ASC,
	[fiscal_year] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[costing].[salary_components]') AND name = N'IX_salary_components_cost_center_id')
CREATE NONCLUSTERED INDEX [IX_salary_components_cost_center_id] ON [costing].[salary_components]
(
	[cost_center_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__salary_compo__id__64E2CC9E]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[salary_components] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__salary_co__socia__65D6F0D7]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[salary_components] ADD  DEFAULT ((33.00)) FOR [social_security_pct]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__salary_co__is_di__66CB1510]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[salary_components] ADD  DEFAULT ((1)) FOR [is_direct_labor]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__salary_co__creat__67BF3949]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[salary_components] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__salary_co__modif__68B35D82]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[salary_components] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF__salary_co__is_ac__69A781BB]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[salary_components] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[costing].[FK_salary_center]') AND parent_object_id = OBJECT_ID(N'[costing].[salary_components]'))
ALTER TABLE [costing].[salary_components]  WITH CHECK ADD  CONSTRAINT [FK_salary_center] FOREIGN KEY([cost_center_id])
REFERENCES [costing].[cost_centers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[costing].[FK_salary_center]') AND parent_object_id = OBJECT_ID(N'[costing].[salary_components]'))
ALTER TABLE [costing].[salary_components] CHECK CONSTRAINT [FK_salary_center]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[costing].[FK_salary_staff]') AND parent_object_id = OBJECT_ID(N'[costing].[salary_components]'))
ALTER TABLE [costing].[salary_components]  WITH CHECK ADD  CONSTRAINT [FK_salary_staff] FOREIGN KEY([staff_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[costing].[FK_salary_staff]') AND parent_object_id = OBJECT_ID(N'[costing].[salary_components]'))
ALTER TABLE [costing].[salary_components] CHECK CONSTRAINT [FK_salary_staff]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[CK_salary_components_base_salary_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[costing].[salary_components]'))
ALTER TABLE [costing].[salary_components]  WITH CHECK ADD  CONSTRAINT [CK_salary_components_base_salary_eur_nonneg] CHECK  (([base_salary_eur] IS NULL OR [base_salary_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[CK_salary_components_base_salary_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[costing].[salary_components]'))
ALTER TABLE [costing].[salary_components] CHECK CONSTRAINT [CK_salary_components_base_salary_eur_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[CK_salary_components_social_security_pct_pct]') AND parent_object_id = OBJECT_ID(N'[costing].[salary_components]'))
ALTER TABLE [costing].[salary_components]  WITH CHECK ADD  CONSTRAINT [CK_salary_components_social_security_pct_pct] CHECK  (([social_security_pct] IS NULL OR [social_security_pct]>=(0) AND [social_security_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[costing].[CK_salary_components_social_security_pct_pct]') AND parent_object_id = OBJECT_ID(N'[costing].[salary_components]'))
ALTER TABLE [costing].[salary_components] CHECK CONSTRAINT [CK_salary_components_social_security_pct_pct]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[costing].[tr_salary_components_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_salary_components_audit] ON [costing].[salary_components]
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
        VALUES (''salary_components'', ''costing'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [costing].[salary_components] ENABLE TRIGGER [tr_salary_components_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[costing].[TR_salary_components_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [costing].[TR_salary_components_modified_at] ON [costing].[salary_components] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [costing].[salary_components] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [costing].[salary_components] ENABLE TRIGGER [TR_salary_components_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[costing].[trg_audit_costing_salary_components]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_costing_salary_components] ON [costing].[salary_components]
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
                ''costing.salary_components'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [costing].[salary_components] ENABLE TRIGGER [trg_audit_costing_salary_components]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[staff_cost_items]') AND type in (N'U'))
BEGIN
CREATE TABLE [costing].[staff_cost_items](
	[id] [uniqueidentifier] NOT NULL,
	[staff_id] [uniqueidentifier] NOT NULL,
	[cost_category] [varchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[annual_cost_eur] [decimal](12, 2) NOT NULL,
	[fiscal_year] [int] NOT NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
 CONSTRAINT [PK_staff_cost_items] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF_staff_cost_items_id]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[staff_cost_items] ADD  CONSTRAINT [DF_staff_cost_items_id]  DEFAULT (newid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF_staff_cost_items_is_active]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[staff_cost_items] ADD  CONSTRAINT [DF_staff_cost_items_is_active]  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[costing].[DF_staff_cost_items_created_at]') AND type = 'D')
BEGIN
ALTER TABLE [costing].[staff_cost_items] ADD  CONSTRAINT [DF_staff_cost_items_created_at]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[costing].[FK_staff_cost_items_staff]') AND parent_object_id = OBJECT_ID(N'[costing].[staff_cost_items]'))
ALTER TABLE [costing].[staff_cost_items]  WITH CHECK ADD  CONSTRAINT [FK_staff_cost_items_staff] FOREIGN KEY([staff_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[costing].[FK_staff_cost_items_staff]') AND parent_object_id = OBJECT_ID(N'[costing].[staff_cost_items]'))
ALTER TABLE [costing].[staff_cost_items] CHECK CONSTRAINT [FK_staff_cost_items_staff]
GO

-- ##### VISTAS (13) — IF NOT EXISTS #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[costing].[v_budget_reconciliation]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW costing.v_budget_reconciliation AS
SELECT
    d.id AS die_id, d.die_number, d.company_id,
    db.total_eur AS budget_total,
    db.machining_cost_eur AS budget_machining,
    db.material_cost_eur AS budget_material,
    db.subcontract_total_eur AS budget_subcontract,
    tco.machining_eur AS actual_machining,
    tco.subcontract_eur AS actual_subcontract,
    tco.tco_total_eur AS actual_total,
    ISNULL(tco.machining_eur, 0) - ISNULL(db.machining_cost_eur, 0) AS dev_machining_eur,
    ISNULL(tco.subcontract_eur, 0) - ISNULL(db.subcontract_total_eur, 0) AS dev_subcontract_eur,
    ISNULL(tco.tco_total_eur, 0) - ISNULL(db.total_eur, 0) AS dev_total_eur,
    CASE WHEN ISNULL(db.total_eur, 0) > 0
        THEN ROUND((ISNULL(tco.tco_total_eur, 0) - db.total_eur) / db.total_eur * 100, 2)
        ELSE NULL END AS dev_total_pct,
    CASE
        WHEN ISNULL(db.total_eur, 0) = 0 THEN ''no_budget''
        WHEN ISNULL(tco.tco_total_eur, 0) <= db.total_eur THEN ''green''
        WHEN ISNULL(tco.tco_total_eur, 0) <= db.total_eur * 1.15 THEN ''yellow''
        WHEN ISNULL(tco.tco_total_eur, 0) <= db.total_eur * 1.30 THEN ''orange''
        ELSE ''red''
    END AS budget_status,
    tco.total_strokes, tco.good_parts, tco.cost_per_stroke_eur, tco.cost_per_good_part_eur
FROM engineering.dies d
LEFT JOIN engineering.die_budgets db ON db.die_id = d.id
LEFT JOIN costing.v_die_tco tco ON tco.die_id = d.id;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[costing].[v_costing_summary]'))
EXEC dbo.sp_executesql @statement = N'
-- View 11: costing_summary
CREATE VIEW [costing].[v_costing_summary] AS
SELECT 
    1 as month_id, 1 as cost_center_id,
    0 as total_material_cost,
    0 as total_labor_cost
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[costing].[v_die_tco]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW costing.v_die_tco AS
WITH machining_costs AS (
    SELECT wo.die_id,
        SUM(ISNULL(woo.actual_minutes, 0)) / 60.0 AS internal_hours,
        SUM(ISNULL(woo.labor_cost_eur, 0) + ISNULL(woo.machine_cost_eur, 0) + ISNULL(woo.external_cost_eur, 0)) AS internal_machining_eur
    FROM maintenance.work_orders wo
    JOIN maintenance.work_order_operations woo ON woo.work_order_id = wo.id
    WHERE wo.die_id IS NOT NULL AND wo.status != ''cancelled''
    GROUP BY wo.die_id
),
spare_costs AS (
    SELECT cl.die_id, COUNT(DISTINCT cl.id) AS spare_changes, COUNT(*) AS spare_events
    FROM maintenance.component_lifecycle_log cl
    WHERE cl.die_id IS NOT NULL AND cl.event_type IN (''replaced'',''installed'')
    GROUP BY cl.die_id
),
sharpen_costs AS (
    SELECT cl.die_id, COUNT(*) AS sharpen_count
    FROM maintenance.component_lifecycle_log cl
    WHERE cl.die_id IS NOT NULL AND cl.event_type = ''ground''
    GROUP BY cl.die_id
),
subcontract_agg AS (
    SELECT wo.die_id, SUM(ISNULL(st.actual_cost_eur, st.quoted_cost_eur)) AS subcontract_eur
    FROM maintenance.subcontract_tracking st
    JOIN maintenance.work_order_operations woo ON woo.id = st.phase_id
    JOIN maintenance.work_orders wo ON wo.id = woo.work_order_id
    WHERE wo.die_id IS NOT NULL AND st.status != ''cancelled''
    GROUP BY wo.die_id
),
downtime_costs AS (
    SELECT os.die_id,
        SUM(ISNULL(os.downtime_minutes, 0)) AS downtime_minutes,
        SUM(ISNULL(os.downtime_minutes, 0)) / 60.0 AS downtime_hours
    FROM telemetry.oee_shifts os
    WHERE os.die_id IS NOT NULL AND os.downtime_minutes > 0
    GROUP BY os.die_id
),
production_stats AS (
    SELECT os.die_id,
        SUM(ISNULL(os.total_strokes, 0)) AS total_strokes,
        SUM(ISNULL(os.good_parts, 0)) AS good_parts,
        SUM(ISNULL(os.scrap_parts, 0)) AS scrap_parts,
        MIN(os.shift_date) AS first_production,
        MAX(os.shift_date) AS last_production
    FROM telemetry.oee_shifts os WHERE os.die_id IS NOT NULL GROUP BY os.die_id
)
SELECT
    d.id AS die_id, d.die_number, d.company_id,
    ISNULL(db.total_eur, 0) AS budget_eur,
    ISNULL(mc.internal_hours, 0) AS internal_hours,
    ISNULL(mc.internal_machining_eur, 0) AS machining_eur,
    ISNULL(sc.spare_changes, 0) AS spare_changes,
    ISNULL(sc.spare_events, 0) AS spare_events,
    ISNULL(sh.sharpen_count, 0) AS sharpen_count,
    ISNULL(sub.subcontract_eur, 0) AS subcontract_eur,
    ISNULL(dt.downtime_minutes, 0) AS downtime_minutes,
    ISNULL(dt.downtime_hours, 0) * ISNULL(hr.calculated_hourly_rate_eur, 45) AS downtime_cost_eur,
    ISNULL(mc.internal_machining_eur, 0) + ISNULL(sub.subcontract_eur, 0)
    + ISNULL(dt.downtime_hours, 0) * ISNULL(hr.calculated_hourly_rate_eur, 45)
    AS tco_total_eur,
    ISNULL(ps.total_strokes, 0) AS total_strokes,
    ISNULL(ps.good_parts, 0) AS good_parts,
    ISNULL(ps.scrap_parts, 0) AS scrap_parts,
    ps.first_production, ps.last_production,
    CASE WHEN ISNULL(ps.total_strokes, 0) > 0
        THEN (ISNULL(mc.internal_machining_eur, 0) + ISNULL(sub.subcontract_eur, 0)
              + ISNULL(dt.downtime_hours, 0) * ISNULL(hr.calculated_hourly_rate_eur, 45)) / ps.total_strokes
        ELSE NULL END AS cost_per_stroke_eur,
    CASE WHEN ISNULL(ps.good_parts, 0) > 0
        THEN (ISNULL(mc.internal_machining_eur, 0) + ISNULL(sub.subcontract_eur, 0)
              + ISNULL(dt.downtime_hours, 0) * ISNULL(hr.calculated_hourly_rate_eur, 45)) / ps.good_parts
        ELSE NULL END AS cost_per_good_part_eur,
    CASE WHEN ISNULL(db.total_eur, 0) > 0
        THEN ROUND(((ISNULL(mc.internal_machining_eur, 0) + ISNULL(sub.subcontract_eur, 0)
              + ISNULL(dt.downtime_hours, 0) * ISNULL(hr.calculated_hourly_rate_eur, 45)) - db.total_eur) / db.total_eur * 100, 2)
        ELSE NULL END AS budget_deviation_pct,
    d.current_strokes AS wear_total_hits,
    d.strokes_since_sharpen AS wear_strokes_since_sharpen,
    d.status AS die_status
FROM engineering.dies d
LEFT JOIN engineering.die_budgets db ON db.die_id = d.id
LEFT JOIN machining_costs mc ON mc.die_id = d.id
LEFT JOIN spare_costs sc ON sc.die_id = d.id
LEFT JOIN sharpen_costs sh ON sh.die_id = d.id
LEFT JOIN subcontract_agg sub ON sub.die_id = d.id
LEFT JOIN downtime_costs dt ON dt.die_id = d.id
LEFT JOIN production_stats ps ON ps.die_id = d.id
OUTER APPLY (
    SELECT TOP 1 calculated_hourly_rate_eur FROM costing.v_hourly_rate_calculation WHERE company_id = d.company_id
) hr;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[costing].[v_die_total_cost]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW costing.v_die_total_cost
AS
SELECT
    d.id                AS die_id,
    d.die_number,
    d.company_id,

    -- ISOs internas: labor + material
    ISNULL(iso_agg.total_labor_cost, 0)     AS internal_labor_cost_eur,
    ISNULL(iso_agg.total_material_cost, 0)  AS internal_material_cost_eur,
    ISNULL(iso_agg.total_iso_cost, 0)       AS internal_total_cost_eur,
    ISNULL(iso_agg.total_hours, 0)          AS internal_hours,

    -- Proyectos externos
    ISNULL(ext_agg.external_cost_eur, 0)    AS external_cost_eur,

    -- Componentes normalizados (BOM * precio)
    ISNULL(bom_agg.normalized_cost_eur, 0)  AS normalized_components_eur,

    -- NCRs asociadas
    ISNULL(ncr_agg.ncr_count, 0)            AS ncr_count,

    -- COSTE TOTAL TROQUEL
    ISNULL(iso_agg.total_iso_cost, 0)
    + ISNULL(ext_agg.external_cost_eur, 0)
    + ISNULL(bom_agg.normalized_cost_eur, 0)
        AS die_total_cost_eur

FROM engineering.dies d

LEFT JOIN (
    SELECT
        iso.related_entity_id,
        SUM(iso.actual_hours * iso.chr_rate)  AS total_labor_cost,
        SUM(iso.material_cost)                AS total_material_cost,
        SUM(iso.total_cost)                   AS total_iso_cost,
        SUM(iso.actual_hours)                 AS total_hours
    FROM nexus.internal_service_orders iso
    WHERE iso.related_entity_type = ''die''
      AND iso.is_active = 1
    GROUP BY iso.related_entity_id
) iso_agg ON iso_agg.related_entity_id = d.id

LEFT JOIN (
    SELECT
        ep.die_id,
        SUM(epc.actual_eur) AS external_cost_eur
    FROM engineering.external_projects ep
    JOIN engineering.external_project_costs epc ON epc.project_id = ep.id AND epc.is_active = 1
    WHERE ep.is_active = 1
    GROUP BY ep.die_id
) ext_agg ON ext_agg.die_id = d.id

LEFT JOIN (
    SELECT
        bom.die_id,
        SUM(ISNULL(cs_best.best_price_eur, 0) * bom.quantity_required) AS normalized_cost_eur
    FROM engineering.die_bom bom
    LEFT JOIN (
        SELECT cs.normalized_component_id,
               MIN(cs.last_price_eur) AS best_price_eur
        FROM master.component_suppliers cs
        WHERE cs.is_active = 1 AND cs.last_price_eur > 0
        GROUP BY cs.normalized_component_id
    ) cs_best ON cs_best.normalized_component_id = bom.component_def_id
    WHERE bom.is_active = 1
    GROUP BY bom.die_id
) bom_agg ON bom_agg.die_id = d.id

LEFT JOIN (
    SELECT
        ncr.die_id,
        COUNT(*) AS ncr_count
    FROM quality.non_conformances ncr
    WHERE ncr.die_id IS NOT NULL
    GROUP BY ncr.die_id
) ncr_agg ON ncr_agg.die_id = d.id

WHERE d.is_active = 1;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[costing].[v_gct_company_hourly_rate]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW costing.v_gct_company_hourly_rate AS
SELECT
    dhr.company_id,
    dhr.company_name,
    dhr.fiscal_year,
    COUNT(DISTINCT dhr.department_id)          AS department_count,
    SUM(dhr.direct_staff_cost_eur)             AS total_direct_staff_cost_eur,
    SUM(dhr.indirect_staff_cost_eur)           AS total_indirect_staff_cost_eur,
    SUM(dhr.depreciation_eur)                  AS total_depreciation_eur,
    SUM(dhr.direct_expenses_eur)               AS total_direct_expenses_eur,
    SUM(dhr.prorated_indirect_expenses_eur)    AS total_indirect_expenses_eur,
    SUM(dhr.profit_target_eur)                 AS total_profit_target_eur,
    SUM(dhr.billable_hours)                    AS total_billable_hours,
    SUM(dhr.total_cost_eur)                    AS total_cost_eur,
    -- Media ponderada por horas facturables
    CAST(
        SUM(dhr.total_cost_eur)
        / NULLIF(SUM(dhr.billable_hours), 0)
    AS DECIMAL(10,4))                          AS hourly_rate_eur
FROM costing.v_gct_department_hourly_rate dhr
GROUP BY dhr.company_id, dhr.company_name, dhr.fiscal_year;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[costing].[v_gct_department_hourly_rate]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW costing.v_gct_department_hourly_rate AS
WITH staff_agg AS (
    SELECT
        s.department_id,
        s.company_id,
        s.fiscal_year,
        SUM(CASE WHEN s.is_direct = 1 THEN s.total_cost_eur ELSE 0 END) AS direct_staff_cost_eur,
        SUM(CASE WHEN s.is_direct = 0 THEN s.total_cost_eur ELSE 0 END) AS indirect_staff_cost_eur,
        SUM(CASE WHEN s.is_direct = 1 THEN s.annual_gross_salary_eur ELSE 0 END) AS direct_salaries_eur,
        SUM(CASE WHEN s.is_direct = 1 THEN s.social_security_eur ELSE 0 END) AS direct_ss_eur,
        SUM(CASE WHEN s.is_direct = 0 THEN s.annual_gross_salary_eur ELSE 0 END) AS indirect_salaries_eur,
        SUM(CASE WHEN s.is_direct = 0 THEN s.social_security_eur ELSE 0 END) AS indirect_ss_eur
    FROM costing.gct_staff_costs s
    WHERE s.is_active = 1
    GROUP BY s.department_id, s.company_id, s.fiscal_year
),
asset_agg AS (
    SELECT
        a.department_id,
        a.company_id,
        SUM(a.annual_depreciation_eur) AS depreciation_eur,
        COUNT(*) AS asset_count
    FROM costing.gct_assets a
    WHERE a.is_active = 1
    GROUP BY a.department_id, a.company_id
),
-- Gastos directos del departamento
direct_exp AS (
    SELECT
        e.department_id,
        e.company_id,
        e.fiscal_year,
        SUM(e.annual_amount_eur) AS direct_expenses_eur
    FROM costing.gct_expenses e
    WHERE e.is_active = 1 AND e.is_direct = 1 AND e.department_id IS NOT NULL
    GROUP BY e.department_id, e.company_id, e.fiscal_year
),
-- Gastos indirectos de empresa (department_id IS NULL) â€” se prorratean entre departamentos
indirect_exp AS (
    SELECT
        e.company_id,
        e.fiscal_year,
        SUM(e.annual_amount_eur) AS total_indirect_expenses_eur
    FROM costing.gct_expenses e
    WHERE e.is_active = 1 AND e.is_direct = 0 AND e.department_id IS NULL
    GROUP BY e.company_id, e.fiscal_year
),
-- Contar departamentos productivos por empresa para prorrateo
dept_count AS (
    SELECT
        c.company_id,
        c.fiscal_year,
        COUNT(DISTINCT c.department_id) AS num_departments
    FROM costing.gct_config c
    WHERE c.is_active = 1 AND c.department_id IS NOT NULL
    GROUP BY c.company_id, c.fiscal_year
)
SELECT
    cfg.id AS config_id,
    cfg.department_id,
    d.code AS department_code,
    d.name AS department_name,
    cfg.company_id,
    co.name AS company_name,
    cfg.fiscal_year,
    cfg.working_days,
    cfg.hours_per_day,
    cfg.efficiency_factor,
    cfg.direct_staff_count,
    cfg.indirect_staff_count,
    cfg.profit_target_eur,

    -- Salarios
    ISNULL(sa.direct_staff_cost_eur, 0)      AS direct_staff_cost_eur,
    ISNULL(sa.direct_salaries_eur, 0)        AS direct_salaries_eur,
    ISNULL(sa.direct_ss_eur, 0)              AS direct_ss_eur,
    ISNULL(sa.indirect_staff_cost_eur, 0)    AS indirect_staff_cost_eur,

    -- Amortizacion
    ISNULL(aa.depreciation_eur, 0)           AS depreciation_eur,
    ISNULL(aa.asset_count, 0)                AS asset_count,

    -- Gastos directos
    ISNULL(de.direct_expenses_eur, 0)        AS direct_expenses_eur,

    -- Gastos indirectos prorrateados
    CAST(ISNULL(ie.total_indirect_expenses_eur, 0)
         / NULLIF(ISNULL(dc.num_departments, 1), 0) AS DECIMAL(12,2))
                                              AS prorated_indirect_expenses_eur,

    -- Horas reales facturables
    CAST(cfg.direct_staff_count * cfg.working_days * cfg.hours_per_day * cfg.efficiency_factor
         AS DECIMAL(12,2))                    AS billable_hours,

    -- Total coste estructura
    CAST(
        ISNULL(sa.direct_staff_cost_eur, 0)
        + ISNULL(aa.depreciation_eur, 0)
        + ISNULL(de.direct_expenses_eur, 0)
        + ISNULL(sa.indirect_staff_cost_eur, 0)
        + (ISNULL(ie.total_indirect_expenses_eur, 0) / NULLIF(ISNULL(dc.num_departments, 1), 0))
        + cfg.profit_target_eur
    AS DECIMAL(14,2))                         AS total_cost_eur,

    -- PRECIO HORA DEPARTAMENTO
    CAST(
        (
            ISNULL(sa.direct_staff_cost_eur, 0)
            + ISNULL(aa.depreciation_eur, 0)
            + ISNULL(de.direct_expenses_eur, 0)
            + ISNULL(sa.indirect_staff_cost_eur, 0)
            + (ISNULL(ie.total_indirect_expenses_eur, 0) / NULLIF(ISNULL(dc.num_departments, 1), 0))
            + cfg.profit_target_eur
        )
        / NULLIF(cfg.direct_staff_count * cfg.working_days * cfg.hours_per_day * cfg.efficiency_factor, 0)
    AS DECIMAL(10,4))                         AS hourly_rate_eur

FROM costing.gct_config cfg
    INNER JOIN box00_adn.departments d ON cfg.department_id = d.id
    INNER JOIN box00_adn.companies co ON cfg.company_id = co.id
    LEFT JOIN staff_agg sa ON sa.department_id = cfg.department_id
                           AND sa.company_id = cfg.company_id
                           AND sa.fiscal_year = cfg.fiscal_year
    LEFT JOIN asset_agg aa ON aa.department_id = cfg.department_id
                           AND aa.company_id = cfg.company_id
    LEFT JOIN direct_exp de ON de.department_id = cfg.department_id
                            AND de.company_id = cfg.company_id
                            AND de.fiscal_year = cfg.fiscal_year
    LEFT JOIN indirect_exp ie ON ie.company_id = cfg.company_id
                              AND ie.fiscal_year = cfg.fiscal_year
    LEFT JOIN dept_count dc ON dc.company_id = cfg.company_id
                            AND dc.fiscal_year = cfg.fiscal_year
WHERE cfg.is_active = 1 AND cfg.department_id IS NOT NULL;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[costing].[v_gct_group_hourly_rate]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW costing.v_gct_group_hourly_rate AS
SELECT
    chr.fiscal_year,
    COUNT(DISTINCT chr.company_id)             AS company_count,
    SUM(chr.department_count)                  AS total_department_count,
    SUM(chr.total_direct_staff_cost_eur)       AS group_direct_staff_cost_eur,
    SUM(chr.total_indirect_staff_cost_eur)     AS group_indirect_staff_cost_eur,
    SUM(chr.total_depreciation_eur)            AS group_depreciation_eur,
    SUM(chr.total_direct_expenses_eur)         AS group_direct_expenses_eur,
    SUM(chr.total_indirect_expenses_eur)       AS group_indirect_expenses_eur,
    SUM(chr.total_profit_target_eur)           AS group_profit_target_eur,
    SUM(chr.total_billable_hours)              AS group_billable_hours,
    SUM(chr.total_cost_eur)                    AS group_total_cost_eur,
    -- Media ponderada por horas facturables del grupo
    CAST(
        SUM(chr.total_cost_eur)
        / NULLIF(SUM(chr.total_billable_hours), 0)
    AS DECIMAL(10,4))                          AS hourly_rate_eur
FROM costing.v_gct_company_hourly_rate chr
GROUP BY chr.fiscal_year;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[costing].[v_hourly_rate_calculation]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW costing.v_hourly_rate_calculation
AS
SELECT
    hrc.company_id,
    hrc.fiscal_year,
    hrc.working_days,
    hrc.hours_per_day,
    hrc.efficiency_factor,
    hrc.total_direct_staff,
    hrc.total_indirect_staff,
    hrc.target_profit_eur,

    -- Horas reales disponibles al aÃ±o
    CAST(hrc.working_days * hrc.hours_per_day * hrc.efficiency_factor * hrc.total_direct_staff AS DECIMAL(12,2))
        AS total_effective_hours,

    -- Salarios directos
    ISNULL(sal_d.total_direct_salary_eur, 0)   AS total_direct_salary_eur,
    ISNULL(sal_d.total_direct_ss_eur, 0)       AS total_direct_ss_eur,

    -- Salarios indirectos
    ISNULL(sal_i.total_indirect_salary_eur, 0) AS total_indirect_salary_eur,
    ISNULL(sal_i.total_indirect_ss_eur, 0)     AS total_indirect_ss_eur,

    -- Gastos generales
    ISNULL(exp.total_expenses_eur, 0)          AS total_expenses_eur,

    -- COSTE TOTAL = salarios + SS + gastos + beneficio
    ISNULL(sal_d.total_direct_salary_eur, 0) + ISNULL(sal_d.total_direct_ss_eur, 0)
    + ISNULL(sal_i.total_indirect_salary_eur, 0) + ISNULL(sal_i.total_indirect_ss_eur, 0)
    + ISNULL(exp.total_expenses_eur, 0)
    + hrc.target_profit_eur
        AS total_cost_eur,

    -- PRECIO HORA TALLER
    CASE
        WHEN (hrc.working_days * hrc.hours_per_day * hrc.efficiency_factor * hrc.total_direct_staff) > 0
        THEN CAST((
            ISNULL(sal_d.total_direct_salary_eur, 0) + ISNULL(sal_d.total_direct_ss_eur, 0)
            + ISNULL(sal_i.total_indirect_salary_eur, 0) + ISNULL(sal_i.total_indirect_ss_eur, 0)
            + ISNULL(exp.total_expenses_eur, 0)
            + hrc.target_profit_eur
        ) / (hrc.working_days * hrc.hours_per_day * hrc.efficiency_factor * hrc.total_direct_staff) AS DECIMAL(10,4))
        ELSE 0
    END AS calculated_hourly_rate_eur

FROM costing.hourly_rate_config hrc

LEFT JOIN (
    SELECT fiscal_year,
           SUM(base_salary_eur)         AS total_direct_salary_eur,
           SUM(social_security_eur)     AS total_direct_ss_eur
    FROM costing.salary_components
    WHERE is_direct_labor = 1 AND is_active = 1
    GROUP BY fiscal_year
) sal_d ON sal_d.fiscal_year = hrc.fiscal_year

LEFT JOIN (
    SELECT fiscal_year,
           SUM(base_salary_eur)         AS total_indirect_salary_eur,
           SUM(social_security_eur)     AS total_indirect_ss_eur
    FROM costing.salary_components
    WHERE is_direct_labor = 0 AND is_active = 1
    GROUP BY fiscal_year
) sal_i ON sal_i.fiscal_year = hrc.fiscal_year

LEFT JOIN (
    SELECT ae.fiscal_year,
           SUM(ae.amount_eur) AS total_expenses_eur
    FROM costing.annual_expenses ae
    WHERE ae.is_active = 1
    GROUP BY ae.fiscal_year
) exp ON exp.fiscal_year = hrc.fiscal_year

WHERE hrc.is_active = 1;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[costing].[v_machining_estimate_by_phase]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW costing.v_machining_estimate_by_phase AS
SELECT
    mpe.die_id,
    d.die_number,
    mpe.component_def_id,
    dc.position_code AS component_position,
    dc.component_category,
    mpe.phase_type_code,
    mpe.phase_name,
    mpe.phase_sequence,
    mpe.machine_category,
    mpe.est_setup_min,
    mpe.est_machining_min,
    mpe.est_total_min,
    mpe.machine_rate_eur_hr,
    mpe.est_cost_eur,
    mpe.confidence_level,
    mpe.estimation_method,
    mpe.created_at
FROM engineering.machining_phase_estimates mpe
JOIN engineering.dies d ON d.id = mpe.die_id
LEFT JOIN engineering.die_components dc ON dc.id = mpe.component_def_id
WHERE mpe.is_active = 1
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[costing].[v_machining_time_estimate]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW costing.v_machining_time_estimate AS
SELECT
    pa.id AS part_analysis_id,
    pa.die_id,
    d.die_number,
    pa.component_def_id,
    dc.position_code,
    dc.component_category,
    pa.material_grade,
    pa.hardness_spec,
    pa.surface_treatment,
    pa.bbox_x_mm, pa.bbox_y_mm, pa.bbox_z_mm,
    pa.raw_volume_cm3,
    pa.finished_volume_cm3,
    pa.material_to_remove_cm3,
    pa.total_surface_area_cm2,
    pa.grinding_area_cm2,
    pa.wire_cut_perimeter_mm,
    pa.wire_cut_thickness_mm,
    pa.num_holes, pa.num_pockets, pa.num_slots, pa.num_bosses, pa.num_complex_features,
    pa.source_type,
    pa.analyzed_at,
    -- Estimacion desbaste (min/cm3)
    ISNULL(mrf_d.setup_time_minutes, 0) +
        ISNULL(pa.material_to_remove_cm3 * mrf_d.rate_per_unit, 0) AS est_desbaste_min,
    -- Estimacion acabado (min/cm2)
    ISNULL(mrf_a.setup_time_minutes, 0) +
        ISNULL(pa.total_surface_area_cm2 * mrf_a.rate_per_unit, 0) AS est_acabado_min,
    -- Estimacion EDM hilo (si hay wire_cut)
    CASE WHEN pa.wire_cut_perimeter_mm > 0 THEN
        ISNULL(mrf_w.setup_time_minutes, 0) +
        (pa.wire_cut_perimeter_mm * ISNULL(pa.wire_cut_thickness_mm, pa.bbox_z_mm) / 100.0) * ISNULL(mrf_w.rate_per_unit, 0)
    ELSE 0 END AS est_edm_hilo_min,
    -- Estimacion rectificado (min/cm2)
    ISNULL(mrf_r.setup_time_minutes, 0) +
        ISNULL(pa.grinding_area_cm2 * mrf_r.rate_per_unit, 0) AS est_rectificado_min,
    -- TOTAL estimado (minutos)
    ISNULL(mrf_d.setup_time_minutes, 0) + ISNULL(pa.material_to_remove_cm3 * mrf_d.rate_per_unit, 0) +
    ISNULL(mrf_a.setup_time_minutes, 0) + ISNULL(pa.total_surface_area_cm2 * mrf_a.rate_per_unit, 0) +
    CASE WHEN pa.wire_cut_perimeter_mm > 0 THEN
        ISNULL(mrf_w.setup_time_minutes, 0) +
        (pa.wire_cut_perimeter_mm * ISNULL(pa.wire_cut_thickness_mm, pa.bbox_z_mm) / 100.0) * ISNULL(mrf_w.rate_per_unit, 0)
    ELSE 0 END +
    ISNULL(mrf_r.setup_time_minutes, 0) + ISNULL(pa.grinding_area_cm2 * mrf_r.rate_per_unit, 0)
    AS est_total_min
FROM engineering.part_analysis pa
JOIN engineering.die_components dc ON dc.id = pa.component_def_id
JOIN engineering.dies d ON d.id = pa.die_id
-- Rate factors: desbaste
LEFT JOIN costing.machining_rate_factors mrf_d ON mrf_d.operation_type = ''desbaste''
    AND mrf_d.material_group = ''acero_herramienta'' AND mrf_d.machine_type = ''cnc_3ejes'' AND mrf_d.is_active = 1
-- Rate factors: acabado
LEFT JOIN costing.machining_rate_factors mrf_a ON mrf_a.operation_type = ''acabado''
    AND mrf_a.material_group = ''acero_herramienta'' AND mrf_a.machine_type = ''cnc_3ejes'' AND mrf_a.is_active = 1
-- Rate factors: EDM hilo
LEFT JOIN costing.machining_rate_factors mrf_w ON mrf_w.operation_type = ''edm_hilo''
    AND mrf_w.material_group = ''acero_herramienta'' AND mrf_w.machine_type = ''edm_hilo'' AND mrf_w.is_active = 1
-- Rate factors: rectificado
LEFT JOIN costing.machining_rate_factors mrf_r ON mrf_r.operation_type = ''rectificado''
    AND mrf_r.material_group = ''acero_herramienta'' AND mrf_r.machine_type = ''rectificadora'' AND mrf_r.is_active = 1
WHERE pa.is_active = 1;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[costing].[v_phase_cost_chr_dinamico]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW costing.v_phase_cost_chr_dinamico AS
SELECT
    p.id AS phase_id,
    p.of_component_id,
    pt.name AS phase_type,
    p.operator_id,
    s.first_name + '' '' + s.last_name AS operator_name,
    chr.group_code,
    chr.chr_real_eur_h,
    p.actual_minutes,
    -- Coste laboral con CHR dinamico
    CASE WHEN p.actual_minutes > 0 AND chr.chr_real_eur_h > 0
        THEN CAST(p.actual_minutes / 60.0 * chr.chr_real_eur_h AS DECIMAL(10,2))
        ELSE p.labor_cost_eur
    END AS labor_cost_chr_eur,
    p.labor_cost_eur AS labor_cost_original,
    p.machine_cost_eur,
    p.consumables_cost_eur,
    ISNULL(p.subcontract_cost, 0) AS subcontract_cost,
    -- Total con CHR dinamico
    CASE WHEN p.actual_minutes > 0 AND chr.chr_real_eur_h > 0
        THEN CAST(p.actual_minutes / 60.0 * chr.chr_real_eur_h AS DECIMAL(10,2))
        ELSE ISNULL(p.labor_cost_eur, 0)
    END + ISNULL(p.machine_cost_eur, 0) + ISNULL(p.consumables_cost_eur, 0) + ISNULL(p.subcontract_cost, 0)
        AS total_cost_chr_eur,
    p.total_cost_eur AS total_cost_original,
    p.estimated_cost_eur
FROM maintenance.of_component_phases p
LEFT JOIN master.manufacturing_phase_types pt ON pt.id = p.phase_type_id
LEFT JOIN box00_adn.staff s ON s.id = p.operator_id
LEFT JOIN rrhh.v_chr_dinamico chr ON chr.staff_id = p.operator_id;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[costing].[v_project_profitability]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW costing.v_project_profitability
AS
SELECT
    o.id                    AS order_id,
    o.order_number,
    o.company_id,
    o.customer_id,
    c.customer_name,
    o.die_id,
    d.die_number,
    o.order_value_eur       AS invoiced_eur,

    -- Coste real del troquel
    ISNULL(dtc.die_total_cost_eur, 0)   AS die_cost_eur,

    -- Margen
    o.order_value_eur - ISNULL(dtc.die_total_cost_eur, 0)  AS margin_eur,

    -- Margen %
    CASE
        WHEN o.order_value_eur > 0
        THEN CAST((o.order_value_eur - ISNULL(dtc.die_total_cost_eur, 0)) / o.order_value_eur * 100.0 AS DECIMAL(8,2))
        ELSE 0
    END AS margin_pct

FROM commercial.orders o
LEFT JOIN engineering.customers c ON c.id = o.customer_id
LEFT JOIN engineering.dies d ON d.id = o.die_id
LEFT JOIN costing.v_die_total_cost dtc ON dtc.die_id = o.die_id
WHERE o.is_active = 1;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[costing].[v_staff_hourly_cost]'))
EXEC dbo.sp_executesql @statement = N'CREATE   VIEW costing.v_staff_hourly_cost AS
SELECT s.id AS staff_id, RTRIM(s.first_name + '' '' + s.last_name) AS full_name, s.employee_number, s.company_id,
    ci.fiscal_year, ISNULL(sg.base_salary_annual_eur,0) AS salary_eur,
    CAST(ISNULL(sg.base_salary_annual_eur,0)*0.30 AS decimal(12,2)) AS ss_eur,
    ISNULL(SUM(CASE WHEN ci.cost_category = ''epi'' THEN ci.annual_cost_eur END),0) AS epi_eur,
    ISNULL(SUM(CASE WHEN ci.cost_category = ''training'' THEN ci.annual_cost_eur END),0) AS training_eur,
    ISNULL(SUM(CASE WHEN ci.cost_category = ''it_equipment'' THEN ci.annual_cost_eur END),0) AS it_equipment_eur,
    ISNULL(SUM(CASE WHEN ci.cost_category NOT IN (''epi'',''training'',''it_equipment'') THEN ci.annual_cost_eur END),0) AS other_eur,
    CAST(ISNULL(sg.base_salary_annual_eur,0)*1.30 + ISNULL(SUM(ci.annual_cost_eur),0) AS decimal(12,2)) AS total_annual_cost_eur,
    CAST(1700 AS decimal(10,2)) AS effective_hours,
    CAST((ISNULL(sg.base_salary_annual_eur,0)*1.30 + ISNULL(SUM(ci.annual_cost_eur),0))/1700.0 AS decimal(12,4)) AS hourly_cost_eur
FROM box00_adn.staff s
LEFT JOIN rrhh.salary_groups sg ON sg.id = s.salary_group_id
LEFT JOIN costing.staff_cost_items ci ON ci.staff_id = s.id AND ci.is_active = 1
WHERE s.is_active = 1
GROUP BY s.id, s.first_name, s.last_name, s.employee_number, s.company_id, ci.fiscal_year, sg.base_salary_annual_eur;
' 
GO

-- ##### FUNCIONES (0) — IF NOT EXISTS #####
GO

-- ##### PROCEDIMIENTOS (1) — CREATE OR ALTER #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE OR ALTER PROCEDURE costing.sp_autolearn_rate_factors
    @learning_rate DECIMAL(4,3) = 0.15,
    @min_samples INT = 3,
    @max_adjustment_pct DECIMAL(5,2) = 25.0
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        
    SET NOCOUNT ON;

    DECLARE @adjusted INT = 0;
    DECLARE @engine_start DATETIME2 = SYSUTCDATETIME();
    DECLARE @rf_id UNIQUEIDENTIFIER, @op_type VARCHAR(50), @mat_group VARCHAR(50),
            @mach_type VARCHAR(50), @current_rate DECIMAL(12,4);

    DECLARE rf_cursor CURSOR LOCAL FAST_FORWARD FOR
        SELECT id, operation_type, material_group, machine_type, rate_per_unit
        FROM costing.machining_rate_factors
        WHERE is_active = 1;

    OPEN rf_cursor;
    FETCH NEXT FROM rf_cursor INTO @rf_id, @op_type, @mat_group, @mach_type, @current_rate;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        DECLARE @avg_deviation DECIMAL(10,2), @sample_count INT;

        SELECT
            @avg_deviation = AVG(
                CASE WHEN woo.estimated_minutes > 0
                    THEN ((woo.actual_minutes - woo.estimated_minutes) / woo.estimated_minutes) * 100
                    ELSE 0 END
            ),
            @sample_count = COUNT(*)
        FROM maintenance.work_order_operations woo
        JOIN maintenance.work_orders wo ON wo.id = woo.work_order_id
        WHERE wo.status = 'completed'
            AND woo.actual_minutes IS NOT NULL
            AND woo.estimated_minutes > 0
            AND woo.operation_name = @op_type
            AND wo.completed_at >= DATEADD(MONTH, -3, GETDATE())
            AND NOT EXISTS (
                SELECT 1 FROM costing.rate_factor_feedback rf
                WHERE rf.work_order_id = wo.id AND rf.rate_factor_id = @rf_id
            );

        IF @sample_count >= @min_samples AND ABS(@avg_deviation) > 5.0
        BEGIN
            DECLARE @adj DECIMAL(8,4) = @avg_deviation;
            IF @adj > @max_adjustment_pct SET @adj = @max_adjustment_pct;
            IF @adj < -@max_adjustment_pct SET @adj = -@max_adjustment_pct;

            DECLARE @new_rate DECIMAL(12,4) = @current_rate * (1.0 + (@adj / 100.0) * @learning_rate);

            UPDATE costing.machining_rate_factors
            SET rate_per_unit = @new_rate
            WHERE id = @rf_id;

            INSERT INTO costing.rate_factor_feedback
                (rate_factor_id, work_order_id, operation_type, material_group, machine_type,
                 estimated_minutes, actual_minutes, adjustment_applied, new_rate_per_unit)
            SELECT TOP 1
                @rf_id, wo.id, @op_type, @mat_group, @mach_type,
                woo.estimated_minutes, woo.actual_minutes,
                @adj, @new_rate
            FROM maintenance.work_order_operations woo
            JOIN maintenance.work_orders wo ON wo.id = woo.work_order_id
            WHERE wo.status = 'completed' AND woo.operation_name = @op_type
            ORDER BY wo.completed_at DESC;

            SET @adjusted = @adjusted + 1;
        END

        FETCH NEXT FROM rf_cursor INTO @rf_id, @op_type, @mat_group, @mach_type, @current_rate;
    END

    CLOSE rf_cursor;
    DEALLOCATE rf_cursor;

    INSERT INTO dome_core.engine_execution_log
        (engine_id, execution_ms, output_summary, rows_affected, triggered_by)
    SELECT id, DATEDIFF(MILLISECOND, @engine_start, SYSUTCDATETIME()),
           CONCAT('Adjusted ', @adjusted, ' rate factors (lr=', @learning_rate, ', min_samples=', @min_samples, ')'),
           @adjusted, 'automation'
    FROM dome_core.calculation_engines WHERE engine_code = 'AUTOLEARN_RATES';

    SELECT @adjusted AS factors_adjusted, @sample_count AS last_sample_count;

    END TRY
    BEGIN CATCH
        INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message)
        VALUES ('costing', 'sp_autolearn_rate_factors', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE());
        THROW;
    END CATCH
END
GO

-- ##### POLITICAS RLS (IF NOT EXISTS + EXEC) #####
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_costing_cost_centers')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_costing_cost_centers] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [costing].[cost_centers]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_costing_gct_assets')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_costing_gct_assets] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [costing].[gct_assets]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_costing_gct_config')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_costing_gct_config] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [costing].[gct_config]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_costing_gct_expenses')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_costing_gct_expenses] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [costing].[gct_expenses]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_costing_gct_staff_costs')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_costing_gct_staff_costs] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [costing].[gct_staff_costs]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_costing_hourly_rate_config')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_costing_hourly_rate_config] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [costing].[hourly_rate_config]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_costing_machining_rate_factors')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_costing_machining_rate_factors] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [costing].[machining_rate_factors]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
