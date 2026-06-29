/* ============================================================================
   MODULO: supply  —  archivo canonico (enjambre mitocondrial: 1 .sql por modulo)
   Generado FIELMENTE desde [PaverBD_STAGING] (la BD es la fuente de verdad) via SMO + RLS.
   Idempotente: tablas/vistas/funcs/triggers IF NOT EXISTS; procs CREATE OR ALTER;
   RLS IF NOT EXISTS + EXEC. APLICAR: sqlcmd -S localhost -E -d [PaverBD_STAGING] -I -f 65001 -b -i <archivo>
   Tras re-aplicar: re-baselinear dome_sentry de los procs cambiados.
   Inventario: 5 tablas, 2 vistas, 0 funcs, 0 procs, 3 RLS.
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
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[supply].[coil_fractions]') AND type in (N'U'))
BEGIN
CREATE TABLE [supply].[coil_fractions](
	[id] [uniqueidentifier] NOT NULL,
	[coil_id] [uniqueidentifier] NOT NULL,
	[fraction_number] [smallint] NOT NULL,
	[original_weight_kg] [decimal](10, 2) NOT NULL,
	[current_weight_kg] [decimal](10, 2) NOT NULL,
	[width_mm] [decimal](8, 2) NULL,
	[thickness_mm] [decimal](6, 3) NULL,
	[material_grade] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[location_code] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[status] [varchar](15) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[consumed_by_of_id] [uniqueidentifier] NULL,
	[consumed_at] [datetime2](3) NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[notes] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [pk_coil_fractions] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[supply].[coil_fractions]') AND name = N'idx_FK_coil_fractions_created_by')
CREATE NONCLUSTERED INDEX [idx_FK_coil_fractions_created_by] ON [supply].[coil_fractions]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[supply].[coil_fractions]') AND name = N'idx_FK_supply_coil_fractions_company')
CREATE NONCLUSTERED INDEX [idx_FK_supply_coil_fractions_company] ON [supply].[coil_fractions]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[supply].[coil_fractions]') AND name = N'ix_cf_coil')
CREATE NONCLUSTERED INDEX [ix_cf_coil] ON [supply].[coil_fractions]
(
	[coil_id] ASC,
	[status] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[supply].[DF__coil_fractio__id__6E17FC74]') AND type = 'D')
BEGIN
ALTER TABLE [supply].[coil_fractions] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[supply].[DF__coil_frac__fract__6F0C20AD]') AND type = 'D')
BEGIN
ALTER TABLE [supply].[coil_fractions] ADD  DEFAULT ((1)) FOR [fraction_number]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[supply].[DF__coil_frac__statu__700044E6]') AND type = 'D')
BEGIN
ALTER TABLE [supply].[coil_fractions] ADD  DEFAULT ('available') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[supply].[DF__coil_frac__creat__72DCB191]') AND type = 'D')
BEGIN
ALTER TABLE [supply].[coil_fractions] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[supply].[DF__coil_frac__modif__437A1937]') AND type = 'D')
BEGIN
ALTER TABLE [supply].[coil_fractions] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[supply].[FK_coil_fractions_created_by]') AND parent_object_id = OBJECT_ID(N'[supply].[coil_fractions]'))
ALTER TABLE [supply].[coil_fractions]  WITH CHECK ADD  CONSTRAINT [FK_coil_fractions_created_by] FOREIGN KEY([created_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[supply].[FK_coil_fractions_created_by]') AND parent_object_id = OBJECT_ID(N'[supply].[coil_fractions]'))
ALTER TABLE [supply].[coil_fractions] CHECK CONSTRAINT [FK_coil_fractions_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[supply].[FK_supply_coil_fractions_company]') AND parent_object_id = OBJECT_ID(N'[supply].[coil_fractions]'))
ALTER TABLE [supply].[coil_fractions]  WITH CHECK ADD  CONSTRAINT [FK_supply_coil_fractions_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[supply].[FK_supply_coil_fractions_company]') AND parent_object_id = OBJECT_ID(N'[supply].[coil_fractions]'))
ALTER TABLE [supply].[coil_fractions] CHECK CONSTRAINT [FK_supply_coil_fractions_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[supply].[ck_cf_status]') AND parent_object_id = OBJECT_ID(N'[supply].[coil_fractions]'))
ALTER TABLE [supply].[coil_fractions]  WITH CHECK ADD  CONSTRAINT [ck_cf_status] CHECK  (([status]='quarantine' OR [status]='scrapped' OR [status]='exhausted' OR [status]='in_use' OR [status]='available'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[supply].[ck_cf_status]') AND parent_object_id = OBJECT_ID(N'[supply].[coil_fractions]'))
ALTER TABLE [supply].[coil_fractions] CHECK CONSTRAINT [ck_cf_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[supply].[ck_cf_weight]') AND parent_object_id = OBJECT_ID(N'[supply].[coil_fractions]'))
ALTER TABLE [supply].[coil_fractions]  WITH CHECK ADD  CONSTRAINT [ck_cf_weight] CHECK  (([current_weight_kg]>=(0) AND [current_weight_kg]<=[original_weight_kg]))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[supply].[ck_cf_weight]') AND parent_object_id = OBJECT_ID(N'[supply].[coil_fractions]'))
ALTER TABLE [supply].[coil_fractions] CHECK CONSTRAINT [ck_cf_weight]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[supply].[CK_coil_fractions_fraction_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[supply].[coil_fractions]'))
ALTER TABLE [supply].[coil_fractions]  WITH CHECK ADD  CONSTRAINT [CK_coil_fractions_fraction_number_nonneg] CHECK  (([fraction_number] IS NULL OR [fraction_number]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[supply].[CK_coil_fractions_fraction_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[supply].[coil_fractions]'))
ALTER TABLE [supply].[coil_fractions] CHECK CONSTRAINT [CK_coil_fractions_fraction_number_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[supply].[CK_coil_fractions_original_weight_kg_nonneg]') AND parent_object_id = OBJECT_ID(N'[supply].[coil_fractions]'))
ALTER TABLE [supply].[coil_fractions]  WITH CHECK ADD  CONSTRAINT [CK_coil_fractions_original_weight_kg_nonneg] CHECK  (([original_weight_kg] IS NULL OR [original_weight_kg]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[supply].[CK_coil_fractions_original_weight_kg_nonneg]') AND parent_object_id = OBJECT_ID(N'[supply].[coil_fractions]'))
ALTER TABLE [supply].[coil_fractions] CHECK CONSTRAINT [CK_coil_fractions_original_weight_kg_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[supply].[CK_coil_fractions_thickness_mm_nonneg]') AND parent_object_id = OBJECT_ID(N'[supply].[coil_fractions]'))
ALTER TABLE [supply].[coil_fractions]  WITH CHECK ADD  CONSTRAINT [CK_coil_fractions_thickness_mm_nonneg] CHECK  (([thickness_mm] IS NULL OR [thickness_mm]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[supply].[CK_coil_fractions_thickness_mm_nonneg]') AND parent_object_id = OBJECT_ID(N'[supply].[coil_fractions]'))
ALTER TABLE [supply].[coil_fractions] CHECK CONSTRAINT [CK_coil_fractions_thickness_mm_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[supply].[CK_coil_fractions_width_mm_nonneg]') AND parent_object_id = OBJECT_ID(N'[supply].[coil_fractions]'))
ALTER TABLE [supply].[coil_fractions]  WITH CHECK ADD  CONSTRAINT [CK_coil_fractions_width_mm_nonneg] CHECK  (([width_mm] IS NULL OR [width_mm]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[supply].[CK_coil_fractions_width_mm_nonneg]') AND parent_object_id = OBJECT_ID(N'[supply].[coil_fractions]'))
ALTER TABLE [supply].[coil_fractions] CHECK CONSTRAINT [CK_coil_fractions_width_mm_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[supply].[tr_coil_fractions_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_coil_fractions_audit] ON [supply].[coil_fractions]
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
        VALUES (''coil_fractions'', ''supply'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [supply].[coil_fractions] ENABLE TRIGGER [tr_coil_fractions_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[supply].[TR_coil_fractions_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [supply].[TR_coil_fractions_modified_at] ON [supply].[coil_fractions] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [supply].[coil_fractions] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [supply].[coil_fractions] ENABLE TRIGGER [TR_coil_fractions_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[supply].[trg_audit_supply_coil_fractions]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_supply_coil_fractions] ON [supply].[coil_fractions]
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
                    ''supply.coil_fractions'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [supply].[coil_fractions] ENABLE TRIGGER [trg_audit_supply_coil_fractions]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[supply].[material_criticality]') AND type in (N'U'))
BEGIN
CREATE TABLE [supply].[material_criticality](
	[mc_id] [int] IDENTITY(1,1) NOT NULL,
	[material_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[material_category] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[supply_risk_score] [decimal](5, 2) NOT NULL,
	[business_impact_score] [decimal](5, 2) NOT NULL,
	[quadrant] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[num_suppliers] [int] NULL,
	[safety_stock_days] [int] NULL,
	[annual_spend_eur] [decimal](12, 2) NULL,
	[substitution_possible] [bit] NOT NULL,
	[strategy] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[last_reviewed] [date] NULL,
	[reviewed_by] [int] NULL,
	[created_at] [datetime2](7) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
PRIMARY KEY CLUSTERED 
(
	[mc_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF, DATA_COMPRESSION = PAGE) ON [PRIMARY]
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[supply].[material_criticality]') AND name = N'idx_FK_supply_material_criticality_company')
CREATE NONCLUSTERED INDEX [idx_FK_supply_material_criticality_company] ON [supply].[material_criticality]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[supply].[material_criticality]') AND name = N'IX_mc_quadrant')
CREATE NONCLUSTERED INDEX [IX_mc_quadrant] ON [supply].[material_criticality]
(
	[quadrant] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[supply].[DF__material___quadr__131E989A]') AND type = 'D')
BEGIN
ALTER TABLE [supply].[material_criticality] ADD  DEFAULT ('NON_CRITICAL') FOR [quadrant]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[supply].[DF__material___num_s__1506E10C]') AND type = 'D')
BEGIN
ALTER TABLE [supply].[material_criticality] ADD  DEFAULT ((0)) FOR [num_suppliers]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[supply].[DF__material___subst__15FB0545]') AND type = 'D')
BEGIN
ALTER TABLE [supply].[material_criticality] ADD  DEFAULT ((0)) FOR [substitution_possible]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[supply].[DF__material___creat__7E8E5B5F]') AND type = 'D')
BEGIN
ALTER TABLE [supply].[material_criticality] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[supply].[DF__material___modif__6D1B4D48]') AND type = 'D')
BEGIN
ALTER TABLE [supply].[material_criticality] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[supply].[FK_supply_material_criticality_company]') AND parent_object_id = OBJECT_ID(N'[supply].[material_criticality]'))
ALTER TABLE [supply].[material_criticality]  WITH CHECK ADD  CONSTRAINT [FK_supply_material_criticality_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[supply].[FK_supply_material_criticality_company]') AND parent_object_id = OBJECT_ID(N'[supply].[material_criticality]'))
ALTER TABLE [supply].[material_criticality] CHECK CONSTRAINT [FK_supply_material_criticality_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[supply].[CK__material___busin__122A7461]') AND parent_object_id = OBJECT_ID(N'[supply].[material_criticality]'))
ALTER TABLE [supply].[material_criticality]  WITH CHECK ADD CHECK  (([business_impact_score]>=(0) AND [business_impact_score]<=(100)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[supply].[CK__material___quadr__1412BCD3]') AND parent_object_id = OBJECT_ID(N'[supply].[material_criticality]'))
ALTER TABLE [supply].[material_criticality]  WITH CHECK ADD CHECK  (([quadrant]='STRATEGIC' OR [quadrant]='BOTTLENECK' OR [quadrant]='LEVERAGE' OR [quadrant]='NON_CRITICAL'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[supply].[CK__material___suppl__11365028]') AND parent_object_id = OBJECT_ID(N'[supply].[material_criticality]'))
ALTER TABLE [supply].[material_criticality]  WITH CHECK ADD CHECK  (([supply_risk_score]>=(0) AND [supply_risk_score]<=(100)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[supply].[CK_material_criticality_annual_spend_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[supply].[material_criticality]'))
ALTER TABLE [supply].[material_criticality]  WITH CHECK ADD  CONSTRAINT [CK_material_criticality_annual_spend_eur_nonneg] CHECK  (([annual_spend_eur] IS NULL OR [annual_spend_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[supply].[CK_material_criticality_annual_spend_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[supply].[material_criticality]'))
ALTER TABLE [supply].[material_criticality] CHECK CONSTRAINT [CK_material_criticality_annual_spend_eur_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[supply].[CK_material_criticality_safety_stock_days_nonneg]') AND parent_object_id = OBJECT_ID(N'[supply].[material_criticality]'))
ALTER TABLE [supply].[material_criticality]  WITH CHECK ADD  CONSTRAINT [CK_material_criticality_safety_stock_days_nonneg] CHECK  (([safety_stock_days] IS NULL OR [safety_stock_days]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[supply].[CK_material_criticality_safety_stock_days_nonneg]') AND parent_object_id = OBJECT_ID(N'[supply].[material_criticality]'))
ALTER TABLE [supply].[material_criticality] CHECK CONSTRAINT [CK_material_criticality_safety_stock_days_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[supply].[tr_material_criticality_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_material_criticality_audit] ON [supply].[material_criticality]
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
        VALUES (''material_criticality'', ''supply'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [supply].[material_criticality] ENABLE TRIGGER [tr_material_criticality_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[supply].[TR_material_criticality_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [supply].[TR_material_criticality_modified_at] ON [supply].[material_criticality] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [supply].[material_criticality] t
        INNER JOIN inserted i ON i.[mc_id] = t.[mc_id];
    END
END' 
GO
ALTER TABLE [supply].[material_criticality] ENABLE TRIGGER [TR_material_criticality_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[supply].[trg_audit_supply_material_criticality]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_supply_material_criticality] ON [supply].[material_criticality]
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
                    ''supply.material_criticality'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [supply].[material_criticality] ENABLE TRIGGER [trg_audit_supply_material_criticality]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[supply].[supplier_materials]') AND type in (N'U'))
BEGIN
CREATE TABLE [supply].[supplier_materials](
	[sm_id] [int] IDENTITY(1,1) NOT NULL,
	[material_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[material_code] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[material_category] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[unit_price] [decimal](12, 4) NULL,
	[currency] [nvarchar](3) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[moq] [int] NULL,
	[lead_time_days] [int] NULL,
	[alternative_priority] [tinyint] NULL,
	[criticality] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[last_price_date] [date] NULL,
	[price_trend] [nvarchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[master_supplier_id] [uniqueidentifier] NULL,
	[master_alt_supplier_id] [uniqueidentifier] NULL,
	[modified_at] [datetime2](7) NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[supplier_id] [uniqueidentifier] NULL,
	[alternative_supplier_id] [uniqueidentifier] NULL,
PRIMARY KEY CLUSTERED 
(
	[sm_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF, DATA_COMPRESSION = ROW) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[supply].[supplier_materials]') AND name = N'IX_sm_criticality')
CREATE NONCLUSTERED INDEX [IX_sm_criticality] ON [supply].[supplier_materials]
(
	[criticality] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[supply].[supplier_materials]') AND name = N'IX_sm_material')
CREATE NONCLUSTERED INDEX [IX_sm_material] ON [supply].[supplier_materials]
(
	[material_name] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[supply].[supplier_materials]') AND name = N'IX_supplier_materials_alternative_supplier_id_fk')
CREATE NONCLUSTERED INDEX [IX_supplier_materials_alternative_supplier_id_fk] ON [supply].[supplier_materials]
(
	[alternative_supplier_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[supply].[supplier_materials]') AND name = N'IX_supplier_materials_master_alt_supplier_id')
CREATE NONCLUSTERED INDEX [IX_supplier_materials_master_alt_supplier_id] ON [supply].[supplier_materials]
(
	[master_alt_supplier_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[supply].[supplier_materials]') AND name = N'IX_supplier_materials_master_supplier_id')
CREATE NONCLUSTERED INDEX [IX_supplier_materials_master_supplier_id] ON [supply].[supplier_materials]
(
	[master_supplier_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[supply].[supplier_materials]') AND name = N'IX_supplier_materials_supplier_id_fk')
CREATE NONCLUSTERED INDEX [IX_supplier_materials_supplier_id_fk] ON [supply].[supplier_materials]
(
	[supplier_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[supply].[DF__supplier___mater__6DED13EB]') AND type = 'D')
BEGIN
ALTER TABLE [supply].[supplier_materials] ADD  DEFAULT ('RAW') FOR [material_category]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[supply].[DF__supplier___curre__6FD55C5D]') AND type = 'D')
BEGIN
ALTER TABLE [supply].[supplier_materials] ADD  DEFAULT ('EUR') FOR [currency]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[supply].[DF__supplier___alter__71BDA4CF]') AND type = 'D')
BEGIN
ALTER TABLE [supply].[supplier_materials] ADD  DEFAULT ((1)) FOR [alternative_priority]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[supply].[DF__supplier___criti__72B1C908]') AND type = 'D')
BEGIN
ALTER TABLE [supply].[supplier_materials] ADD  DEFAULT ('STANDARD') FOR [criticality]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[supply].[DF__supplier___price__749A117A]') AND type = 'D')
BEGIN
ALTER TABLE [supply].[supplier_materials] ADD  DEFAULT ('STABLE') FOR [price_trend]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[supply].[DF__supplier___is_ac__768259EC]') AND type = 'D')
BEGIN
ALTER TABLE [supply].[supplier_materials] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[supply].[DF__supplier___creat__77767E25]') AND type = 'D')
BEGIN
ALTER TABLE [supply].[supplier_materials] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[supply].[FK_sm_master_alt_supplier]') AND parent_object_id = OBJECT_ID(N'[supply].[supplier_materials]'))
ALTER TABLE [supply].[supplier_materials]  WITH CHECK ADD  CONSTRAINT [FK_sm_master_alt_supplier] FOREIGN KEY([master_alt_supplier_id])
REFERENCES [master].[suppliers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[supply].[FK_sm_master_alt_supplier]') AND parent_object_id = OBJECT_ID(N'[supply].[supplier_materials]'))
ALTER TABLE [supply].[supplier_materials] CHECK CONSTRAINT [FK_sm_master_alt_supplier]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[supply].[FK_sm_master_supplier]') AND parent_object_id = OBJECT_ID(N'[supply].[supplier_materials]'))
ALTER TABLE [supply].[supplier_materials]  WITH CHECK ADD  CONSTRAINT [FK_sm_master_supplier] FOREIGN KEY([master_supplier_id])
REFERENCES [master].[suppliers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[supply].[FK_sm_master_supplier]') AND parent_object_id = OBJECT_ID(N'[supply].[supplier_materials]'))
ALTER TABLE [supply].[supplier_materials] CHECK CONSTRAINT [FK_sm_master_supplier]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[supply].[FK_supplier_materials_alternative_supplier_id]') AND parent_object_id = OBJECT_ID(N'[supply].[supplier_materials]'))
ALTER TABLE [supply].[supplier_materials]  WITH CHECK ADD  CONSTRAINT [FK_supplier_materials_alternative_supplier_id] FOREIGN KEY([alternative_supplier_id])
REFERENCES [master].[suppliers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[supply].[FK_supplier_materials_alternative_supplier_id]') AND parent_object_id = OBJECT_ID(N'[supply].[supplier_materials]'))
ALTER TABLE [supply].[supplier_materials] CHECK CONSTRAINT [FK_supplier_materials_alternative_supplier_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[supply].[FK_supplier_materials_supplier_id]') AND parent_object_id = OBJECT_ID(N'[supply].[supplier_materials]'))
ALTER TABLE [supply].[supplier_materials]  WITH CHECK ADD  CONSTRAINT [FK_supplier_materials_supplier_id] FOREIGN KEY([supplier_id])
REFERENCES [master].[suppliers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[supply].[FK_supplier_materials_supplier_id]') AND parent_object_id = OBJECT_ID(N'[supply].[supplier_materials]'))
ALTER TABLE [supply].[supplier_materials] CHECK CONSTRAINT [FK_supplier_materials_supplier_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[supply].[CHK_supply_supplier_materials_unit_price_nn]') AND parent_object_id = OBJECT_ID(N'[supply].[supplier_materials]'))
ALTER TABLE [supply].[supplier_materials]  WITH CHECK ADD  CONSTRAINT [CHK_supply_supplier_materials_unit_price_nn] CHECK  (([unit_price]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[supply].[CHK_supply_supplier_materials_unit_price_nn]') AND parent_object_id = OBJECT_ID(N'[supply].[supplier_materials]'))
ALTER TABLE [supply].[supplier_materials] CHECK CONSTRAINT [CHK_supply_supplier_materials_unit_price_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[supply].[CK__supplier___criti__73A5ED41]') AND parent_object_id = OBJECT_ID(N'[supply].[supplier_materials]'))
ALTER TABLE [supply].[supplier_materials]  WITH CHECK ADD CHECK  (([criticality]='SINGLE_SOURCE' OR [criticality]='CRITICAL' OR [criticality]='IMPORTANT' OR [criticality]='STANDARD'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[supply].[CK__supplier___mater__6EE13824]') AND parent_object_id = OBJECT_ID(N'[supply].[supplier_materials]'))
ALTER TABLE [supply].[supplier_materials]  WITH CHECK ADD CHECK  (([material_category]='SERVICE' OR [material_category]='TOOLING' OR [material_category]='CONSUMABLE' OR [material_category]='COMPONENT' OR [material_category]='RAW'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[supply].[CK__supplier___price__758E35B3]') AND parent_object_id = OBJECT_ID(N'[supply].[supplier_materials]'))
ALTER TABLE [supply].[supplier_materials]  WITH CHECK ADD CHECK  (([price_trend]='VOLATILE' OR [price_trend]='RISING' OR [price_trend]='STABLE' OR [price_trend]='FALLING'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[supply].[CK_supplier_materials_lead_time_days_nonneg]') AND parent_object_id = OBJECT_ID(N'[supply].[supplier_materials]'))
ALTER TABLE [supply].[supplier_materials]  WITH CHECK ADD  CONSTRAINT [CK_supplier_materials_lead_time_days_nonneg] CHECK  (([lead_time_days] IS NULL OR [lead_time_days]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[supply].[CK_supplier_materials_lead_time_days_nonneg]') AND parent_object_id = OBJECT_ID(N'[supply].[supplier_materials]'))
ALTER TABLE [supply].[supplier_materials] CHECK CONSTRAINT [CK_supplier_materials_lead_time_days_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[supply].[tr_supplier_materials_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_supplier_materials_audit] ON [supply].[supplier_materials]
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
        VALUES (''supplier_materials'', ''supply'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [supply].[supplier_materials] ENABLE TRIGGER [tr_supplier_materials_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[supply].[TR_supplier_materials_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [supply].[TR_supplier_materials_modified_at] ON [supply].[supplier_materials] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [supply].[supplier_materials] t
        INNER JOIN inserted i ON i.[sm_id] = t.[sm_id];
    END
END' 
GO
ALTER TABLE [supply].[supplier_materials] ENABLE TRIGGER [TR_supplier_materials_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[supply].[trg_audit_supply_supplier_materials]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_supply_supplier_materials] ON [supply].[supplier_materials]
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
                    ''supply.supplier_materials'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [supply].[supplier_materials] ENABLE TRIGGER [trg_audit_supply_supplier_materials]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[supply].[supplier_performance]') AND type in (N'U'))
BEGIN
CREATE TABLE [supply].[supplier_performance](
	[perf_id] [int] IDENTITY(1,1) NOT NULL,
	[period_year] [int] NOT NULL,
	[period_month] [tinyint] NOT NULL,
	[on_time_delivery_pct] [decimal](5, 2) NULL,
	[quality_ppm] [decimal](10, 2) NULL,
	[quality_reject_pct] [decimal](5, 2) NULL,
	[responsiveness_score] [decimal](5, 2) NULL,
	[flexibility_score] [decimal](5, 2) NULL,
	[documentation_score] [decimal](5, 2) NULL,
	[overall_score] [decimal](5, 2) NULL,
	[total_orders] [int] NULL,
	[total_value_eur] [decimal](12, 2) NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[evaluated_by] [int] NULL,
	[evaluated_at] [datetime2](7) NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[master_supplier_id] [uniqueidentifier] NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[supplier_id] [uniqueidentifier] NULL,
PRIMARY KEY CLUSTERED 
(
	[perf_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF, DATA_COMPRESSION = PAGE) ON [PRIMARY]
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[supply].[supplier_performance]') AND name = N'idx_FK_sp_master_supplier')
CREATE NONCLUSTERED INDEX [idx_FK_sp_master_supplier] ON [supply].[supplier_performance]
(
	[master_supplier_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[supply].[supplier_performance]') AND name = N'UQ_supplier_perf_period')
CREATE UNIQUE NONCLUSTERED INDEX [UQ_supplier_perf_period] ON [supply].[supplier_performance]
(
	[supplier_id] ASC,
	[period_year] ASC,
	[period_month] ASC
)
WHERE ([supplier_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[supply].[DF__supplier___total__0C719B0B]') AND type = 'D')
BEGIN
ALTER TABLE [supply].[supplier_performance] ADD  DEFAULT ((0)) FOR [total_orders]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[supply].[DF__supplier___total__0D65BF44]') AND type = 'D')
BEGIN
ALTER TABLE [supply].[supplier_performance] ADD  DEFAULT ((0)) FOR [total_value_eur]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[supply].[DF__supplier___evalu__0E59E37D]') AND type = 'D')
BEGIN
ALTER TABLE [supply].[supplier_performance] ADD  DEFAULT (sysutcdatetime()) FOR [evaluated_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[supply].[DF__supplier___creat__7F827F98]') AND type = 'D')
BEGIN
ALTER TABLE [supply].[supplier_performance] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[supply].[DF__supplier___modif__3A8FCD7B]') AND type = 'D')
BEGIN
ALTER TABLE [supply].[supplier_performance] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[supply].[FK_sp_master_supplier]') AND parent_object_id = OBJECT_ID(N'[supply].[supplier_performance]'))
ALTER TABLE [supply].[supplier_performance]  WITH CHECK ADD  CONSTRAINT [FK_sp_master_supplier] FOREIGN KEY([master_supplier_id])
REFERENCES [master].[suppliers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[supply].[FK_sp_master_supplier]') AND parent_object_id = OBJECT_ID(N'[supply].[supplier_performance]'))
ALTER TABLE [supply].[supplier_performance] CHECK CONSTRAINT [FK_sp_master_supplier]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[supply].[FK_supplier_performance_supplier_id]') AND parent_object_id = OBJECT_ID(N'[supply].[supplier_performance]'))
ALTER TABLE [supply].[supplier_performance]  WITH CHECK ADD  CONSTRAINT [FK_supplier_performance_supplier_id] FOREIGN KEY([supplier_id])
REFERENCES [master].[suppliers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[supply].[FK_supplier_performance_supplier_id]') AND parent_object_id = OBJECT_ID(N'[supply].[supplier_performance]'))
ALTER TABLE [supply].[supplier_performance] CHECK CONSTRAINT [FK_supplier_performance_supplier_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[supply].[CHK_supply_supplier_performance_total_orders_nn]') AND parent_object_id = OBJECT_ID(N'[supply].[supplier_performance]'))
ALTER TABLE [supply].[supplier_performance]  WITH CHECK ADD  CONSTRAINT [CHK_supply_supplier_performance_total_orders_nn] CHECK  (([total_orders]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[supply].[CHK_supply_supplier_performance_total_orders_nn]') AND parent_object_id = OBJECT_ID(N'[supply].[supplier_performance]'))
ALTER TABLE [supply].[supplier_performance] CHECK CONSTRAINT [CHK_supply_supplier_performance_total_orders_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[supply].[CHK_supply_supplier_performance_total_value_eur_nn]') AND parent_object_id = OBJECT_ID(N'[supply].[supplier_performance]'))
ALTER TABLE [supply].[supplier_performance]  WITH CHECK ADD  CONSTRAINT [CHK_supply_supplier_performance_total_value_eur_nn] CHECK  (([total_value_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[supply].[CHK_supply_supplier_performance_total_value_eur_nn]') AND parent_object_id = OBJECT_ID(N'[supply].[supplier_performance]'))
ALTER TABLE [supply].[supplier_performance] CHECK CONSTRAINT [CHK_supply_supplier_performance_total_value_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[supply].[CK__supplier___docum__0A895299]') AND parent_object_id = OBJECT_ID(N'[supply].[supplier_performance]'))
ALTER TABLE [supply].[supplier_performance]  WITH CHECK ADD CHECK  (([documentation_score]>=(0) AND [documentation_score]<=(100)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[supply].[CK__supplier___flexi__09952E60]') AND parent_object_id = OBJECT_ID(N'[supply].[supplier_performance]'))
ALTER TABLE [supply].[supplier_performance]  WITH CHECK ADD CHECK  (([flexibility_score]>=(0) AND [flexibility_score]<=(100)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[supply].[CK__supplier___overa__0B7D76D2]') AND parent_object_id = OBJECT_ID(N'[supply].[supplier_performance]'))
ALTER TABLE [supply].[supplier_performance]  WITH CHECK ADD CHECK  (([overall_score]>=(0) AND [overall_score]<=(100)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[supply].[CK__supplier___perio__07ACE5EE]') AND parent_object_id = OBJECT_ID(N'[supply].[supplier_performance]'))
ALTER TABLE [supply].[supplier_performance]  WITH CHECK ADD CHECK  (([period_month]>=(1) AND [period_month]<=(12)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[supply].[CK__supplier___respo__08A10A27]') AND parent_object_id = OBJECT_ID(N'[supply].[supplier_performance]'))
ALTER TABLE [supply].[supplier_performance]  WITH CHECK ADD CHECK  (([responsiveness_score]>=(0) AND [responsiveness_score]<=(100)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[supply].[CK_supplier_performance_on_time_delivery_pct_pct]') AND parent_object_id = OBJECT_ID(N'[supply].[supplier_performance]'))
ALTER TABLE [supply].[supplier_performance]  WITH CHECK ADD  CONSTRAINT [CK_supplier_performance_on_time_delivery_pct_pct] CHECK  (([on_time_delivery_pct] IS NULL OR [on_time_delivery_pct]>=(0) AND [on_time_delivery_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[supply].[CK_supplier_performance_on_time_delivery_pct_pct]') AND parent_object_id = OBJECT_ID(N'[supply].[supplier_performance]'))
ALTER TABLE [supply].[supplier_performance] CHECK CONSTRAINT [CK_supplier_performance_on_time_delivery_pct_pct]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[supply].[CK_supplier_performance_quality_reject_pct_pct]') AND parent_object_id = OBJECT_ID(N'[supply].[supplier_performance]'))
ALTER TABLE [supply].[supplier_performance]  WITH CHECK ADD  CONSTRAINT [CK_supplier_performance_quality_reject_pct_pct] CHECK  (([quality_reject_pct] IS NULL OR [quality_reject_pct]>=(0) AND [quality_reject_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[supply].[CK_supplier_performance_quality_reject_pct_pct]') AND parent_object_id = OBJECT_ID(N'[supply].[supplier_performance]'))
ALTER TABLE [supply].[supplier_performance] CHECK CONSTRAINT [CK_supplier_performance_quality_reject_pct_pct]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[supply].[tr_supplier_performance_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_supplier_performance_audit] ON [supply].[supplier_performance]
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
        VALUES (''supplier_performance'', ''supply'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [supply].[supplier_performance] ENABLE TRIGGER [tr_supplier_performance_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[supply].[TR_supplier_performance_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [supply].[TR_supplier_performance_modified_at] ON [supply].[supplier_performance] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [supply].[supplier_performance] t
        INNER JOIN inserted i ON i.[perf_id] = t.[perf_id];
    END
END' 
GO
ALTER TABLE [supply].[supplier_performance] ENABLE TRIGGER [TR_supplier_performance_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[supply].[trg_audit_supply_supplier_performance]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_supply_supplier_performance] ON [supply].[supplier_performance]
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
                    ''supply.supplier_performance'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [supply].[supplier_performance] ENABLE TRIGGER [trg_audit_supply_supplier_performance]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[supply].[supply_risk_events]') AND type in (N'U'))
BEGIN
CREATE TABLE [supply].[supply_risk_events](
	[event_id] [int] IDENTITY(1,1) NOT NULL,
	[event_code] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[event_type] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[severity] [nvarchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[affected_materials] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[description] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[impact_assessment] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[mitigation_actions] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[estimated_recovery] [date] NULL,
	[actual_recovery] [date] NULL,
	[financial_impact_eur] [decimal](12, 2) NULL,
	[status] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[reported_by] [int] NULL,
	[created_at] [datetime2](7) NOT NULL,
	[updated_at] [datetime2](7) NOT NULL,
	[master_supplier_id] [uniqueidentifier] NULL,
	[modified_at] [datetime2](7) NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[supplier_id] [uniqueidentifier] NULL,
PRIMARY KEY CLUSTERED 
(
	[event_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF, DATA_COMPRESSION = ROW) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[event_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[supply].[supply_risk_events]') AND name = N'idx_FK_sre_master_supplier')
CREATE NONCLUSTERED INDEX [idx_FK_sre_master_supplier] ON [supply].[supply_risk_events]
(
	[master_supplier_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[supply].[supply_risk_events]') AND name = N'idx_FK_supply_supply_risk_events_company')
CREATE NONCLUSTERED INDEX [idx_FK_supply_supply_risk_events_company] ON [supply].[supply_risk_events]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[supply].[supply_risk_events]') AND name = N'IX_risk_events_status')
CREATE NONCLUSTERED INDEX [IX_risk_events_status] ON [supply].[supply_risk_events]
(
	[status] ASC,
	[severity] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[supply].[supply_risk_events]') AND name = N'IX_supply_risk_events_supplier_id_fk')
CREATE NONCLUSTERED INDEX [IX_supply_risk_events_supplier_id_fk] ON [supply].[supply_risk_events]
(
	[supplier_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[supply].[DF__supply_ri__sever__7C3B3342]') AND type = 'D')
BEGIN
ALTER TABLE [supply].[supply_risk_events] ADD  DEFAULT ('MEDIUM') FOR [severity]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[supply].[DF__supply_ri__statu__7F179FED]') AND type = 'D')
BEGIN
ALTER TABLE [supply].[supply_risk_events] ADD  DEFAULT ('ACTIVE') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[supply].[DF__supply_ri__creat__01F40C98]') AND type = 'D')
BEGIN
ALTER TABLE [supply].[supply_risk_events] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[supply].[DF__supply_ri__updat__02E830D1]') AND type = 'D')
BEGIN
ALTER TABLE [supply].[supply_risk_events] ADD  DEFAULT (sysutcdatetime()) FOR [updated_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[supply].[FK_sre_master_supplier]') AND parent_object_id = OBJECT_ID(N'[supply].[supply_risk_events]'))
ALTER TABLE [supply].[supply_risk_events]  WITH CHECK ADD  CONSTRAINT [FK_sre_master_supplier] FOREIGN KEY([master_supplier_id])
REFERENCES [master].[suppliers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[supply].[FK_sre_master_supplier]') AND parent_object_id = OBJECT_ID(N'[supply].[supply_risk_events]'))
ALTER TABLE [supply].[supply_risk_events] CHECK CONSTRAINT [FK_sre_master_supplier]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[supply].[FK_supply_risk_events_supplier_id]') AND parent_object_id = OBJECT_ID(N'[supply].[supply_risk_events]'))
ALTER TABLE [supply].[supply_risk_events]  WITH CHECK ADD  CONSTRAINT [FK_supply_risk_events_supplier_id] FOREIGN KEY([supplier_id])
REFERENCES [master].[suppliers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[supply].[FK_supply_risk_events_supplier_id]') AND parent_object_id = OBJECT_ID(N'[supply].[supply_risk_events]'))
ALTER TABLE [supply].[supply_risk_events] CHECK CONSTRAINT [FK_supply_risk_events_supplier_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[supply].[FK_supply_supply_risk_events_company]') AND parent_object_id = OBJECT_ID(N'[supply].[supply_risk_events]'))
ALTER TABLE [supply].[supply_risk_events]  WITH CHECK ADD  CONSTRAINT [FK_supply_supply_risk_events_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[supply].[FK_supply_supply_risk_events_company]') AND parent_object_id = OBJECT_ID(N'[supply].[supply_risk_events]'))
ALTER TABLE [supply].[supply_risk_events] CHECK CONSTRAINT [FK_supply_supply_risk_events_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[supply].[CK__supply_ri__event__7B470F09]') AND parent_object_id = OBJECT_ID(N'[supply].[supply_risk_events]'))
ALTER TABLE [supply].[supply_risk_events]  WITH CHECK ADD CHECK  (([event_type]='OTHER' OR [event_type]='REGULATORY' OR [event_type]='TARIFF_CHANGE' OR [event_type]='LOGISTICS_DISRUPTION' OR [event_type]='SUPPLIER_BANKRUPTCY' OR [event_type]='NATURAL_DISASTER' OR [event_type]='GEOPOLITICAL' OR [event_type]='CAPACITY_SHORTAGE' OR [event_type]='PRICE_INCREASE' OR [event_type]='QUALITY_ISSUE' OR [event_type]='DELIVERY_DELAY'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[supply].[CK__supply_ri__sever__7D2F577B]') AND parent_object_id = OBJECT_ID(N'[supply].[supply_risk_events]'))
ALTER TABLE [supply].[supply_risk_events]  WITH CHECK ADD CHECK  (([severity]='CRITICAL' OR [severity]='HIGH' OR [severity]='MEDIUM' OR [severity]='LOW'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[supply].[CK__supply_ri__statu__000BC426]') AND parent_object_id = OBJECT_ID(N'[supply].[supply_risk_events]'))
ALTER TABLE [supply].[supply_risk_events]  WITH CHECK ADD CHECK  (([status]='CLOSED' OR [status]='RESOLVED' OR [status]='MITIGATED' OR [status]='ACTIVE'))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[supply].[tr_supply_risk_events_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_supply_risk_events_audit] ON [supply].[supply_risk_events]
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
        VALUES (''supply_risk_events'', ''supply'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [supply].[supply_risk_events] ENABLE TRIGGER [tr_supply_risk_events_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[supply].[TR_supply_risk_events_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [supply].[TR_supply_risk_events_modified_at] ON [supply].[supply_risk_events] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [supply].[supply_risk_events] t
        INNER JOIN inserted i ON i.[event_id] = t.[event_id];
    END
END' 
GO
ALTER TABLE [supply].[supply_risk_events] ENABLE TRIGGER [TR_supply_risk_events_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[supply].[trg_audit_supply_supply_risk_events]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_supply_supply_risk_events] ON [supply].[supply_risk_events]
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
                    ''supply.supply_risk_events'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [supply].[supply_risk_events] ENABLE TRIGGER [trg_audit_supply_supply_risk_events]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[supply].[trg_supply_risk_events_updated_at]'))
EXEC dbo.sp_executesql @statement = N'
-- supply.supply_risk_events (event_id)
CREATE   TRIGGER [supply].[trg_supply_risk_events_updated_at]
ON [supply].[supply_risk_events] AFTER UPDATE AS
BEGIN SET NOCOUNT ON;
    UPDATE t SET t.updated_at = SYSDATETIME()
    FROM supply.supply_risk_events t INNER JOIN inserted i ON t.event_id = i.event_id;
END;
' 
GO
ALTER TABLE [supply].[supply_risk_events] ENABLE TRIGGER [trg_supply_risk_events_updated_at]
GO

-- ##### VISTAS (2) — IF NOT EXISTS #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[supply].[v_risk_dashboard]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW supply.v_risk_dashboard AS
SELECT ''Active Risks'' AS metric, CAST(COUNT(*) AS NVARCHAR(20)) AS value
FROM supply.supply_risk_events WHERE status = ''ACTIVE''
UNION ALL
SELECT ''Critical Risks'', CAST(COUNT(*) AS NVARCHAR(20))
FROM supply.supply_risk_events WHERE status = ''ACTIVE'' AND severity = ''CRITICAL''
UNION ALL
SELECT ''Single Source Materials'', CAST(COUNT(*) AS NVARCHAR(20))
FROM supply.supplier_materials WHERE criticality = ''SINGLE_SOURCE'' AND is_active = 1
UNION ALL
SELECT ''Unapproved Suppliers'', CAST(COUNT(*) AS NVARCHAR(20))
FROM master.suppliers WHERE is_approved = 0 AND is_active = 1
UNION ALL
SELECT ''Avg Supplier Score'', CAST(ISNULL(AVG(overall_score), 0) AS NVARCHAR(20))
FROM supply.supplier_performance sp
WHERE sp.period_year = YEAR(GETUTCDATE()) AND sp.period_month = MONTH(GETUTCDATE());
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[supply].[v_supplier_scorecard]'))
EXEC dbo.sp_executesql @statement = N'
/* [C2] Fix columna: s.supplier_code (NULL) -> s.code */
CREATE   VIEW supply.v_supplier_scorecard AS
SELECT s.id AS supplier_id, s.code AS supplier_code, s.name, s.tier_level, s.country_code,
       s.geographic_risk, s.financial_risk, s.esg_score, s.is_approved,
       perf.overall_score AS latest_score, perf.on_time_delivery_pct AS latest_otd, perf.quality_ppm AS latest_ppm,
       ISNULL(mat.active_materials, 0) AS active_materials, ISNULL(risk.active_risks, 0) AS active_risks,
       ISNULL(mat.single_source_materials, 0) AS single_source_materials
FROM master.suppliers s
OUTER APPLY (SELECT TOP 1 p.overall_score, p.on_time_delivery_pct, p.quality_ppm
             FROM supply.supplier_performance p WHERE p.master_supplier_id = s.id
             ORDER BY p.period_year DESC, p.period_month DESC) perf
OUTER APPLY (SELECT COUNT(*) AS active_materials,
                    SUM(CASE WHEN sm.criticality = ''SINGLE_SOURCE'' THEN 1 ELSE 0 END) AS single_source_materials
             FROM supply.supplier_materials sm WHERE sm.master_supplier_id = s.id AND sm.is_active = 1) mat
OUTER APPLY (SELECT COUNT(*) AS active_risks FROM supply.supply_risk_events re
             WHERE re.master_supplier_id = s.id AND re.status = ''ACTIVE'') risk
WHERE s.is_active = 1;
' 
GO

-- ##### FUNCIONES (0) — IF NOT EXISTS #####
GO

-- ##### PROCEDIMIENTOS (0) — CREATE OR ALTER #####
GO

-- ##### POLITICAS RLS (IF NOT EXISTS + EXEC) #####
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_supply_coil_fractions')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_supply_coil_fractions] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [supply].[coil_fractions]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_supply_material_criticality')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_supply_material_criticality] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [supply].[material_criticality]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_supply_supply_risk_events')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_supply_supply_risk_events] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [supply].[supply_risk_events]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
