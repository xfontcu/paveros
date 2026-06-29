/* ============================================================================
   MODULO: master  —  archivo canonico (enjambre mitocondrial: 1 .sql por modulo)
   Generado FIELMENTE desde [PaverBD_STAGING] (la BD es la fuente de verdad) via SMO + RLS.
   Idempotente: tablas/vistas/funcs/triggers IF NOT EXISTS; procs CREATE OR ALTER;
   RLS IF NOT EXISTS + EXEC. APLICAR: sqlcmd -S localhost -E -d [PaverBD_STAGING] -I -f 65001 -b -i <archivo>
   Tras re-aplicar: re-baselinear dome_sentry de los procs cambiados.
   Inventario: 106 tablas, 14 vistas, 3 funcs, 6 procs, 50 RLS.
   Dependencias cruzadas (otros modulos) NO se crean aqui. Histórico = migration_history.
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO
-- ##### TABLAS (106) — IF NOT EXISTS + DRI/indices/triggers #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[asset_lifecycle]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[asset_lifecycle](
	[id] [uniqueidentifier] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[asset_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[asset_ref_id] [uniqueidentifier] NOT NULL,
	[asset_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[manufacturer] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[model] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[serial_number] [varchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[purchase_date] [date] NULL,
	[warranty_end] [date] NULL,
	[expected_eol] [date] NULL,
	[actual_eol] [date] NULL,
	[replacement_plan] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[replacement_ref_id] [uniqueidentifier] NULL,
	[depreciation_years] [int] NULL,
	[current_book_value_eur] [decimal](12, 2) NULL,
	[maintenance_cost_ytd_eur] [decimal](12, 2) NULL,
	[risk_of_failure] [varchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[notes] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
	[modified_at] [datetime2](7) NULL,
	[is_active] [bit] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [PK_asset_lifecycle] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[asset_lifecycle]') AND name = N'idx_FK_master_asset_lifecycle_company')
CREATE NONCLUSTERED INDEX [idx_FK_master_asset_lifecycle_company] ON [master].[asset_lifecycle]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[asset_lifecycle]') AND name = N'IX_asset_lifecycle_risk')
CREATE NONCLUSTERED INDEX [IX_asset_lifecycle_risk] ON [master].[asset_lifecycle]
(
	[risk_of_failure] ASC
)
WHERE ([risk_of_failure] IN ('HIGH', 'CRITICAL'))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[asset_lifecycle]') AND name = N'IX_asset_lifecycle_type')
CREATE NONCLUSTERED INDEX [IX_asset_lifecycle_type] ON [master].[asset_lifecycle]
(
	[asset_type] ASC,
	[expected_eol] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__asset_lifecy__id__27E576AD]') AND type = 'D')
BEGIN
ALTER TABLE [master].[asset_lifecycle] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__asset_lif__maint__2AC1E358]') AND type = 'D')
BEGIN
ALTER TABLE [master].[asset_lifecycle] ADD  DEFAULT ((0)) FOR [maintenance_cost_ytd_eur]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__asset_lif__risk___2BB60791]') AND type = 'D')
BEGIN
ALTER TABLE [master].[asset_lifecycle] ADD  DEFAULT ('LOW') FOR [risk_of_failure]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__asset_lif__creat__2D9E5003]') AND type = 'D')
BEGIN
ALTER TABLE [master].[asset_lifecycle] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__asset_lif__is_ac__2E92743C]') AND type = 'D')
BEGIN
ALTER TABLE [master].[asset_lifecycle] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_master_asset_lifecycle_company]') AND parent_object_id = OBJECT_ID(N'[master].[asset_lifecycle]'))
ALTER TABLE [master].[asset_lifecycle]  WITH CHECK ADD  CONSTRAINT [FK_master_asset_lifecycle_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_master_asset_lifecycle_company]') AND parent_object_id = OBJECT_ID(N'[master].[asset_lifecycle]'))
ALTER TABLE [master].[asset_lifecycle] CHECK CONSTRAINT [FK_master_asset_lifecycle_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CHK_master_asset_lifecycle_maintenance_cost_ytd_eur_nn]') AND parent_object_id = OBJECT_ID(N'[master].[asset_lifecycle]'))
ALTER TABLE [master].[asset_lifecycle]  WITH CHECK ADD  CONSTRAINT [CHK_master_asset_lifecycle_maintenance_cost_ytd_eur_nn] CHECK  (([maintenance_cost_ytd_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CHK_master_asset_lifecycle_maintenance_cost_ytd_eur_nn]') AND parent_object_id = OBJECT_ID(N'[master].[asset_lifecycle]'))
ALTER TABLE [master].[asset_lifecycle] CHECK CONSTRAINT [CHK_master_asset_lifecycle_maintenance_cost_ytd_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK__asset_lif__asset__28D99AE6]') AND parent_object_id = OBJECT_ID(N'[master].[asset_lifecycle]'))
ALTER TABLE [master].[asset_lifecycle]  WITH CHECK ADD CHECK  (([asset_type]='OTHER' OR [asset_type]='CALIBRATION_DEVICE' OR [asset_type]='FIXTURE' OR [asset_type]='SOFTWARE' OR [asset_type]='PLC' OR [asset_type]='SENSOR' OR [asset_type]='TOOL' OR [asset_type]='DIE' OR [asset_type]='MACHINE'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK__asset_lif__repla__29CDBF1F]') AND parent_object_id = OBJECT_ID(N'[master].[asset_lifecycle]'))
ALTER TABLE [master].[asset_lifecycle]  WITH CHECK ADD CHECK  (([replacement_plan] IS NULL OR ([replacement_plan]='REPLACED' OR [replacement_plan]='ORDERED' OR [replacement_plan]='BUDGETED' OR [replacement_plan]='PLANNED' OR [replacement_plan]='NONE')))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK__asset_lif__risk___2CAA2BCA]') AND parent_object_id = OBJECT_ID(N'[master].[asset_lifecycle]'))
ALTER TABLE [master].[asset_lifecycle]  WITH CHECK ADD CHECK  (([risk_of_failure]='CRITICAL' OR [risk_of_failure]='HIGH' OR [risk_of_failure]='MEDIUM' OR [risk_of_failure]='LOW'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_asset_lifecycle_current_book_value_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[asset_lifecycle]'))
ALTER TABLE [master].[asset_lifecycle]  WITH CHECK ADD  CONSTRAINT [CK_asset_lifecycle_current_book_value_eur_nonneg] CHECK  (([current_book_value_eur] IS NULL OR [current_book_value_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_asset_lifecycle_current_book_value_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[asset_lifecycle]'))
ALTER TABLE [master].[asset_lifecycle] CHECK CONSTRAINT [CK_asset_lifecycle_current_book_value_eur_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[tr_asset_lifecycle_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_asset_lifecycle_audit] ON [master].[asset_lifecycle]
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
        VALUES (''asset_lifecycle'', ''master'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [master].[asset_lifecycle] ENABLE TRIGGER [tr_asset_lifecycle_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[TR_asset_lifecycle_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [master].[TR_asset_lifecycle_modified_at] ON [master].[asset_lifecycle] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [master].[asset_lifecycle] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [master].[asset_lifecycle] ENABLE TRIGGER [TR_asset_lifecycle_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[trg_audit_master_asset_lifecycle]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_master_asset_lifecycle] ON [master].[asset_lifecycle]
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
                    ''master.asset_lifecycle'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [master].[asset_lifecycle] ENABLE TRIGGER [trg_audit_master_asset_lifecycle]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[cnc_machine_types]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[cnc_machine_types](
	[id] [smallint] IDENTITY(1,1) NOT NULL,
	[code] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[name] [varchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
 CONSTRAINT [pk_cnc_machine_types] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_cnc_machine_types_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[df_cmt_is_active]') AND type = 'D')
BEGIN
ALTER TABLE [master].[cnc_machine_types] ADD  CONSTRAINT [df_cmt_is_active]  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[df_cmt_created_at]') AND type = 'D')
BEGIN
ALTER TABLE [master].[cnc_machine_types] ADD  CONSTRAINT [df_cmt_created_at]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[coatings]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[coatings](
	[id] [uniqueidentifier] NOT NULL,
	[code] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[name] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[coating_type] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[max_temperature_c] [int] NULL,
	[friction_coefficient] [decimal](5, 3) NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[modified_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
	[hardness_hv] [int] NULL,
	[thickness_um_min] [decimal](4, 1) NULL,
	[thickness_um_max] [decimal](4, 1) NULL,
	[description] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[application] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[compatible_substrates] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NULL,
	[supplier_id] [uniqueidentifier] NULL,
	[supplier_ref] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[color] [varchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[coating_type_id] [uniqueidentifier] NULL,
 CONSTRAINT [pk_coatings] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_coatings_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[coatings]') AND name = N'IX_coatings_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_coatings_created_by_fk] ON [master].[coatings]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[coatings]') AND name = N'IX_coatings_supplier_id_fk')
CREATE NONCLUSTERED INDEX [IX_coatings_supplier_id_fk] ON [master].[coatings]
(
	[supplier_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__coatings__id__0C85DE4D]') AND type = 'D')
BEGIN
ALTER TABLE [master].[coatings] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__coatings__create__0D7A0286]') AND type = 'D')
BEGIN
ALTER TABLE [master].[coatings] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__coatings__modifi__0E6E26BF]') AND type = 'D')
BEGIN
ALTER TABLE [master].[coatings] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__coatings__is_act__0F624AF8]') AND type = 'D')
BEGIN
ALTER TABLE [master].[coatings] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_coatings_created_by]') AND parent_object_id = OBJECT_ID(N'[master].[coatings]'))
ALTER TABLE [master].[coatings]  WITH CHECK ADD  CONSTRAINT [FK_coatings_created_by] FOREIGN KEY([created_by])
REFERENCES [dome_iam].[users] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_coatings_created_by]') AND parent_object_id = OBJECT_ID(N'[master].[coatings]'))
ALTER TABLE [master].[coatings] CHECK CONSTRAINT [FK_coatings_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_coatings_supplier_id_to_suppliers]') AND parent_object_id = OBJECT_ID(N'[master].[coatings]'))
ALTER TABLE [master].[coatings]  WITH CHECK ADD  CONSTRAINT [FK_coatings_supplier_id_to_suppliers] FOREIGN KEY([supplier_id])
REFERENCES [master].[suppliers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_coatings_supplier_id_to_suppliers]') AND parent_object_id = OBJECT_ID(N'[master].[coatings]'))
ALTER TABLE [master].[coatings] CHECK CONSTRAINT [FK_coatings_supplier_id_to_suppliers]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_coatings_coating_type_valid]') AND parent_object_id = OBJECT_ID(N'[master].[coatings]'))
ALTER TABLE [master].[coatings]  WITH CHECK ADD  CONSTRAINT [CK_coatings_coating_type_valid] CHECK  (([coating_type] IS NULL OR ([coating_type]='PVD' OR [coating_type]='PACVD' OR [coating_type]='none' OR [coating_type]='CVD')))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_coatings_coating_type_valid]') AND parent_object_id = OBJECT_ID(N'[master].[coatings]'))
ALTER TABLE [master].[coatings] CHECK CONSTRAINT [CK_coatings_coating_type_valid]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[tr_coatings_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_coatings_audit] ON [master].[coatings]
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
        VALUES (''coatings'', ''master'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [master].[coatings] ENABLE TRIGGER [tr_coatings_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[TR_coatings_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [master].[TR_coatings_modified_at] ON [master].[coatings] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [master].[coatings] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [master].[coatings] ENABLE TRIGGER [TR_coatings_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[trg_audit_master_coatings]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_master_coatings] ON [master].[coatings]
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
                    ''master.coatings'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [master].[coatings] ENABLE TRIGGER [trg_audit_master_coatings]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[code_position_rules]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[code_position_rules](
	[rule_id] [uniqueidentifier] NOT NULL,
	[smart_code_prefix] [nchar](1) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[mdct_position_min] [int] NOT NULL,
	[mdct_position_max] [int] NOT NULL,
	[component_type_es] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_active] [bit] NOT NULL,
 CONSTRAINT [PK_code_position_rules] PRIMARY KEY CLUSTERED 
(
	[rule_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_code_position_rules_prefix] UNIQUE NONCLUSTERED 
(
	[smart_code_prefix] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_code_position_rules_pk]') AND type = 'D')
BEGIN
ALTER TABLE [master].[code_position_rules] ADD  CONSTRAINT [DF_code_position_rules_pk]  DEFAULT (newsequentialid()) FOR [rule_id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_code_position_rules_active]') AND type = 'D')
BEGIN
ALTER TABLE [master].[code_position_rules] ADD  CONSTRAINT [DF_code_position_rules_active]  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_code_position_rules_max]') AND parent_object_id = OBJECT_ID(N'[master].[code_position_rules]'))
ALTER TABLE [master].[code_position_rules]  WITH CHECK ADD  CONSTRAINT [CK_code_position_rules_max] CHECK  (([mdct_position_max]>=(1000) AND [mdct_position_max]<=(3999)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_code_position_rules_max]') AND parent_object_id = OBJECT_ID(N'[master].[code_position_rules]'))
ALTER TABLE [master].[code_position_rules] CHECK CONSTRAINT [CK_code_position_rules_max]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_code_position_rules_min]') AND parent_object_id = OBJECT_ID(N'[master].[code_position_rules]'))
ALTER TABLE [master].[code_position_rules]  WITH CHECK ADD  CONSTRAINT [CK_code_position_rules_min] CHECK  (([mdct_position_min]>=(1000) AND [mdct_position_min]<=(3999)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_code_position_rules_min]') AND parent_object_id = OBJECT_ID(N'[master].[code_position_rules]'))
ALTER TABLE [master].[code_position_rules] CHECK CONSTRAINT [CK_code_position_rules_min]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_code_position_rules_prefix]') AND parent_object_id = OBJECT_ID(N'[master].[code_position_rules]'))
ALTER TABLE [master].[code_position_rules]  WITH CHECK ADD  CONSTRAINT [CK_code_position_rules_prefix] CHECK  (([smart_code_prefix] like '[A-Z]'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_code_position_rules_prefix]') AND parent_object_id = OBJECT_ID(N'[master].[code_position_rules]'))
ALTER TABLE [master].[code_position_rules] CHECK CONSTRAINT [CK_code_position_rules_prefix]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_code_position_rules_range]') AND parent_object_id = OBJECT_ID(N'[master].[code_position_rules]'))
ALTER TABLE [master].[code_position_rules]  WITH CHECK ADD  CONSTRAINT [CK_code_position_rules_range] CHECK  (([mdct_position_min]<=[mdct_position_max]))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_code_position_rules_range]') AND parent_object_id = OBJECT_ID(N'[master].[code_position_rules]'))
ALTER TABLE [master].[code_position_rules] CHECK CONSTRAINT [CK_code_position_rules_range]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[TR_code_position_rules_audit]'))
EXEC dbo.sp_executesql @statement = N'
CREATE TRIGGER [master].[TR_code_position_rules_audit]
ON [master].[code_position_rules]
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            ''master'', ''code_position_rules'',
            CAST(i.rule_id AS NVARCHAR(40)),
            ''INSERT'',
            ''smart_code_prefix'',
            NULL,
            CONCAT(''prefix='', i.smart_code_prefix, ''|rango='',
                   i.mdct_position_min, ''-'', i.mdct_position_max,
                   ''|tipo='', i.component_type_es),
            NULL, NULL
        FROM inserted i;
    END

    IF EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            ''master'', ''code_position_rules'',
            CAST(i.rule_id AS NVARCHAR(40)),
            ''UPDATE'',
            ''regla_posicion'',
            CONCAT(''prefix='', d.smart_code_prefix, ''|rango='',
                   d.mdct_position_min, ''-'', d.mdct_position_max),
            CONCAT(''prefix='', i.smart_code_prefix, ''|rango='',
                   i.mdct_position_min, ''-'', i.mdct_position_max),
            NULL, NULL
        FROM inserted i
        JOIN deleted d ON d.rule_id = i.rule_id;
    END

    IF NOT EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            ''master'', ''code_position_rules'',
            CAST(d.rule_id AS NVARCHAR(40)),
            ''DELETE'',
            ''smart_code_prefix'',
            d.smart_code_prefix,
            NULL,
            NULL, NULL
        FROM deleted d;
    END
END;
' 
GO
ALTER TABLE [master].[code_position_rules] ENABLE TRIGGER [TR_code_position_rules_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[code_translations]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[code_translations](
	[translation_id] [uniqueidentifier] NOT NULL,
	[instance_id] [uniqueidentifier] NOT NULL,
	[smart_code] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[smart_code_position] [nvarchar](4) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[smart_code_revision] [nvarchar](2) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[mdct_code] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[mdct_position] [int] NOT NULL,
	[mdct_die_number] [int] NOT NULL,
	[mdct_revision] [nvarchar](2) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[mdct_lot] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
 CONSTRAINT [PK_code_translations] PRIMARY KEY CLUSTERED 
(
	[translation_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_code_translations_instance] UNIQUE NONCLUSTERED 
(
	[instance_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[code_translations]') AND name = N'IX_code_translations_die_position')
CREATE NONCLUSTERED INDEX [IX_code_translations_die_position] ON [master].[code_translations]
(
	[mdct_die_number] ASC,
	[mdct_position] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[code_translations]') AND name = N'IX_code_translations_mdct_code')
CREATE NONCLUSTERED INDEX [IX_code_translations_mdct_code] ON [master].[code_translations]
(
	[mdct_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[code_translations]') AND name = N'IX_code_translations_smart_code')
CREATE NONCLUSTERED INDEX [IX_code_translations_smart_code] ON [master].[code_translations]
(
	[smart_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_code_translations_pk]') AND type = 'D')
BEGIN
ALTER TABLE [master].[code_translations] ADD  CONSTRAINT [DF_code_translations_pk]  DEFAULT (newsequentialid()) FOR [translation_id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_code_translations_created_at]') AND type = 'D')
BEGIN
ALTER TABLE [master].[code_translations] ADD  CONSTRAINT [DF_code_translations_created_at]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_code_translations_instance]') AND parent_object_id = OBJECT_ID(N'[master].[code_translations]'))
ALTER TABLE [master].[code_translations]  WITH CHECK ADD  CONSTRAINT [FK_code_translations_instance] FOREIGN KEY([instance_id])
REFERENCES [engineering].[component_instances] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_code_translations_instance]') AND parent_object_id = OBJECT_ID(N'[master].[code_translations]'))
ALTER TABLE [master].[code_translations] CHECK CONSTRAINT [FK_code_translations_instance]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_code_translations_mdct_pos]') AND parent_object_id = OBJECT_ID(N'[master].[code_translations]'))
ALTER TABLE [master].[code_translations]  WITH CHECK ADD  CONSTRAINT [CK_code_translations_mdct_pos] CHECK  (([mdct_position]>=(1000) AND [mdct_position]<=(3999)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_code_translations_mdct_pos]') AND parent_object_id = OBJECT_ID(N'[master].[code_translations]'))
ALTER TABLE [master].[code_translations] CHECK CONSTRAINT [CK_code_translations_mdct_pos]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_code_translations_rev_match]') AND parent_object_id = OBJECT_ID(N'[master].[code_translations]'))
ALTER TABLE [master].[code_translations]  WITH CHECK ADD  CONSTRAINT [CK_code_translations_rev_match] CHECK  (([smart_code_revision]=[mdct_revision]))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_code_translations_rev_match]') AND parent_object_id = OBJECT_ID(N'[master].[code_translations]'))
ALTER TABLE [master].[code_translations] CHECK CONSTRAINT [CK_code_translations_rev_match]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_code_translations_smart_pos]') AND parent_object_id = OBJECT_ID(N'[master].[code_translations]'))
ALTER TABLE [master].[code_translations]  WITH CHECK ADD  CONSTRAINT [CK_code_translations_smart_pos] CHECK  (([smart_code_position] like '[A-Z][0-9][0-9][0-9]'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_code_translations_smart_pos]') AND parent_object_id = OBJECT_ID(N'[master].[code_translations]'))
ALTER TABLE [master].[code_translations] CHECK CONSTRAINT [CK_code_translations_smart_pos]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_code_translations_smart_rev]') AND parent_object_id = OBJECT_ID(N'[master].[code_translations]'))
ALTER TABLE [master].[code_translations]  WITH CHECK ADD  CONSTRAINT [CK_code_translations_smart_rev] CHECK  (([smart_code_revision] like '[0-9][0-9]'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_code_translations_smart_rev]') AND parent_object_id = OBJECT_ID(N'[master].[code_translations]'))
ALTER TABLE [master].[code_translations] CHECK CONSTRAINT [CK_code_translations_smart_rev]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[TR_code_translations_audit]'))
EXEC dbo.sp_executesql @statement = N'
CREATE TRIGGER [master].[TR_code_translations_audit]
ON [master].[code_translations]
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            ''master'', ''code_translations'',
            CAST(i.translation_id AS NVARCHAR(40)),
            ''INSERT'',
            ''smart_code+mdct_code'',
            NULL,
            CONCAT(''smart='', i.smart_code, ''|mdct='', i.mdct_code),
            i.created_by, NULL
        FROM inserted i;
    END

    IF EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            ''master'', ''code_translations'',
            CAST(i.translation_id AS NVARCHAR(40)),
            ''UPDATE'',
            ''traduccion_codigo'',
            CONCAT(''smart='', d.smart_code, ''|mdct='', d.mdct_code),
            CONCAT(''smart='', i.smart_code, ''|mdct='', i.mdct_code),
            i.created_by, NULL
        FROM inserted i
        JOIN deleted d ON d.translation_id = i.translation_id;
    END

    IF NOT EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            ''master'', ''code_translations'',
            CAST(d.translation_id AS NVARCHAR(40)),
            ''DELETE'',
            ''smart_code'',
            d.smart_code,
            NULL,
            NULL, NULL
        FROM deleted d;
    END
END;
' 
GO
ALTER TABLE [master].[code_translations] ENABLE TRIGGER [TR_code_translations_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[component_price_history]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[component_price_history](
	[id] [uniqueidentifier] NOT NULL,
	[component_supplier_id] [uniqueidentifier] NOT NULL,
	[price_eur] [decimal](12, 4) NOT NULL,
	[effective_date] [date] NOT NULL,
	[source] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[purchase_order_ref] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[notes] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [pk_component_price_history] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[component_price_history]') AND name = N'ix_cph_supplier_date')
CREATE NONCLUSTERED INDEX [ix_cph_supplier_date] ON [master].[component_price_history]
(
	[component_supplier_id] ASC,
	[effective_date] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[component_price_history]') AND name = N'IX_master_component_price_history_created_at_part')
CREATE NONCLUSTERED INDEX [IX_master_component_price_history_created_at_part] ON [master].[component_price_history]
(
	[created_at] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PS_monthly_dt23_primary]([created_at])
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__component_pr__id__51900108]') AND type = 'D')
BEGIN
ALTER TABLE [master].[component_price_history] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__component__sourc__52842541]') AND type = 'D')
BEGIN
ALTER TABLE [master].[component_price_history] ADD  DEFAULT ('manual') FOR [source]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__component__creat__5378497A]') AND type = 'D')
BEGIN
ALTER TABLE [master].[component_price_history] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__component__modif__604B620F]') AND type = 'D')
BEGIN
ALTER TABLE [master].[component_price_history] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[fk_cph_supplier_entry]') AND parent_object_id = OBJECT_ID(N'[master].[component_price_history]'))
ALTER TABLE [master].[component_price_history]  WITH CHECK ADD  CONSTRAINT [fk_cph_supplier_entry] FOREIGN KEY([component_supplier_id])
REFERENCES [master].[component_suppliers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[fk_cph_supplier_entry]') AND parent_object_id = OBJECT_ID(N'[master].[component_price_history]'))
ALTER TABLE [master].[component_price_history] CHECK CONSTRAINT [fk_cph_supplier_entry]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_cph_price_positive]') AND parent_object_id = OBJECT_ID(N'[master].[component_price_history]'))
ALTER TABLE [master].[component_price_history]  WITH CHECK ADD  CONSTRAINT [ck_cph_price_positive] CHECK  (([price_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_cph_price_positive]') AND parent_object_id = OBJECT_ID(N'[master].[component_price_history]'))
ALTER TABLE [master].[component_price_history] CHECK CONSTRAINT [ck_cph_price_positive]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_cph_source]') AND parent_object_id = OBJECT_ID(N'[master].[component_price_history]'))
ALTER TABLE [master].[component_price_history]  WITH CHECK ADD  CONSTRAINT [ck_cph_source] CHECK  (([source]='quotation' OR [source]='purchase_order' OR [source]='import_sage' OR [source]='manual'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_cph_source]') AND parent_object_id = OBJECT_ID(N'[master].[component_price_history]'))
ALTER TABLE [master].[component_price_history] CHECK CONSTRAINT [ck_cph_source]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[tr_component_price_history_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_component_price_history_audit] ON [master].[component_price_history]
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
        VALUES (''component_price_history'', ''master'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [master].[component_price_history] ENABLE TRIGGER [tr_component_price_history_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[TR_component_price_history_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [master].[TR_component_price_history_modified_at] ON [master].[component_price_history] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [master].[component_price_history] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [master].[component_price_history] ENABLE TRIGGER [TR_component_price_history_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[TR_price_history_immutable]'))
EXEC dbo.sp_executesql @statement = N'
    CREATE TRIGGER [master].[TR_price_history_immutable]
    ON [master].[component_price_history]
    INSTEAD OF UPDATE, DELETE
    AS
    BEGIN
        SET NOCOUNT ON;
        RAISERROR(''component_price_history es append-only. No se permiten UPDATE ni DELETE.'', 16, 1);
    END
    ' 
GO
ALTER TABLE [master].[component_price_history] ENABLE TRIGGER [TR_price_history_immutable]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[component_suppliers]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[component_suppliers](
	[id] [uniqueidentifier] NOT NULL,
	[normalized_component_id] [uniqueidentifier] NOT NULL,
	[supplier_id] [uniqueidentifier] NOT NULL,
	[supplier_ref] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[supplier_description] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[last_price_eur] [decimal](12, 4) NULL,
	[last_price_date] [date] NULL,
	[lead_time_days] [int] NULL,
	[moq] [int] NULL,
	[is_preferred] [bit] NOT NULL,
	[is_homologated] [bit] NOT NULL,
	[quality_score] [decimal](5, 2) NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[modified_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
 CONSTRAINT [pk_component_suppliers] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_cs_supplier_ref] UNIQUE NONCLUSTERED 
(
	[normalized_component_id] ASC,
	[supplier_id] ASC,
	[supplier_ref] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[component_suppliers]') AND name = N'IX_component_suppliers_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_component_suppliers_created_by_fk] ON [master].[component_suppliers]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[component_suppliers]') AND name = N'ix_cs_preferred')
CREATE NONCLUSTERED INDEX [ix_cs_preferred] ON [master].[component_suppliers]
(
	[normalized_component_id] ASC
)
WHERE ([is_preferred]=(1) AND [is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[component_suppliers]') AND name = N'ix_cs_supplier')
CREATE NONCLUSTERED INDEX [ix_cs_supplier] ON [master].[component_suppliers]
(
	[supplier_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__component_su__id__452A2A23]') AND type = 'D')
BEGIN
ALTER TABLE [master].[component_suppliers] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__component__is_pr__461E4E5C]') AND type = 'D')
BEGIN
ALTER TABLE [master].[component_suppliers] ADD  DEFAULT ((0)) FOR [is_preferred]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__component__is_ho__47127295]') AND type = 'D')
BEGIN
ALTER TABLE [master].[component_suppliers] ADD  DEFAULT ((0)) FOR [is_homologated]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__component__creat__480696CE]') AND type = 'D')
BEGIN
ALTER TABLE [master].[component_suppliers] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__component__modif__48FABB07]') AND type = 'D')
BEGIN
ALTER TABLE [master].[component_suppliers] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__component__is_ac__49EEDF40]') AND type = 'D')
BEGIN
ALTER TABLE [master].[component_suppliers] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_component_suppliers_created_by]') AND parent_object_id = OBJECT_ID(N'[master].[component_suppliers]'))
ALTER TABLE [master].[component_suppliers]  WITH CHECK ADD  CONSTRAINT [FK_component_suppliers_created_by] FOREIGN KEY([created_by])
REFERENCES [dome_iam].[users] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_component_suppliers_created_by]') AND parent_object_id = OBJECT_ID(N'[master].[component_suppliers]'))
ALTER TABLE [master].[component_suppliers] CHECK CONSTRAINT [FK_component_suppliers_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[fk_cs_normalized]') AND parent_object_id = OBJECT_ID(N'[master].[component_suppliers]'))
ALTER TABLE [master].[component_suppliers]  WITH CHECK ADD  CONSTRAINT [fk_cs_normalized] FOREIGN KEY([normalized_component_id])
REFERENCES [master].[normalized_components] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[fk_cs_normalized]') AND parent_object_id = OBJECT_ID(N'[master].[component_suppliers]'))
ALTER TABLE [master].[component_suppliers] CHECK CONSTRAINT [fk_cs_normalized]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[fk_cs_supplier]') AND parent_object_id = OBJECT_ID(N'[master].[component_suppliers]'))
ALTER TABLE [master].[component_suppliers]  WITH CHECK ADD  CONSTRAINT [fk_cs_supplier] FOREIGN KEY([supplier_id])
REFERENCES [master].[suppliers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[fk_cs_supplier]') AND parent_object_id = OBJECT_ID(N'[master].[component_suppliers]'))
ALTER TABLE [master].[component_suppliers] CHECK CONSTRAINT [fk_cs_supplier]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_cs_lead_positive]') AND parent_object_id = OBJECT_ID(N'[master].[component_suppliers]'))
ALTER TABLE [master].[component_suppliers]  WITH CHECK ADD  CONSTRAINT [ck_cs_lead_positive] CHECK  (([lead_time_days] IS NULL OR [lead_time_days]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_cs_lead_positive]') AND parent_object_id = OBJECT_ID(N'[master].[component_suppliers]'))
ALTER TABLE [master].[component_suppliers] CHECK CONSTRAINT [ck_cs_lead_positive]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_cs_price_positive]') AND parent_object_id = OBJECT_ID(N'[master].[component_suppliers]'))
ALTER TABLE [master].[component_suppliers]  WITH CHECK ADD  CONSTRAINT [ck_cs_price_positive] CHECK  (([last_price_eur] IS NULL OR [last_price_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_cs_price_positive]') AND parent_object_id = OBJECT_ID(N'[master].[component_suppliers]'))
ALTER TABLE [master].[component_suppliers] CHECK CONSTRAINT [ck_cs_price_positive]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_cs_quality_range]') AND parent_object_id = OBJECT_ID(N'[master].[component_suppliers]'))
ALTER TABLE [master].[component_suppliers]  WITH CHECK ADD  CONSTRAINT [ck_cs_quality_range] CHECK  (([quality_score] IS NULL OR [quality_score]>=(0) AND [quality_score]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_cs_quality_range]') AND parent_object_id = OBJECT_ID(N'[master].[component_suppliers]'))
ALTER TABLE [master].[component_suppliers] CHECK CONSTRAINT [ck_cs_quality_range]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[tr_component_suppliers_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_component_suppliers_audit] ON [master].[component_suppliers]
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
        VALUES (''component_suppliers'', ''master'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [master].[component_suppliers] ENABLE TRIGGER [tr_component_suppliers_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[TR_component_suppliers_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [master].[TR_component_suppliers_modified_at] ON [master].[component_suppliers] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [master].[component_suppliers] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [master].[component_suppliers] ENABLE TRIGGER [TR_component_suppliers_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[trg_audit_master_component_suppliers]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_master_component_suppliers] ON [master].[component_suppliers]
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
                    ''master.component_suppliers'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [master].[component_suppliers] ENABLE TRIGGER [trg_audit_master_component_suppliers]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[consumable_batches]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[consumable_batches](
	[batch_id] [uniqueidentifier] NOT NULL,
	[consumable_code] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[sub_type] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[manufacturer_batch_code] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[purchase_order_id] [uniqueidentifier] NULL,
	[received_at] [datetime2](7) NOT NULL,
	[received_quantity] [decimal](18, 4) NOT NULL,
	[consumption_unit] [nvarchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[current_stock] [decimal](18, 4) NOT NULL,
	[lifecycle_status] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[opened_at] [datetime2](7) NULL,
	[exhausted_at] [datetime2](7) NULL,
	[expires_at] [datetime2](7) NULL,
	[shelf_life_after_open_days] [int] NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[row_version] [timestamp] NOT NULL,
 CONSTRAINT [PK_consumable_batches] PRIMARY KEY CLUSTERED 
(
	[batch_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[consumable_batches]') AND name = N'IX_consumable_batches_code')
CREATE NONCLUSTERED INDEX [IX_consumable_batches_code] ON [master].[consumable_batches]
(
	[consumable_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[consumable_batches]') AND name = N'IX_consumable_batches_company_status')
CREATE NONCLUSTERED INDEX [IX_consumable_batches_company_status] ON [master].[consumable_batches]
(
	[company_id] ASC,
	[lifecycle_status] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_consumable_batches_pk]') AND type = 'D')
BEGIN
ALTER TABLE [master].[consumable_batches] ADD  CONSTRAINT [DF_consumable_batches_pk]  DEFAULT (newsequentialid()) FOR [batch_id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_consumable_batches_received_at]') AND type = 'D')
BEGIN
ALTER TABLE [master].[consumable_batches] ADD  CONSTRAINT [DF_consumable_batches_received_at]  DEFAULT (sysutcdatetime()) FOR [received_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_consumable_batches_status]') AND type = 'D')
BEGIN
ALTER TABLE [master].[consumable_batches] ADD  CONSTRAINT [DF_consumable_batches_status]  DEFAULT ('recibido') FOR [lifecycle_status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_consumable_batches_created_at]') AND type = 'D')
BEGIN
ALTER TABLE [master].[consumable_batches] ADD  CONSTRAINT [DF_consumable_batches_created_at]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_consumable_batches_exhausted_coherence]') AND parent_object_id = OBJECT_ID(N'[master].[consumable_batches]'))
ALTER TABLE [master].[consumable_batches]  WITH CHECK ADD  CONSTRAINT [CK_consumable_batches_exhausted_coherence] CHECK  (([exhausted_at] IS NULL OR ([lifecycle_status]='caducado' OR [lifecycle_status]='agotado')))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_consumable_batches_exhausted_coherence]') AND parent_object_id = OBJECT_ID(N'[master].[consumable_batches]'))
ALTER TABLE [master].[consumable_batches] CHECK CONSTRAINT [CK_consumable_batches_exhausted_coherence]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_consumable_batches_opened_after_received]') AND parent_object_id = OBJECT_ID(N'[master].[consumable_batches]'))
ALTER TABLE [master].[consumable_batches]  WITH CHECK ADD  CONSTRAINT [CK_consumable_batches_opened_after_received] CHECK  (([opened_at] IS NULL OR [opened_at]>=[received_at]))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_consumable_batches_opened_after_received]') AND parent_object_id = OBJECT_ID(N'[master].[consumable_batches]'))
ALTER TABLE [master].[consumable_batches] CHECK CONSTRAINT [CK_consumable_batches_opened_after_received]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_consumable_batches_rcv_qty]') AND parent_object_id = OBJECT_ID(N'[master].[consumable_batches]'))
ALTER TABLE [master].[consumable_batches]  WITH CHECK ADD  CONSTRAINT [CK_consumable_batches_rcv_qty] CHECK  (([received_quantity]>(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_consumable_batches_rcv_qty]') AND parent_object_id = OBJECT_ID(N'[master].[consumable_batches]'))
ALTER TABLE [master].[consumable_batches] CHECK CONSTRAINT [CK_consumable_batches_rcv_qty]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_consumable_batches_shelf_life]') AND parent_object_id = OBJECT_ID(N'[master].[consumable_batches]'))
ALTER TABLE [master].[consumable_batches]  WITH CHECK ADD  CONSTRAINT [CK_consumable_batches_shelf_life] CHECK  (([shelf_life_after_open_days] IS NULL OR [shelf_life_after_open_days]>(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_consumable_batches_shelf_life]') AND parent_object_id = OBJECT_ID(N'[master].[consumable_batches]'))
ALTER TABLE [master].[consumable_batches] CHECK CONSTRAINT [CK_consumable_batches_shelf_life]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_consumable_batches_status]') AND parent_object_id = OBJECT_ID(N'[master].[consumable_batches]'))
ALTER TABLE [master].[consumable_batches]  WITH CHECK ADD  CONSTRAINT [CK_consumable_batches_status] CHECK  (([lifecycle_status]='caducado' OR [lifecycle_status]='agotado' OR [lifecycle_status]='abierto' OR [lifecycle_status]='recibido'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_consumable_batches_status]') AND parent_object_id = OBJECT_ID(N'[master].[consumable_batches]'))
ALTER TABLE [master].[consumable_batches] CHECK CONSTRAINT [CK_consumable_batches_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_consumable_batches_stock_nn]') AND parent_object_id = OBJECT_ID(N'[master].[consumable_batches]'))
ALTER TABLE [master].[consumable_batches]  WITH CHECK ADD  CONSTRAINT [CK_consumable_batches_stock_nn] CHECK  (([current_stock]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_consumable_batches_stock_nn]') AND parent_object_id = OBJECT_ID(N'[master].[consumable_batches]'))
ALTER TABLE [master].[consumable_batches] CHECK CONSTRAINT [CK_consumable_batches_stock_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_consumable_batches_subtype]') AND parent_object_id = OBJECT_ID(N'[master].[consumable_batches]'))
ALTER TABLE [master].[consumable_batches]  WITH CHECK ADD  CONSTRAINT [CK_consumable_batches_subtype] CHECK  (([sub_type]='indirecto' OR [sub_type]='directo'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_consumable_batches_subtype]') AND parent_object_id = OBJECT_ID(N'[master].[consumable_batches]'))
ALTER TABLE [master].[consumable_batches] CHECK CONSTRAINT [CK_consumable_batches_subtype]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_consumable_batches_trazabilidad]') AND parent_object_id = OBJECT_ID(N'[master].[consumable_batches]'))
ALTER TABLE [master].[consumable_batches]  WITH CHECK ADD  CONSTRAINT [CK_consumable_batches_trazabilidad] CHECK  (([sub_type]='directo' AND [manufacturer_batch_code] IS NOT NULL OR [sub_type]='indirecto' AND [purchase_order_id] IS NOT NULL))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_consumable_batches_trazabilidad]') AND parent_object_id = OBJECT_ID(N'[master].[consumable_batches]'))
ALTER TABLE [master].[consumable_batches] CHECK CONSTRAINT [CK_consumable_batches_trazabilidad]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[tr_paveros_consumable_opened]'))
EXEC dbo.sp_executesql @statement = N'
CREATE TRIGGER [master].[tr_paveros_consumable_opened]
ON [master].[consumable_batches]
AFTER UPDATE
AS
/*
  Trigger PaverOS V006 Sprint 1.6 â€” DecisiÃ³n 8 ADR-004.
  Cuando opened_at cambia de NULL a NOT NULL en un lote de consumibles:
    - Actualiza lifecycle_status a ''abierto'' si aÃºn estaba en ''recibido''
    - No actÃºa si el lote ya estÃ¡ ''agotado'' o ''caducado''
  Garantiza transiciÃ³n de estado automÃ¡tica sin intervenciÃ³n del usuario.
  RAISERROR: string literal Ãºnica, sin concatenaciÃ³n + (lecciÃ³n V001-V005).
*/
BEGIN
    SET NOCOUNT ON;

    -- Solo actuar si hay filas donde opened_at pasÃ³ de NULL a NOT NULL
    IF NOT EXISTS (
        SELECT 1
        FROM inserted i
        JOIN deleted d ON d.batch_id = i.batch_id
        WHERE d.opened_at IS NULL
          AND i.opened_at IS NOT NULL
    )
        RETURN;

    -- Actualizar status a ''abierto'' para los lotes reciÃ©n abiertos
    -- Solo si aÃºn estaban en ''recibido'' (no sobreescribir estados mÃ¡s avanzados)
    UPDATE master.consumable_batches
    SET lifecycle_status = ''abierto''
    WHERE batch_id IN (
        SELECT i.batch_id
        FROM inserted i
        JOIN deleted d ON d.batch_id = i.batch_id
        WHERE d.opened_at IS NULL
          AND i.opened_at IS NOT NULL
          AND i.lifecycle_status = ''recibido''
    );

    PRINT CONCAT(''[tr_paveros_consumable_opened] Lotes marcados como abierto: '', @@ROWCOUNT);
END;
' 
GO
ALTER TABLE [master].[consumable_batches] ENABLE TRIGGER [tr_paveros_consumable_opened]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[trg_audit_master_consumable_batches]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [master].[trg_audit_master_consumable_batches] ON [master].[consumable_batches]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''master.consumable_batches'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [master].[consumable_batches] ENABLE TRIGGER [trg_audit_master_consumable_batches]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[consumable_movements]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[consumable_movements](
	[movement_id] [uniqueidentifier] NOT NULL,
	[batch_id] [uniqueidentifier] NOT NULL,
	[movement_type] [nvarchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[quantity] [decimal](18, 4) NOT NULL,
	[used_in_die_id] [uniqueidentifier] NULL,
	[work_order_id] [uniqueidentifier] NULL,
	[occurred_at] [datetime2](7) NOT NULL,
	[occurred_by] [uniqueidentifier] NOT NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [PK_consumable_movements] PRIMARY KEY CLUSTERED 
(
	[movement_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[consumable_movements]') AND name = N'IX_consumable_movements_batch')
CREATE NONCLUSTERED INDEX [IX_consumable_movements_batch] ON [master].[consumable_movements]
(
	[batch_id] ASC,
	[occurred_at] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[consumable_movements]') AND name = N'IX_consumable_movements_die')
CREATE NONCLUSTERED INDEX [IX_consumable_movements_die] ON [master].[consumable_movements]
(
	[used_in_die_id] ASC
)
WHERE ([used_in_die_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_consumable_movements_pk]') AND type = 'D')
BEGIN
ALTER TABLE [master].[consumable_movements] ADD  CONSTRAINT [DF_consumable_movements_pk]  DEFAULT (newsequentialid()) FOR [movement_id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_consumable_movements_occurred_at]') AND type = 'D')
BEGIN
ALTER TABLE [master].[consumable_movements] ADD  CONSTRAINT [DF_consumable_movements_occurred_at]  DEFAULT (sysutcdatetime()) FOR [occurred_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_consumable_movements_batch]') AND parent_object_id = OBJECT_ID(N'[master].[consumable_movements]'))
ALTER TABLE [master].[consumable_movements]  WITH CHECK ADD  CONSTRAINT [FK_consumable_movements_batch] FOREIGN KEY([batch_id])
REFERENCES [master].[consumable_batches] ([batch_id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_consumable_movements_batch]') AND parent_object_id = OBJECT_ID(N'[master].[consumable_movements]'))
ALTER TABLE [master].[consumable_movements] CHECK CONSTRAINT [FK_consumable_movements_batch]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_consumable_movements_qty]') AND parent_object_id = OBJECT_ID(N'[master].[consumable_movements]'))
ALTER TABLE [master].[consumable_movements]  WITH CHECK ADD  CONSTRAINT [CK_consumable_movements_qty] CHECK  (([quantity]>(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_consumable_movements_qty]') AND parent_object_id = OBJECT_ID(N'[master].[consumable_movements]'))
ALTER TABLE [master].[consumable_movements] CHECK CONSTRAINT [CK_consumable_movements_qty]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_consumable_movements_type]') AND parent_object_id = OBJECT_ID(N'[master].[consumable_movements]'))
ALTER TABLE [master].[consumable_movements]  WITH CHECK ADD  CONSTRAINT [CK_consumable_movements_type] CHECK  (([movement_type]='adjust' OR [movement_type]='out' OR [movement_type]='in'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_consumable_movements_type]') AND parent_object_id = OBJECT_ID(N'[master].[consumable_movements]'))
ALTER TABLE [master].[consumable_movements] CHECK CONSTRAINT [CK_consumable_movements_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[tr_paveros_prevent_use_of_expired]'))
EXEC dbo.sp_executesql @statement = N'
CREATE TRIGGER [master].[tr_paveros_prevent_use_of_expired]
ON [master].[consumable_movements]
INSTEAD OF INSERT
AS
/*
  Trigger INSTEAD OF INSERT PaverOS V006 Sprint 1.6.
  DecisiÃ³n 8 ADR-004: bloquea uso (out) de consumibles caducados.
  Norma "Error Cero" PaverOS: imposible registrar consumo de lote caducado.

  LÃ³gica:
    1. Detecta si alguna fila a insertar es movement_type=''out'' y el batch estÃ¡
       en lifecycle_status=''caducado''
    2. Si sÃ­ â†’ RAISERROR + RETURN (no inserta nada del lote)
    3. Si no â†’ realiza el INSERT normal

  RAISERROR: string literal Ãºnica, sin concatenaciÃ³n + (lecciÃ³n V001-V005)
  INSTEAD OF: ''deleted'' vacÃ­o â€” ''inserted'' contiene los valores intentados.
*/
BEGIN
    SET NOCOUNT ON;

    -- Detectar intento de salida (''out'') de lote caducado
    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN master.consumable_batches cb ON cb.batch_id = i.batch_id
        WHERE i.movement_type = ''out''
          AND cb.lifecycle_status = ''caducado''
    )
    BEGIN
        RAISERROR(N''[PaverOS BLOQUEO] V006 DecisiÃ³n 8: Intento de consumo de lote caducado bloqueado. No se puede registrar salida de un consumible con estado caducado. Verificar el lote seleccionado y contactar con Calidad.'', 16, 1);
        RETURN;
    END

    -- Detectar intento de salida (''out'') de lote agotado
    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN master.consumable_batches cb ON cb.batch_id = i.batch_id
        WHERE i.movement_type = ''out''
          AND cb.lifecycle_status = ''agotado''
    )
    BEGIN
        RAISERROR(N''[PaverOS BLOQUEO] V006: Intento de consumo de lote agotado bloqueado. El lote no tiene stock disponible. Verificar stock actual o seleccionar otro lote.'', 16, 1);
        RETURN;
    END

    -- Todo OK: realizar INSERT normal
    INSERT INTO master.consumable_movements (
        movement_id,
        batch_id,
        movement_type,
        quantity,
        used_in_die_id,
        work_order_id,
        occurred_at,
        occurred_by,
        notes
    )
    SELECT
        ISNULL(movement_id, NEWID()),
        batch_id,
        movement_type,
        quantity,
        used_in_die_id,
        work_order_id,
        ISNULL(occurred_at, SYSUTCDATETIME()),
        occurred_by,
        notes
    FROM inserted;
END;
' 
GO
ALTER TABLE [master].[consumable_movements] ENABLE TRIGGER [tr_paveros_prevent_use_of_expired]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[csr_requirements]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[csr_requirements](
	[id] [uniqueidentifier] NOT NULL,
	[requirement_code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[customer_id] [uniqueidentifier] NULL,
	[customer_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[norm_reference] [varchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[title] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[requirement_type] [varchar](40) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[severity] [varchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[effective_from] [date] NULL,
	[effective_until] [date] NULL,
	[review_frequency_days] [int] NULL,
	[last_review_date] [date] NULL,
	[compliance_evidence] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_by] [uniqueidentifier] NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [PK_csr_requirements] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_csr_requirements_code] UNIQUE NONCLUSTERED 
(
	[requirement_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[csr_requirements]') AND name = N'IX_csr_requirements_customer')
CREATE NONCLUSTERED INDEX [IX_csr_requirements_customer] ON [master].[csr_requirements]
(
	[customer_id] ASC,
	[is_active] ASC
)
INCLUDE([requirement_code],[severity],[requirement_type]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[csr_requirements]') AND name = N'IX_csr_requirements_severity_type')
CREATE NONCLUSTERED INDEX [IX_csr_requirements_severity_type] ON [master].[csr_requirements]
(
	[severity] ASC,
	[requirement_type] ASC,
	[is_active] ASC
)
INCLUDE([requirement_code],[customer_name],[title]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[csr_requirements]') AND name = N'IX_master_csr_requirements_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_master_csr_requirements_company_id_fk] ON [master].[csr_requirements]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[csr_requirements]') AND name = N'IX_master_csr_requirements_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_master_csr_requirements_created_by_fk] ON [master].[csr_requirements]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[csr_requirements]') AND name = N'IX_master_csr_requirements_modified_by_fk')
CREATE NONCLUSTERED INDEX [IX_master_csr_requirements_modified_by_fk] ON [master].[csr_requirements]
(
	[modified_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__csr_requirem__id__735FCD31]') AND type = 'D')
BEGIN
ALTER TABLE [master].[csr_requirements] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_csr_req_active]') AND type = 'D')
BEGIN
ALTER TABLE [master].[csr_requirements] ADD  CONSTRAINT [DF_csr_req_active]  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_csr_req_created_at]') AND type = 'D')
BEGIN
ALTER TABLE [master].[csr_requirements] ADD  CONSTRAINT [DF_csr_req_created_at]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_csr_req_modified_at]') AND type = 'D')
BEGIN
ALTER TABLE [master].[csr_requirements] ADD  CONSTRAINT [DF_csr_req_modified_at]  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_csr_req_demo]') AND type = 'D')
BEGIN
ALTER TABLE [master].[csr_requirements] ADD  CONSTRAINT [DF_csr_req_demo]  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_csr_customer]') AND parent_object_id = OBJECT_ID(N'[master].[csr_requirements]'))
ALTER TABLE [master].[csr_requirements]  WITH CHECK ADD  CONSTRAINT [FK_csr_customer] FOREIGN KEY([customer_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_csr_customer]') AND parent_object_id = OBJECT_ID(N'[master].[csr_requirements]'))
ALTER TABLE [master].[csr_requirements] CHECK CONSTRAINT [FK_csr_customer]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_csr_req_company]') AND parent_object_id = OBJECT_ID(N'[master].[csr_requirements]'))
ALTER TABLE [master].[csr_requirements]  WITH CHECK ADD  CONSTRAINT [FK_csr_req_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_csr_req_company]') AND parent_object_id = OBJECT_ID(N'[master].[csr_requirements]'))
ALTER TABLE [master].[csr_requirements] CHECK CONSTRAINT [FK_csr_req_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_csr_req_created_by]') AND parent_object_id = OBJECT_ID(N'[master].[csr_requirements]'))
ALTER TABLE [master].[csr_requirements]  WITH CHECK ADD  CONSTRAINT [FK_csr_req_created_by] FOREIGN KEY([created_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_csr_req_created_by]') AND parent_object_id = OBJECT_ID(N'[master].[csr_requirements]'))
ALTER TABLE [master].[csr_requirements] CHECK CONSTRAINT [FK_csr_req_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_csr_req_modified_by]') AND parent_object_id = OBJECT_ID(N'[master].[csr_requirements]'))
ALTER TABLE [master].[csr_requirements]  WITH CHECK ADD  CONSTRAINT [FK_csr_req_modified_by] FOREIGN KEY([modified_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_csr_req_modified_by]') AND parent_object_id = OBJECT_ID(N'[master].[csr_requirements]'))
ALTER TABLE [master].[csr_requirements] CHECK CONSTRAINT [FK_csr_req_modified_by]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_csr_req_type]') AND parent_object_id = OBJECT_ID(N'[master].[csr_requirements]'))
ALTER TABLE [master].[csr_requirements]  WITH CHECK ADD  CONSTRAINT [CK_csr_req_type] CHECK  (([requirement_type]='other' OR [requirement_type]='sustainability' OR [requirement_type]='compliance' OR [requirement_type]='traceability' OR [requirement_type]='packaging' OR [requirement_type]='testing' OR [requirement_type]='documentation' OR [requirement_type]='process'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_csr_req_type]') AND parent_object_id = OBJECT_ID(N'[master].[csr_requirements]'))
ALTER TABLE [master].[csr_requirements] CHECK CONSTRAINT [CK_csr_req_type]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_csr_severity]') AND parent_object_id = OBJECT_ID(N'[master].[csr_requirements]'))
ALTER TABLE [master].[csr_requirements]  WITH CHECK ADD  CONSTRAINT [CK_csr_severity] CHECK  (([severity]='optional' OR [severity]='recommended' OR [severity]='strong' OR [severity]='mandatory'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_csr_severity]') AND parent_object_id = OBJECT_ID(N'[master].[csr_requirements]'))
ALTER TABLE [master].[csr_requirements] CHECK CONSTRAINT [CK_csr_severity]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[trg_audit_master_csr_requirements]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [master].[trg_audit_master_csr_requirements] ON [master].[csr_requirements]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''master.csr_requirements'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [master].[csr_requirements] ENABLE TRIGGER [trg_audit_master_csr_requirements]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[currencies]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[currencies](
	[id] [uniqueidentifier] NOT NULL,
	[code] [char](3) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[name] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[symbol] [varchar](5) COLLATE Modern_Spanish_CI_AS NULL,
	[is_base] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[modified_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
 CONSTRAINT [pk_currencies] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_currencies_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[currencies]') AND name = N'IX_currencies_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_currencies_created_by_fk] ON [master].[currencies]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__currencies__id__2CF2ADDF]') AND type = 'D')
BEGIN
ALTER TABLE [master].[currencies] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__currencie__is_ba__2DE6D218]') AND type = 'D')
BEGIN
ALTER TABLE [master].[currencies] ADD  DEFAULT ((0)) FOR [is_base]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__currencie__creat__2EDAF651]') AND type = 'D')
BEGIN
ALTER TABLE [master].[currencies] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__currencie__modif__2FCF1A8A]') AND type = 'D')
BEGIN
ALTER TABLE [master].[currencies] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__currencie__is_ac__30C33EC3]') AND type = 'D')
BEGIN
ALTER TABLE [master].[currencies] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_currencies_created_by]') AND parent_object_id = OBJECT_ID(N'[master].[currencies]'))
ALTER TABLE [master].[currencies]  WITH CHECK ADD  CONSTRAINT [FK_currencies_created_by] FOREIGN KEY([created_by])
REFERENCES [dome_iam].[users] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_currencies_created_by]') AND parent_object_id = OBJECT_ID(N'[master].[currencies]'))
ALTER TABLE [master].[currencies] CHECK CONSTRAINT [FK_currencies_created_by]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[tr_currencies_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_currencies_audit] ON [master].[currencies]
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
        VALUES (''currencies'', ''master'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [master].[currencies] ENABLE TRIGGER [tr_currencies_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[TR_currencies_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [master].[TR_currencies_modified_at] ON [master].[currencies] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [master].[currencies] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [master].[currencies] ENABLE TRIGGER [TR_currencies_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[trg_audit_master_currencies]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_master_currencies] ON [master].[currencies]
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
                    ''master.currencies'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [master].[currencies] ENABLE TRIGGER [trg_audit_master_currencies]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[departments]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[departments](
	[id] [uniqueidentifier] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[department_code] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[department_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[department_type] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[parent_department_id] [uniqueidentifier] NULL,
	[cost_center] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[head_staff_id] [uniqueidentifier] NULL,
	[description] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[modified_by] [uniqueidentifier] NULL,
	[department_type_id] [uniqueidentifier] NULL,
 CONSTRAINT [PK_departments] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_departments_company_code] UNIQUE NONCLUSTERED 
(
	[company_id] ASC,
	[department_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[departments]') AND name = N'IX_departments_company')
CREATE NONCLUSTERED INDEX [IX_departments_company] ON [master].[departments]
(
	[company_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[departments]') AND name = N'IX_departments_head_staff_id_fk')
CREATE NONCLUSTERED INDEX [IX_departments_head_staff_id_fk] ON [master].[departments]
(
	[head_staff_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[departments]') AND name = N'IX_departments_parent_department_id_fk')
CREATE NONCLUSTERED INDEX [IX_departments_parent_department_id_fk] ON [master].[departments]
(
	[parent_department_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[departments]') AND name = N'IX_departments_type')
CREATE NONCLUSTERED INDEX [IX_departments_type] ON [master].[departments]
(
	[department_type] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_dept_id]') AND type = 'D')
BEGIN
ALTER TABLE [master].[departments] ADD  CONSTRAINT [DF_dept_id]  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_dept_active]') AND type = 'D')
BEGIN
ALTER TABLE [master].[departments] ADD  CONSTRAINT [DF_dept_active]  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_dept_created]') AND type = 'D')
BEGIN
ALTER TABLE [master].[departments] ADD  CONSTRAINT [DF_dept_created]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_dept_modified]') AND type = 'D')
BEGIN
ALTER TABLE [master].[departments] ADD  CONSTRAINT [DF_dept_modified]  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_departments_company]') AND parent_object_id = OBJECT_ID(N'[master].[departments]'))
ALTER TABLE [master].[departments]  WITH CHECK ADD  CONSTRAINT [FK_departments_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_departments_company]') AND parent_object_id = OBJECT_ID(N'[master].[departments]'))
ALTER TABLE [master].[departments] CHECK CONSTRAINT [FK_departments_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_departments_head]') AND parent_object_id = OBJECT_ID(N'[master].[departments]'))
ALTER TABLE [master].[departments]  WITH CHECK ADD  CONSTRAINT [FK_departments_head] FOREIGN KEY([head_staff_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_departments_head]') AND parent_object_id = OBJECT_ID(N'[master].[departments]'))
ALTER TABLE [master].[departments] CHECK CONSTRAINT [FK_departments_head]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_departments_parent]') AND parent_object_id = OBJECT_ID(N'[master].[departments]'))
ALTER TABLE [master].[departments]  WITH CHECK ADD  CONSTRAINT [FK_departments_parent] FOREIGN KEY([parent_department_id])
REFERENCES [master].[departments] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_departments_parent]') AND parent_object_id = OBJECT_ID(N'[master].[departments]'))
ALTER TABLE [master].[departments] CHECK CONSTRAINT [FK_departments_parent]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_departments_type]') AND parent_object_id = OBJECT_ID(N'[master].[departments]'))
ALTER TABLE [master].[departments]  WITH CHECK ADD  CONSTRAINT [CK_departments_type] CHECK  (([department_type]='ofertas' OR [department_type]='gesim' OR [department_type]='matriceria' OR [department_type]='soporte_tecnico' OR [department_type]='direccion' OR [department_type]='finanzas' OR [department_type]='comercial' OR [department_type]='ingenieria' OR [department_type]='logistica' OR [department_type]='it' OR [department_type]='rrhh' OR [department_type]='mantenimiento' OR [department_type]='compras' OR [department_type]='calidad' OR [department_type]='produccion'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_departments_type]') AND parent_object_id = OBJECT_ID(N'[master].[departments]'))
ALTER TABLE [master].[departments] CHECK CONSTRAINT [CK_departments_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[TR_departments_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [master].[TR_departments_modified_at] ON [master].[departments] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [master].[departments] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [master].[departments] ENABLE TRIGGER [TR_departments_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[trg_audit_master_departments]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [master].[trg_audit_master_departments] ON [master].[departments]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''master.departments'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [master].[departments] ENABLE TRIGGER [trg_audit_master_departments]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[document_entity_types]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[document_entity_types](
	[id] [smallint] IDENTITY(1,1) NOT NULL,
	[name] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
 CONSTRAINT [pk_document_entity_types] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_document_entity_types_name] UNIQUE NONCLUSTERED 
(
	[name] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[df_det_is_active]') AND type = 'D')
BEGIN
ALTER TABLE [master].[document_entity_types] ADD  CONSTRAINT [df_det_is_active]  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[df_det_created_at]') AND type = 'D')
BEGIN
ALTER TABLE [master].[document_entity_types] ADD  CONSTRAINT [df_det_created_at]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[entity_images]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[entity_images](
	[id] [uniqueidentifier] NOT NULL,
	[entity_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[entity_id] [uniqueidentifier] NOT NULL,
	[image_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[file_path] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[file_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[file_size_bytes] [bigint] NULL,
	[mime_type] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[is_primary] [bit] NOT NULL,
	[description] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[sort_order] [int] NOT NULL,
	[sha256_hash] [char](64) COLLATE Modern_Spanish_CI_AS NULL,
	[uploaded_by] [uniqueidentifier] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [pk_entity_images] PRIMARY KEY CLUSTERED 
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
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[entity_images]') AND name = N'ix_ei_entity')
CREATE NONCLUSTERED INDEX [ix_ei_entity] ON [master].[entity_images]
(
	[entity_type] ASC,
	[entity_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[entity_images]') AND name = N'IX_entity_images_uploaded_by')
CREATE NONCLUSTERED INDEX [IX_entity_images_uploaded_by] ON [master].[entity_images]
(
	[uploaded_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__entity_image__id__0E990F48]') AND type = 'D')
BEGIN
ALTER TABLE [master].[entity_images] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__entity_im__image__0F8D3381]') AND type = 'D')
BEGIN
ALTER TABLE [master].[entity_images] ADD  DEFAULT ('foto') FOR [image_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__entity_im__is_pr__108157BA]') AND type = 'D')
BEGIN
ALTER TABLE [master].[entity_images] ADD  DEFAULT ((0)) FOR [is_primary]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__entity_im__sort___11757BF3]') AND type = 'D')
BEGIN
ALTER TABLE [master].[entity_images] ADD  DEFAULT ((0)) FOR [sort_order]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__entity_im__creat__1269A02C]') AND type = 'D')
BEGIN
ALTER TABLE [master].[entity_images] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__entity_im__is_ac__135DC465]') AND type = 'D')
BEGIN
ALTER TABLE [master].[entity_images] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__entity_im__modif__6391E30E]') AND type = 'D')
BEGIN
ALTER TABLE [master].[entity_images] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[fk_ei_uploaded_by]') AND parent_object_id = OBJECT_ID(N'[master].[entity_images]'))
ALTER TABLE [master].[entity_images]  WITH CHECK ADD  CONSTRAINT [fk_ei_uploaded_by] FOREIGN KEY([uploaded_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[fk_ei_uploaded_by]') AND parent_object_id = OBJECT_ID(N'[master].[entity_images]'))
ALTER TABLE [master].[entity_images] CHECK CONSTRAINT [fk_ei_uploaded_by]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_ei_entity_type]') AND parent_object_id = OBJECT_ID(N'[master].[entity_images]'))
ALTER TABLE [master].[entity_images]  WITH CHECK ADD  CONSTRAINT [ck_ei_entity_type] CHECK  (([entity_type]='otro' OR [entity_type]='proveedor' OR [entity_type]='componente_normalizado' OR [entity_type]='instancia' OR [entity_type]='maquina' OR [entity_type]='pieza' OR [entity_type]='componente' OR [entity_type]='troquel'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_ei_entity_type]') AND parent_object_id = OBJECT_ID(N'[master].[entity_images]'))
ALTER TABLE [master].[entity_images] CHECK CONSTRAINT [ck_ei_entity_type]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_ei_image_type]') AND parent_object_id = OBJECT_ID(N'[master].[entity_images]'))
ALTER TABLE [master].[entity_images]  WITH CHECK ADD  CONSTRAINT [ck_ei_image_type] CHECK  (([image_type]='otro' OR [image_type]='miniatura' OR [image_type]='esquema' OR [image_type]='plano' OR [image_type]='render_3d' OR [image_type]='foto'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_ei_image_type]') AND parent_object_id = OBJECT_ID(N'[master].[entity_images]'))
ALTER TABLE [master].[entity_images] CHECK CONSTRAINT [ck_ei_image_type]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_ei_size_positive]') AND parent_object_id = OBJECT_ID(N'[master].[entity_images]'))
ALTER TABLE [master].[entity_images]  WITH CHECK ADD  CONSTRAINT [ck_ei_size_positive] CHECK  (([file_size_bytes] IS NULL OR [file_size_bytes]>(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_ei_size_positive]') AND parent_object_id = OBJECT_ID(N'[master].[entity_images]'))
ALTER TABLE [master].[entity_images] CHECK CONSTRAINT [ck_ei_size_positive]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_entity_images_entity_id_uuid_or_null]') AND parent_object_id = OBJECT_ID(N'[master].[entity_images]'))
ALTER TABLE [master].[entity_images]  WITH CHECK ADD  CONSTRAINT [CK_entity_images_entity_id_uuid_or_null] CHECK  (([entity_id] IS NULL OR [entity_id]<>'00000000-0000-0000-0000-000000000000'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_entity_images_entity_id_uuid_or_null]') AND parent_object_id = OBJECT_ID(N'[master].[entity_images]'))
ALTER TABLE [master].[entity_images] CHECK CONSTRAINT [CK_entity_images_entity_id_uuid_or_null]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[tr_entity_images_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_entity_images_audit] ON [master].[entity_images]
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
        VALUES (''entity_images'', ''master'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [master].[entity_images] ENABLE TRIGGER [tr_entity_images_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[TR_entity_images_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [master].[TR_entity_images_modified_at] ON [master].[entity_images] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [master].[entity_images] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [master].[entity_images] ENABLE TRIGGER [TR_entity_images_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[trg_audit_master_entity_images]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_master_entity_images] ON [master].[entity_images]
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
                    ''master.entity_images'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [master].[entity_images] ENABLE TRIGGER [trg_audit_master_entity_images]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[epd_library]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[epd_library](
	[id] [uniqueidentifier] NOT NULL,
	[supplier_id] [uniqueidentifier] NULL,
	[material_id] [uniqueidentifier] NULL,
	[epd_program_operator] [varchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[epd_registration_number] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[pcf_value_kg_per_kg] [decimal](8, 4) NOT NULL,
	[pcf_method] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[valid_from] [date] NOT NULL,
	[valid_until] [date] NULL,
	[document_url] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
 CONSTRAINT [PK_epd_library] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_epd_registration_number] UNIQUE NONCLUSTERED 
(
	[epd_registration_number] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[epd_library]') AND name = N'IX_epd_library_material_active')
CREATE NONCLUSTERED INDEX [IX_epd_library_material_active] ON [master].[epd_library]
(
	[material_id] ASC,
	[is_active] ASC
)
INCLUDE([pcf_value_kg_per_kg],[valid_from],[valid_until]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[epd_library]') AND name = N'IX_epd_library_supplier_active')
CREATE NONCLUSTERED INDEX [IX_epd_library_supplier_active] ON [master].[epd_library]
(
	[supplier_id] ASC,
	[is_active] ASC
)
WHERE ([supplier_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__epd_library__id__7A0CCAC0]') AND type = 'D')
BEGIN
ALTER TABLE [master].[epd_library] ADD  DEFAULT (newid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__epd_libra__is_ac__7B00EEF9]') AND type = 'D')
BEGIN
ALTER TABLE [master].[epd_library] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__epd_libra__creat__7BF51332]') AND type = 'D')
BEGIN
ALTER TABLE [master].[epd_library] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_epd_material]') AND parent_object_id = OBJECT_ID(N'[master].[epd_library]'))
ALTER TABLE [master].[epd_library]  WITH CHECK ADD  CONSTRAINT [FK_epd_material] FOREIGN KEY([material_id])
REFERENCES [master].[materials] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_epd_material]') AND parent_object_id = OBJECT_ID(N'[master].[epd_library]'))
ALTER TABLE [master].[epd_library] CHECK CONSTRAINT [FK_epd_material]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_epd_supplier]') AND parent_object_id = OBJECT_ID(N'[master].[epd_library]'))
ALTER TABLE [master].[epd_library]  WITH CHECK ADD  CONSTRAINT [FK_epd_supplier] FOREIGN KEY([supplier_id])
REFERENCES [master].[suppliers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_epd_supplier]') AND parent_object_id = OBJECT_ID(N'[master].[epd_library]'))
ALTER TABLE [master].[epd_library] CHECK CONSTRAINT [FK_epd_supplier]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_epd_pcf_method]') AND parent_object_id = OBJECT_ID(N'[master].[epd_library]'))
ALTER TABLE [master].[epd_library]  WITH CHECK ADD  CONSTRAINT [CK_epd_pcf_method] CHECK  (([pcf_method]='proxy' OR [pcf_method]='calculated' OR [pcf_method]='sector_specific' OR [pcf_method]='EN_15804' OR [pcf_method]='ISO_14067'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_epd_pcf_method]') AND parent_object_id = OBJECT_ID(N'[master].[epd_library]'))
ALTER TABLE [master].[epd_library] CHECK CONSTRAINT [CK_epd_pcf_method]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_epd_pcf_positive]') AND parent_object_id = OBJECT_ID(N'[master].[epd_library]'))
ALTER TABLE [master].[epd_library]  WITH CHECK ADD  CONSTRAINT [CK_epd_pcf_positive] CHECK  (([pcf_value_kg_per_kg]>(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_epd_pcf_positive]') AND parent_object_id = OBJECT_ID(N'[master].[epd_library]'))
ALTER TABLE [master].[epd_library] CHECK CONSTRAINT [CK_epd_pcf_positive]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_epd_valid_range]') AND parent_object_id = OBJECT_ID(N'[master].[epd_library]'))
ALTER TABLE [master].[epd_library]  WITH CHECK ADD  CONSTRAINT [CK_epd_valid_range] CHECK  (([valid_until] IS NULL OR [valid_until]>[valid_from]))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_epd_valid_range]') AND parent_object_id = OBJECT_ID(N'[master].[epd_library]'))
ALTER TABLE [master].[epd_library] CHECK CONSTRAINT [CK_epd_valid_range]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[equipment_assignments]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[equipment_assignments](
	[id] [uniqueidentifier] NOT NULL,
	[staff_id] [uniqueidentifier] NOT NULL,
	[machine_id] [uniqueidentifier] NOT NULL,
	[assignment_type] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[assigned_at] [datetime2](7) NOT NULL,
	[returned_at] [datetime2](7) NULL,
	[monthly_cost_eur] [decimal](12, 2) NULL,
	[is_active] [bit] NOT NULL,
 CONSTRAINT [PK_equipment_assignments] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_equipment_assignments_id]') AND type = 'D')
BEGIN
ALTER TABLE [master].[equipment_assignments] ADD  CONSTRAINT [DF_equipment_assignments_id]  DEFAULT (newid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_equipment_assignments_assigned_at]') AND type = 'D')
BEGIN
ALTER TABLE [master].[equipment_assignments] ADD  CONSTRAINT [DF_equipment_assignments_assigned_at]  DEFAULT (sysutcdatetime()) FOR [assigned_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_equipment_assignments_is_active]') AND type = 'D')
BEGIN
ALTER TABLE [master].[equipment_assignments] ADD  CONSTRAINT [DF_equipment_assignments_is_active]  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_equipment_assignments_machine]') AND parent_object_id = OBJECT_ID(N'[master].[equipment_assignments]'))
ALTER TABLE [master].[equipment_assignments]  WITH CHECK ADD  CONSTRAINT [FK_equipment_assignments_machine] FOREIGN KEY([machine_id])
REFERENCES [master].[machines] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_equipment_assignments_machine]') AND parent_object_id = OBJECT_ID(N'[master].[equipment_assignments]'))
ALTER TABLE [master].[equipment_assignments] CHECK CONSTRAINT [FK_equipment_assignments_machine]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_equipment_assignments_staff]') AND parent_object_id = OBJECT_ID(N'[master].[equipment_assignments]'))
ALTER TABLE [master].[equipment_assignments]  WITH CHECK ADD  CONSTRAINT [FK_equipment_assignments_staff] FOREIGN KEY([staff_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_equipment_assignments_staff]') AND parent_object_id = OBJECT_ID(N'[master].[equipment_assignments]'))
ALTER TABLE [master].[equipment_assignments] CHECK CONSTRAINT [FK_equipment_assignments_staff]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[failure_modes]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[failure_modes](
	[id] [int] IDENTITY(1,1) NOT NULL,
	[code] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[name_es] [nvarchar](120) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[name_en] [nvarchar](120) COLLATE Modern_Spanish_CI_AS NULL,
	[iso_14224_category] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[typical_severity] [tinyint] NULL,
	[description] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
 CONSTRAINT [PK_failure_modes] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_failure_modes_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__failure_m__is_ac__7CE9376B]') AND type = 'D')
BEGIN
ALTER TABLE [master].[failure_modes] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__failure_m__creat__7DDD5BA4]') AND type = 'D')
BEGIN
ALTER TABLE [master].[failure_modes] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CHK_failure_modes_category]') AND parent_object_id = OBJECT_ID(N'[master].[failure_modes]'))
ALTER TABLE [master].[failure_modes]  WITH CHECK ADD  CONSTRAINT [CHK_failure_modes_category] CHECK  (([iso_14224_category]='general' OR [iso_14224_category]='electrical' OR [iso_14224_category]='instrument' OR [iso_14224_category]='mechanical'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CHK_failure_modes_category]') AND parent_object_id = OBJECT_ID(N'[master].[failure_modes]'))
ALTER TABLE [master].[failure_modes] CHECK CONSTRAINT [CHK_failure_modes_category]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CHK_failure_modes_severity]') AND parent_object_id = OBJECT_ID(N'[master].[failure_modes]'))
ALTER TABLE [master].[failure_modes]  WITH CHECK ADD  CONSTRAINT [CHK_failure_modes_severity] CHECK  (([typical_severity]>=(1) AND [typical_severity]<=(10)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CHK_failure_modes_severity]') AND parent_object_id = OBJECT_ID(N'[master].[failure_modes]'))
ALTER TABLE [master].[failure_modes] CHECK CONSTRAINT [CHK_failure_modes_severity]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[gauges]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[gauges](
	[gauge_id] [int] IDENTITY(1,1) NOT NULL,
	[code] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[name] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[gauge_type] [nvarchar](40) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[range_min] [decimal](18, 4) NULL,
	[range_max] [decimal](18, 4) NULL,
	[unit] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[calibration_due] [date] NULL,
	[is_active] [bit] NOT NULL,
	[is_demo_data] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [nvarchar](128) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[modified_by] [nvarchar](128) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[sys_start_time] [datetime2](7) GENERATED ALWAYS AS ROW START NOT NULL,
	[sys_end_time] [datetime2](7) GENERATED ALWAYS AS ROW END NOT NULL,
 CONSTRAINT [PK_gauges] PRIMARY KEY CLUSTERED 
(
	[gauge_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_gauges_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
	PERIOD FOR SYSTEM_TIME ([sys_start_time], [sys_end_time])
) ON [PRIMARY]
WITH
(
SYSTEM_VERSIONING = ON (HISTORY_TABLE = [master].[gauges_history])
)
END
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_gauges_active]') AND type = 'D')
BEGIN
ALTER TABLE [master].[gauges] ADD  CONSTRAINT [DF_gauges_active]  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_gauges_is_demo]') AND type = 'D')
BEGIN
ALTER TABLE [master].[gauges] ADD  CONSTRAINT [DF_gauges_is_demo]  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_gauges_created_at]') AND type = 'D')
BEGIN
ALTER TABLE [master].[gauges] ADD  CONSTRAINT [DF_gauges_created_at]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_gauges_created_by]') AND type = 'D')
BEGIN
ALTER TABLE [master].[gauges] ADD  CONSTRAINT [DF_gauges_created_by]  DEFAULT (suser_sname()) FOR [created_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_gauges_modified_at]') AND type = 'D')
BEGIN
ALTER TABLE [master].[gauges] ADD  CONSTRAINT [DF_gauges_modified_at]  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_gauges_modified_by]') AND type = 'D')
BEGIN
ALTER TABLE [master].[gauges] ADD  CONSTRAINT [DF_gauges_modified_by]  DEFAULT (suser_sname()) FOR [modified_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_gauges_sys_start]') AND type = 'D')
BEGIN
ALTER TABLE [master].[gauges] ADD  CONSTRAINT [DF_gauges_sys_start]  DEFAULT (sysutcdatetime()) FOR [sys_start_time]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_gauges_sys_end]') AND type = 'D')
BEGIN
ALTER TABLE [master].[gauges] ADD  CONSTRAINT [DF_gauges_sys_end]  DEFAULT (CONVERT([datetime2](7),'9999-12-31 23:59:59.9999999')) FOR [sys_end_time]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_gauges_range]') AND parent_object_id = OBJECT_ID(N'[master].[gauges]'))
ALTER TABLE [master].[gauges]  WITH CHECK ADD  CONSTRAINT [CK_gauges_range] CHECK  (([range_min] IS NULL OR [range_max] IS NULL OR [range_min]<=[range_max]))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_gauges_range]') AND parent_object_id = OBJECT_ID(N'[master].[gauges]'))
ALTER TABLE [master].[gauges] CHECK CONSTRAINT [CK_gauges_range]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_gauges_type]') AND parent_object_id = OBJECT_ID(N'[master].[gauges]'))
ALTER TABLE [master].[gauges]  WITH CHECK ADD  CONSTRAINT [CK_gauges_type] CHECK  (([gauge_type]=N'hardness_tester' OR [gauge_type]=N'gauge_block' OR [gauge_type]=N'CMM' OR [gauge_type]=N'micrometer' OR [gauge_type]=N'caliper'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_gauges_type]') AND parent_object_id = OBJECT_ID(N'[master].[gauges]'))
ALTER TABLE [master].[gauges] CHECK CONSTRAINT [CK_gauges_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[gauges_history]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[gauges_history](
	[gauge_id] [int] NOT NULL,
	[code] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[name] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[gauge_type] [nvarchar](40) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[range_min] [decimal](18, 4) NULL,
	[range_max] [decimal](18, 4) NULL,
	[unit] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[calibration_due] [date] NULL,
	[is_active] [bit] NOT NULL,
	[is_demo_data] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [nvarchar](128) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[modified_by] [nvarchar](128) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[sys_start_time] [datetime2](7) NOT NULL,
	[sys_end_time] [datetime2](7) NOT NULL
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[gauges_history]') AND name = N'ix_gauges_history')
CREATE CLUSTERED INDEX [ix_gauges_history] ON [master].[gauges_history]
(
	[sys_end_time] ASC,
	[sys_start_time] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[inter_company_loans]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[inter_company_loans](
	[loan_id] [uniqueidentifier] NOT NULL,
	[lender_company_id] [uniqueidentifier] NOT NULL,
	[borrower_company_id] [uniqueidentifier] NOT NULL,
	[item_id] [uniqueidentifier] NOT NULL,
	[instance_id] [uniqueidentifier] NULL,
	[batch_id] [uniqueidentifier] NULL,
	[quantity] [decimal](18, 4) NOT NULL,
	[loan_status] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[requested_by] [uniqueidentifier] NOT NULL,
	[requested_at] [datetime2](7) NOT NULL,
	[request_reason] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[approved_by_lender] [uniqueidentifier] NULL,
	[approved_at] [datetime2](7) NULL,
	[shipped_at] [datetime2](7) NULL,
	[received_at] [datetime2](7) NULL,
	[expected_return_date] [date] NOT NULL,
	[returned_at] [datetime2](7) NULL,
	[consumed_at] [datetime2](7) NULL,
	[consumed_cost_eur] [decimal](18, 2) NULL,
	[internal_invoice_id] [uniqueidentifier] NULL,
	[notes] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [PK_inter_company_loans] PRIMARY KEY CLUSTERED 
(
	[loan_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[inter_company_loans]') AND name = N'IX_loans_borrower')
CREATE NONCLUSTERED INDEX [IX_loans_borrower] ON [master].[inter_company_loans]
(
	[borrower_company_id] ASC,
	[loan_status] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[inter_company_loans]') AND name = N'IX_loans_lender')
CREATE NONCLUSTERED INDEX [IX_loans_lender] ON [master].[inter_company_loans]
(
	[lender_company_id] ASC,
	[loan_status] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[inter_company_loans]') AND name = N'IX_loans_overdue')
CREATE NONCLUSTERED INDEX [IX_loans_overdue] ON [master].[inter_company_loans]
(
	[expected_return_date] ASC
)
WHERE ([loan_status] IN ('approved', 'in_transit', 'received'))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_inter_company_loans_pk]') AND type = 'D')
BEGIN
ALTER TABLE [master].[inter_company_loans] ADD  CONSTRAINT [DF_inter_company_loans_pk]  DEFAULT (newsequentialid()) FOR [loan_id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_inter_company_loans_status]') AND type = 'D')
BEGIN
ALTER TABLE [master].[inter_company_loans] ADD  CONSTRAINT [DF_inter_company_loans_status]  DEFAULT ('requested') FOR [loan_status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_inter_company_loans_requested_at]') AND type = 'D')
BEGIN
ALTER TABLE [master].[inter_company_loans] ADD  CONSTRAINT [DF_inter_company_loans_requested_at]  DEFAULT (sysutcdatetime()) FOR [requested_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_inter_company_loans_consumption_paid]') AND parent_object_id = OBJECT_ID(N'[master].[inter_company_loans]'))
ALTER TABLE [master].[inter_company_loans]  WITH CHECK ADD  CONSTRAINT [CK_inter_company_loans_consumption_paid] CHECK  (([loan_status]<>'consumed_paid' OR [consumed_at] IS NOT NULL AND [consumed_cost_eur] IS NOT NULL))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_inter_company_loans_consumption_paid]') AND parent_object_id = OBJECT_ID(N'[master].[inter_company_loans]'))
ALTER TABLE [master].[inter_company_loans] CHECK CONSTRAINT [CK_inter_company_loans_consumption_paid]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_inter_company_loans_different_companies]') AND parent_object_id = OBJECT_ID(N'[master].[inter_company_loans]'))
ALTER TABLE [master].[inter_company_loans]  WITH CHECK ADD  CONSTRAINT [CK_inter_company_loans_different_companies] CHECK  (([lender_company_id]<>[borrower_company_id]))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_inter_company_loans_different_companies]') AND parent_object_id = OBJECT_ID(N'[master].[inter_company_loans]'))
ALTER TABLE [master].[inter_company_loans] CHECK CONSTRAINT [CK_inter_company_loans_different_companies]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_inter_company_loans_qty]') AND parent_object_id = OBJECT_ID(N'[master].[inter_company_loans]'))
ALTER TABLE [master].[inter_company_loans]  WITH CHECK ADD  CONSTRAINT [CK_inter_company_loans_qty] CHECK  (([quantity]>(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_inter_company_loans_qty]') AND parent_object_id = OBJECT_ID(N'[master].[inter_company_loans]'))
ALTER TABLE [master].[inter_company_loans] CHECK CONSTRAINT [CK_inter_company_loans_qty]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_inter_company_loans_return_date_reasonable]') AND parent_object_id = OBJECT_ID(N'[master].[inter_company_loans]'))
ALTER TABLE [master].[inter_company_loans]  WITH CHECK ADD  CONSTRAINT [CK_inter_company_loans_return_date_reasonable] CHECK  (([expected_return_date]>CONVERT([date],[requested_at]) AND datediff(month,[requested_at],[expected_return_date])<=(6)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_inter_company_loans_return_date_reasonable]') AND parent_object_id = OBJECT_ID(N'[master].[inter_company_loans]'))
ALTER TABLE [master].[inter_company_loans] CHECK CONSTRAINT [CK_inter_company_loans_return_date_reasonable]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_inter_company_loans_status]') AND parent_object_id = OBJECT_ID(N'[master].[inter_company_loans]'))
ALTER TABLE [master].[inter_company_loans]  WITH CHECK ADD  CONSTRAINT [CK_inter_company_loans_status] CHECK  (([loan_status]='cancelled' OR [loan_status]='overdue' OR [loan_status]='consumed_paid' OR [loan_status]='returned' OR [loan_status]='received' OR [loan_status]='in_transit' OR [loan_status]='approved' OR [loan_status]='requested'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_inter_company_loans_status]') AND parent_object_id = OBJECT_ID(N'[master].[inter_company_loans]'))
ALTER TABLE [master].[inter_company_loans] CHECK CONSTRAINT [CK_inter_company_loans_status]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[TR_inter_company_loans_audit]'))
EXEC dbo.sp_executesql @statement = N'
CREATE TRIGGER [master].[TR_inter_company_loans_audit]
ON [master].[inter_company_loans]
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    -- -----------------------------------------------------------------------
    -- INSERT: nuevo prÃ©stamo solicitado
    -- Audita: lender â†’ borrower, item, cantidad, estado inicial, fecha lÃ­mite
    -- -----------------------------------------------------------------------
    IF EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            ''master'',
            ''inter_company_loans'',
            CAST(i.loan_id AS NVARCHAR(40)),
            ''INSERT'',
            ''prestamo_creado'',
            NULL,
            CONCAT(
                ''lender='', CAST(i.lender_company_id AS NVARCHAR(40)),
                ''|borrower='', CAST(i.borrower_company_id AS NVARCHAR(40)),
                ''|item='', CAST(i.item_id AS NVARCHAR(40)),
                ''|qty='', CAST(i.quantity AS NVARCHAR(30)),
                ''|status='', i.loan_status,
                ''|return_date='', CAST(i.expected_return_date AS NVARCHAR(20))
            ),
            i.requested_by,
            i.lender_company_id
        FROM inserted i;
    END

    -- -----------------------------------------------------------------------
    -- UPDATE: cambio de estado del prÃ©stamo (principal evento auditable)
    -- TambiÃ©n captura cambios en fechas logÃ­sticas (shipped_at, received_at, etc.)
    -- -----------------------------------------------------------------------
    IF EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            ''master'',
            ''inter_company_loans'',
            CAST(i.loan_id AS NVARCHAR(40)),
            ''UPDATE'',
            ''prestamo_actualizado'',
            CONCAT(
                ''status='', d.loan_status,
                ''|shipped_at='', ISNULL(CAST(d.shipped_at AS NVARCHAR(30)), ''NULL''),
                ''|received_at='', ISNULL(CAST(d.received_at AS NVARCHAR(30)), ''NULL''),
                ''|returned_at='', ISNULL(CAST(d.returned_at AS NVARCHAR(30)), ''NULL''),
                ''|consumed_at='', ISNULL(CAST(d.consumed_at AS NVARCHAR(30)), ''NULL''),
                ''|consumed_cost_eur='', ISNULL(CAST(d.consumed_cost_eur AS NVARCHAR(20)), ''NULL'')
            ),
            CONCAT(
                ''status='', i.loan_status,
                ''|shipped_at='', ISNULL(CAST(i.shipped_at AS NVARCHAR(30)), ''NULL''),
                ''|received_at='', ISNULL(CAST(i.received_at AS NVARCHAR(30)), ''NULL''),
                ''|returned_at='', ISNULL(CAST(i.returned_at AS NVARCHAR(30)), ''NULL''),
                ''|consumed_at='', ISNULL(CAST(i.consumed_at AS NVARCHAR(30)), ''NULL''),
                ''|consumed_cost_eur='', ISNULL(CAST(i.consumed_cost_eur AS NVARCHAR(20)), ''NULL'')
            ),
            i.approved_by_lender,
            i.lender_company_id
        FROM inserted i
        JOIN deleted d ON d.loan_id = i.loan_id;
    END

    -- -----------------------------------------------------------------------
    -- DELETE: hard delete (no deberÃ­a ocurrir â€” prÃ©stamos son inmutables;
    -- se cancelan con loan_status=''cancelled'', no se borran fÃ­sicamente)
    -- Se audita igualmente como salvaguarda
    -- -----------------------------------------------------------------------
    IF NOT EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            ''master'',
            ''inter_company_loans'',
            CAST(d.loan_id AS NVARCHAR(40)),
            ''DELETE'',
            ''prestamo_eliminado'',
            CONCAT(
                ''lender='', CAST(d.lender_company_id AS NVARCHAR(40)),
                ''|borrower='', CAST(d.borrower_company_id AS NVARCHAR(40)),
                ''|item='', CAST(d.item_id AS NVARCHAR(40)),
                ''|status='', d.loan_status,
                ''|return_date='', CAST(d.expected_return_date AS NVARCHAR(20))
            ),
            NULL,
            NULL,
            d.lender_company_id
        FROM deleted d;
    END
END;
' 
GO
ALTER TABLE [master].[inter_company_loans] ENABLE TRIGGER [TR_inter_company_loans_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[item_categories]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[item_categories](
	[item_category_id] [uniqueidentifier] NOT NULL,
	[code] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[name_es] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[lifecycle_states_count] [int] NOT NULL,
	[requires_quality_hold_default] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[updated_at] [datetime2](7) NULL,
 CONSTRAINT [PK_item_categories] PRIMARY KEY CLUSTERED 
(
	[item_category_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_item_categories_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_item_categories_pk]') AND type = 'D')
BEGIN
ALTER TABLE [master].[item_categories] ADD  CONSTRAINT [DF_item_categories_pk]  DEFAULT (newsequentialid()) FOR [item_category_id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_item_categories_qhold]') AND type = 'D')
BEGIN
ALTER TABLE [master].[item_categories] ADD  CONSTRAINT [DF_item_categories_qhold]  DEFAULT ((0)) FOR [requires_quality_hold_default]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_item_categories_created_at]') AND type = 'D')
BEGIN
ALTER TABLE [master].[item_categories] ADD  CONSTRAINT [DF_item_categories_created_at]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_item_categories_code]') AND parent_object_id = OBJECT_ID(N'[master].[item_categories]'))
ALTER TABLE [master].[item_categories]  WITH CHECK ADD  CONSTRAINT [CK_item_categories_code] CHECK  (([code]='UTILLAJE_CONTROL' OR [code]='HERRAMIENTA' OR [code]='CONSUMIBLE' OR [code]='RECAMBIO'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_item_categories_code]') AND parent_object_id = OBJECT_ID(N'[master].[item_categories]'))
ALTER TABLE [master].[item_categories] CHECK CONSTRAINT [CK_item_categories_code]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_item_categories_states]') AND parent_object_id = OBJECT_ID(N'[master].[item_categories]'))
ALTER TABLE [master].[item_categories]  WITH CHECK ADD  CONSTRAINT [CK_item_categories_states] CHECK  (([lifecycle_states_count]=(8) OR [lifecycle_states_count]=(4) OR [lifecycle_states_count]=(3)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_item_categories_states]') AND parent_object_id = OBJECT_ID(N'[master].[item_categories]'))
ALTER TABLE [master].[item_categories] CHECK CONSTRAINT [CK_item_categories_states]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[TR_item_categories_audit]'))
EXEC dbo.sp_executesql @statement = N'
CREATE TRIGGER [master].[TR_item_categories_audit]
ON [master].[item_categories]
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    -- Registrar INSERT
    IF EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            ''master'', ''item_categories'',
            CAST(i.item_category_id AS NVARCHAR(40)),
            ''INSERT'',
            ''code'',
            NULL,
            i.code,
            NULL,   -- changed_by: disponible cuando se integre autenticaciÃ³n
            NULL    -- company_id: disponible cuando se integre RLS
        FROM inserted i;
    END

    -- Registrar UPDATE
    IF EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            ''master'', ''item_categories'',
            CAST(i.item_category_id AS NVARCHAR(40)),
            ''UPDATE'',
            ''code+name_es'',
            CONCAT(''code='', d.code, ''|name_es='', d.name_es,
                   ''|lifecycle_states_count='', d.lifecycle_states_count,
                   ''|requires_quality_hold_default='', d.requires_quality_hold_default),
            CONCAT(''code='', i.code, ''|name_es='', i.name_es,
                   ''|lifecycle_states_count='', i.lifecycle_states_count,
                   ''|requires_quality_hold_default='', i.requires_quality_hold_default),
            NULL, NULL
        FROM inserted i
        JOIN deleted d ON d.item_category_id = i.item_category_id;
    END

    -- Registrar DELETE (soft deletes emiten UPDATE; este captura hard deletes)
    IF NOT EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            ''master'', ''item_categories'',
            CAST(d.item_category_id AS NVARCHAR(40)),
            ''DELETE'',
            ''code'',
            d.code,
            NULL,
            NULL, NULL
        FROM deleted d;
    END
END;
' 
GO
ALTER TABLE [master].[item_categories] ENABLE TRIGGER [TR_item_categories_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[locations]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[locations](
	[id] [uniqueidentifier] NOT NULL,
	[code] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[name] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[location_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[parent_location_id] [uniqueidentifier] NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[modified_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
	[max_capacity] [int] NULL,
	[current_occupancy] [int] NOT NULL,
	[shelf_code] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[zone] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NOT NULL,
 CONSTRAINT [pk_locations] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[locations]') AND name = N'ix_locations_company_id')
CREATE NONCLUSTERED INDEX [ix_locations_company_id] ON [master].[locations]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[locations]') AND name = N'IX_locations_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_locations_created_by_fk] ON [master].[locations]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[locations]') AND name = N'ix_locations_parent')
CREATE NONCLUSTERED INDEX [ix_locations_parent] ON [master].[locations]
(
	[parent_location_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[locations]') AND name = N'ix_locations_type')
CREATE NONCLUSTERED INDEX [ix_locations_type] ON [master].[locations]
(
	[location_type] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__locations__id__1BC821DD]') AND type = 'D')
BEGIN
ALTER TABLE [master].[locations] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__locations__creat__1CBC4616]') AND type = 'D')
BEGIN
ALTER TABLE [master].[locations] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__locations__modif__1DB06A4F]') AND type = 'D')
BEGIN
ALTER TABLE [master].[locations] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__locations__is_ac__1EA48E88]') AND type = 'D')
BEGIN
ALTER TABLE [master].[locations] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__locations__curre__78AB64D7]') AND type = 'D')
BEGIN
ALTER TABLE [master].[locations] ADD  DEFAULT ((0)) FOR [current_occupancy]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_locations_created_by]') AND parent_object_id = OBJECT_ID(N'[master].[locations]'))
ALTER TABLE [master].[locations]  WITH CHECK ADD  CONSTRAINT [FK_locations_created_by] FOREIGN KEY([created_by])
REFERENCES [dome_iam].[users] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_locations_created_by]') AND parent_object_id = OBJECT_ID(N'[master].[locations]'))
ALTER TABLE [master].[locations] CHECK CONSTRAINT [FK_locations_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[fk_locations_parent]') AND parent_object_id = OBJECT_ID(N'[master].[locations]'))
ALTER TABLE [master].[locations]  WITH CHECK ADD  CONSTRAINT [fk_locations_parent] FOREIGN KEY([parent_location_id])
REFERENCES [master].[locations] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[fk_locations_parent]') AND parent_object_id = OBJECT_ID(N'[master].[locations]'))
ALTER TABLE [master].[locations] CHECK CONSTRAINT [fk_locations_parent]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_master_locations_company]') AND parent_object_id = OBJECT_ID(N'[master].[locations]'))
ALTER TABLE [master].[locations]  WITH CHECK ADD  CONSTRAINT [FK_master_locations_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_master_locations_company]') AND parent_object_id = OBJECT_ID(N'[master].[locations]'))
ALTER TABLE [master].[locations] CHECK CONSTRAINT [FK_master_locations_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_locations_type]') AND parent_object_id = OBJECT_ID(N'[master].[locations]'))
ALTER TABLE [master].[locations]  WITH CHECK ADD  CONSTRAINT [ck_locations_type] CHECK  (([location_type]='quality_lab' OR [location_type]='external' OR [location_type]='press_line' OR [location_type]='workshop' OR [location_type]='warehouse'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_locations_type]') AND parent_object_id = OBJECT_ID(N'[master].[locations]'))
ALTER TABLE [master].[locations] CHECK CONSTRAINT [ck_locations_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[tr_locations_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_locations_audit] ON [master].[locations]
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
        VALUES (''locations'', ''master'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [master].[locations] ENABLE TRIGGER [tr_locations_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[TR_locations_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [master].[TR_locations_modified_at] ON [master].[locations] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [master].[locations] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [master].[locations] ENABLE TRIGGER [TR_locations_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[trg_audit_master_locations]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_master_locations] ON [master].[locations]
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
                    ''master.locations'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [master].[locations] ENABLE TRIGGER [trg_audit_master_locations]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[machine_category_fields]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[machine_category_fields](
	[id] [uniqueidentifier] NOT NULL,
	[machine_category] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[field_name] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[field_label] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[field_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_required] [bit] NOT NULL,
	[default_value] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[sort_order] [int] NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[group_name] [varchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[unit] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[min_value] [float] NULL,
	[max_value] [float] NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [pk_mcf] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_mcf] UNIQUE NONCLUSTERED 
(
	[machine_category] ASC,
	[field_name] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[machine_category_fields]') AND name = N'IX_machine_category_fields_group')
CREATE NONCLUSTERED INDEX [IX_machine_category_fields_group] ON [master].[machine_category_fields]
(
	[machine_category] ASC,
	[group_name] ASC,
	[sort_order] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__machine_cate__id__234A136B]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machine_category_fields] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__machine_c__field__243E37A4]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machine_category_fields] ADD  DEFAULT ('text') FOR [field_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__machine_c__is_re__25325BDD]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machine_category_fields] ADD  DEFAULT ((0)) FOR [is_required]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__machine_c__sort___26268016]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machine_category_fields] ADD  DEFAULT ((0)) FOR [sort_order]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__machine_c__is_ac__271AA44F]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machine_category_fields] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__machine_c__creat__64CE895C]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machine_category_fields] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__machine_c__group__593DA676]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machine_category_fields] ADD  DEFAULT ('General') FOR [group_name]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__machine_c__modif__31C57D50]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machine_category_fields] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_mcf_type]') AND parent_object_id = OBJECT_ID(N'[master].[machine_category_fields]'))
ALTER TABLE [master].[machine_category_fields]  WITH CHECK ADD  CONSTRAINT [ck_mcf_type] CHECK  (([field_type]='select' OR [field_type]='boolean' OR [field_type]='date' OR [field_type]='decimal' OR [field_type]='number' OR [field_type]='text'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_mcf_type]') AND parent_object_id = OBJECT_ID(N'[master].[machine_category_fields]'))
ALTER TABLE [master].[machine_category_fields] CHECK CONSTRAINT [ck_mcf_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[tr_machine_category_fields_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_machine_category_fields_audit] ON [master].[machine_category_fields]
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
        VALUES (''machine_category_fields'', ''master'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [master].[machine_category_fields] ENABLE TRIGGER [tr_machine_category_fields_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[TR_machine_category_fields_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [master].[TR_machine_category_fields_modified_at] ON [master].[machine_category_fields] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [master].[machine_category_fields] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [master].[machine_category_fields] ENABLE TRIGGER [TR_machine_category_fields_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[trg_audit_master_machine_category_fields]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_master_machine_category_fields] ON [master].[machine_category_fields]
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
                    ''master.machine_category_fields'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [master].[machine_category_fields] ENABLE TRIGGER [trg_audit_master_machine_category_fields]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[machine_cost_breakdown]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[machine_cost_breakdown](
	[id] [uniqueidentifier] NOT NULL,
	[machine_id] [uniqueidentifier] NOT NULL,
	[effective_from] [date] NOT NULL,
	[effective_to] [date] NULL,
	[amortization_eur_hour] [decimal](12, 4) NOT NULL,
	[energy_eur_hour] [decimal](12, 4) NOT NULL,
	[maintenance_eur_hour] [decimal](12, 4) NOT NULL,
	[insurance_eur_hour] [decimal](12, 4) NOT NULL,
	[tooling_eur_hour] [decimal](12, 4) NOT NULL,
	[other_eur_hour] [decimal](12, 4) NOT NULL,
	[total_eur_hour]  AS ((((([amortization_eur_hour]+[energy_eur_hour])+[maintenance_eur_hour])+[insurance_eur_hour])+[tooling_eur_hour])+[other_eur_hour]) PERSISTED,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[modified_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
 CONSTRAINT [pk_machine_cost_breakdown] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[machine_cost_breakdown]') AND name = N'IX_machine_cost_breakdown_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_machine_cost_breakdown_created_by_fk] ON [master].[machine_cost_breakdown]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[machine_cost_breakdown]') AND name = N'ix_mcb_machine_date')
CREATE NONCLUSTERED INDEX [ix_mcb_machine_date] ON [master].[machine_cost_breakdown]
(
	[machine_id] ASC,
	[effective_from] DESC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__machine_cost__id__6F2063EF]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machine_cost_breakdown] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__machine_c__amort__70148828]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machine_cost_breakdown] ADD  DEFAULT ((0)) FOR [amortization_eur_hour]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__machine_c__energ__7108AC61]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machine_cost_breakdown] ADD  DEFAULT ((0)) FOR [energy_eur_hour]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__machine_c__maint__71FCD09A]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machine_cost_breakdown] ADD  DEFAULT ((0)) FOR [maintenance_eur_hour]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__machine_c__insur__72F0F4D3]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machine_cost_breakdown] ADD  DEFAULT ((0)) FOR [insurance_eur_hour]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__machine_c__tooli__73E5190C]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machine_cost_breakdown] ADD  DEFAULT ((0)) FOR [tooling_eur_hour]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__machine_c__other__74D93D45]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machine_cost_breakdown] ADD  DEFAULT ((0)) FOR [other_eur_hour]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__machine_c__creat__75CD617E]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machine_cost_breakdown] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__machine_c__modif__76C185B7]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machine_cost_breakdown] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__machine_c__is_ac__77B5A9F0]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machine_cost_breakdown] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_machine_cost_breakdown_created_by]') AND parent_object_id = OBJECT_ID(N'[master].[machine_cost_breakdown]'))
ALTER TABLE [master].[machine_cost_breakdown]  WITH CHECK ADD  CONSTRAINT [FK_machine_cost_breakdown_created_by] FOREIGN KEY([created_by])
REFERENCES [dome_iam].[users] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_machine_cost_breakdown_created_by]') AND parent_object_id = OBJECT_ID(N'[master].[machine_cost_breakdown]'))
ALTER TABLE [master].[machine_cost_breakdown] CHECK CONSTRAINT [FK_machine_cost_breakdown_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[fk_mcb_machine]') AND parent_object_id = OBJECT_ID(N'[master].[machine_cost_breakdown]'))
ALTER TABLE [master].[machine_cost_breakdown]  WITH CHECK ADD  CONSTRAINT [fk_mcb_machine] FOREIGN KEY([machine_id])
REFERENCES [master].[machines] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[fk_mcb_machine]') AND parent_object_id = OBJECT_ID(N'[master].[machine_cost_breakdown]'))
ALTER TABLE [master].[machine_cost_breakdown] CHECK CONSTRAINT [fk_mcb_machine]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CHK_master_machine_cost_breakdown_total_eur_hour_nn]') AND parent_object_id = OBJECT_ID(N'[master].[machine_cost_breakdown]'))
ALTER TABLE [master].[machine_cost_breakdown]  WITH CHECK ADD  CONSTRAINT [CHK_master_machine_cost_breakdown_total_eur_hour_nn] CHECK  (([total_eur_hour]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CHK_master_machine_cost_breakdown_total_eur_hour_nn]') AND parent_object_id = OBJECT_ID(N'[master].[machine_cost_breakdown]'))
ALTER TABLE [master].[machine_cost_breakdown] CHECK CONSTRAINT [CHK_master_machine_cost_breakdown_total_eur_hour_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_mcb_amort_positive]') AND parent_object_id = OBJECT_ID(N'[master].[machine_cost_breakdown]'))
ALTER TABLE [master].[machine_cost_breakdown]  WITH CHECK ADD  CONSTRAINT [ck_mcb_amort_positive] CHECK  (([amortization_eur_hour]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_mcb_amort_positive]') AND parent_object_id = OBJECT_ID(N'[master].[machine_cost_breakdown]'))
ALTER TABLE [master].[machine_cost_breakdown] CHECK CONSTRAINT [ck_mcb_amort_positive]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_mcb_energy_positive]') AND parent_object_id = OBJECT_ID(N'[master].[machine_cost_breakdown]'))
ALTER TABLE [master].[machine_cost_breakdown]  WITH CHECK ADD  CONSTRAINT [ck_mcb_energy_positive] CHECK  (([energy_eur_hour]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_mcb_energy_positive]') AND parent_object_id = OBJECT_ID(N'[master].[machine_cost_breakdown]'))
ALTER TABLE [master].[machine_cost_breakdown] CHECK CONSTRAINT [ck_mcb_energy_positive]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_mcb_ins_positive]') AND parent_object_id = OBJECT_ID(N'[master].[machine_cost_breakdown]'))
ALTER TABLE [master].[machine_cost_breakdown]  WITH CHECK ADD  CONSTRAINT [ck_mcb_ins_positive] CHECK  (([insurance_eur_hour]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_mcb_ins_positive]') AND parent_object_id = OBJECT_ID(N'[master].[machine_cost_breakdown]'))
ALTER TABLE [master].[machine_cost_breakdown] CHECK CONSTRAINT [ck_mcb_ins_positive]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_mcb_maint_positive]') AND parent_object_id = OBJECT_ID(N'[master].[machine_cost_breakdown]'))
ALTER TABLE [master].[machine_cost_breakdown]  WITH CHECK ADD  CONSTRAINT [ck_mcb_maint_positive] CHECK  (([maintenance_eur_hour]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_mcb_maint_positive]') AND parent_object_id = OBJECT_ID(N'[master].[machine_cost_breakdown]'))
ALTER TABLE [master].[machine_cost_breakdown] CHECK CONSTRAINT [ck_mcb_maint_positive]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_mcb_other_positive]') AND parent_object_id = OBJECT_ID(N'[master].[machine_cost_breakdown]'))
ALTER TABLE [master].[machine_cost_breakdown]  WITH CHECK ADD  CONSTRAINT [ck_mcb_other_positive] CHECK  (([other_eur_hour]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_mcb_other_positive]') AND parent_object_id = OBJECT_ID(N'[master].[machine_cost_breakdown]'))
ALTER TABLE [master].[machine_cost_breakdown] CHECK CONSTRAINT [ck_mcb_other_positive]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_mcb_tooling_positive]') AND parent_object_id = OBJECT_ID(N'[master].[machine_cost_breakdown]'))
ALTER TABLE [master].[machine_cost_breakdown]  WITH CHECK ADD  CONSTRAINT [ck_mcb_tooling_positive] CHECK  (([tooling_eur_hour]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_mcb_tooling_positive]') AND parent_object_id = OBJECT_ID(N'[master].[machine_cost_breakdown]'))
ALTER TABLE [master].[machine_cost_breakdown] CHECK CONSTRAINT [ck_mcb_tooling_positive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[tr_machine_cost_breakdown_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_machine_cost_breakdown_audit] ON [master].[machine_cost_breakdown]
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
        VALUES (''machine_cost_breakdown'', ''master'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [master].[machine_cost_breakdown] ENABLE TRIGGER [tr_machine_cost_breakdown_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[TR_machine_cost_breakdown_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [master].[TR_machine_cost_breakdown_modified_at] ON [master].[machine_cost_breakdown] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [master].[machine_cost_breakdown] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [master].[machine_cost_breakdown] ENABLE TRIGGER [TR_machine_cost_breakdown_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[trg_audit_master_machine_cost_breakdown]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_master_machine_cost_breakdown] ON [master].[machine_cost_breakdown]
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
                    ''master.machine_cost_breakdown'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [master].[machine_cost_breakdown] ENABLE TRIGGER [trg_audit_master_machine_cost_breakdown]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[machine_energy_meters]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[machine_energy_meters](
	[id] [uniqueidentifier] NOT NULL,
	[machine_id] [uniqueidentifier] NOT NULL,
	[meter_serial] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[meter_type] [nvarchar](40) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[installed_at] [datetime2](7) NOT NULL,
	[is_active] [bit] NOT NULL,
	[last_reading_kwh] [decimal](18, 3) NULL,
	[last_reading_at] [datetime2](7) NULL,
	[co2_factor_kg_per_kwh] [decimal](8, 4) NULL,
	[company_id] [uniqueidentifier] NOT NULL,
 CONSTRAINT [PK_machine_energy_meters] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_mem_serial] UNIQUE NONCLUSTERED 
(
	[meter_serial] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[machine_energy_meters]') AND name = N'IX_machine_energy_meters_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_machine_energy_meters_company_id_fk] ON [master].[machine_energy_meters]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[machine_energy_meters]') AND name = N'IX_machine_energy_meters_machine_id_fk')
CREATE NONCLUSTERED INDEX [IX_machine_energy_meters_machine_id_fk] ON [master].[machine_energy_meters]
(
	[machine_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_mem_id]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machine_energy_meters] ADD  CONSTRAINT [DF_mem_id]  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_mem_at]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machine_energy_meters] ADD  CONSTRAINT [DF_mem_at]  DEFAULT (sysutcdatetime()) FOR [installed_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_mem_active]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machine_energy_meters] ADD  CONSTRAINT [DF_mem_active]  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_mem_company]') AND parent_object_id = OBJECT_ID(N'[master].[machine_energy_meters]'))
ALTER TABLE [master].[machine_energy_meters]  WITH CHECK ADD  CONSTRAINT [FK_mem_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_mem_company]') AND parent_object_id = OBJECT_ID(N'[master].[machine_energy_meters]'))
ALTER TABLE [master].[machine_energy_meters] CHECK CONSTRAINT [FK_mem_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_mem_machine]') AND parent_object_id = OBJECT_ID(N'[master].[machine_energy_meters]'))
ALTER TABLE [master].[machine_energy_meters]  WITH CHECK ADD  CONSTRAINT [FK_mem_machine] FOREIGN KEY([machine_id])
REFERENCES [master].[machines] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_mem_machine]') AND parent_object_id = OBJECT_ID(N'[master].[machine_energy_meters]'))
ALTER TABLE [master].[machine_energy_meters] CHECK CONSTRAINT [FK_mem_machine]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_mem_type]') AND parent_object_id = OBJECT_ID(N'[master].[machine_energy_meters]'))
ALTER TABLE [master].[machine_energy_meters]  WITH CHECK ADD  CONSTRAINT [CK_mem_type] CHECK  (([meter_type]='partial' OR [meter_type]='total' OR [meter_type]='auxiliary' OR [meter_type]='spindle' OR [meter_type]='main'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_mem_type]') AND parent_object_id = OBJECT_ID(N'[master].[machine_energy_meters]'))
ALTER TABLE [master].[machine_energy_meters] CHECK CONSTRAINT [CK_mem_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[trg_audit_master_machine_energy_meters]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [master].[trg_audit_master_machine_energy_meters] ON [master].[machine_energy_meters]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''master.machine_energy_meters'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [master].[machine_energy_meters] ENABLE TRIGGER [trg_audit_master_machine_energy_meters]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[machine_field_values]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[machine_field_values](
	[id] [uniqueidentifier] NOT NULL,
	[machine_id] [uniqueidentifier] NOT NULL,
	[field_id] [uniqueidentifier] NOT NULL,
	[field_value] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [pk_mfv] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_mfv] UNIQUE NONCLUSTERED 
(
	[machine_id] ASC,
	[field_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[machine_field_values]') AND name = N'IX_machine_field_values_field_id')
CREATE NONCLUSTERED INDEX [IX_machine_field_values_field_id] ON [master].[machine_field_values]
(
	[field_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[machine_field_values]') AND name = N'ix_mfv_machine')
CREATE NONCLUSTERED INDEX [ix_mfv_machine] ON [master].[machine_field_values]
(
	[machine_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__machine_fiel__id__2BDF596C]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machine_field_values] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__machine_f__creat__65C2AD95]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machine_field_values] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__machine_f__modif__4D6D97C5]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machine_field_values] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[fk_mfv_field]') AND parent_object_id = OBJECT_ID(N'[master].[machine_field_values]'))
ALTER TABLE [master].[machine_field_values]  WITH CHECK ADD  CONSTRAINT [fk_mfv_field] FOREIGN KEY([field_id])
REFERENCES [master].[machine_category_fields] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[fk_mfv_field]') AND parent_object_id = OBJECT_ID(N'[master].[machine_field_values]'))
ALTER TABLE [master].[machine_field_values] CHECK CONSTRAINT [fk_mfv_field]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[fk_mfv_machine]') AND parent_object_id = OBJECT_ID(N'[master].[machine_field_values]'))
ALTER TABLE [master].[machine_field_values]  WITH CHECK ADD  CONSTRAINT [fk_mfv_machine] FOREIGN KEY([machine_id])
REFERENCES [master].[machines] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[fk_mfv_machine]') AND parent_object_id = OBJECT_ID(N'[master].[machine_field_values]'))
ALTER TABLE [master].[machine_field_values] CHECK CONSTRAINT [fk_mfv_machine]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[tr_machine_field_values_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_machine_field_values_audit] ON [master].[machine_field_values]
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
        VALUES (''machine_field_values'', ''master'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [master].[machine_field_values] ENABLE TRIGGER [tr_machine_field_values_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[TR_machine_field_values_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [master].[TR_machine_field_values_modified_at] ON [master].[machine_field_values] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [master].[machine_field_values] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [master].[machine_field_values] ENABLE TRIGGER [TR_machine_field_values_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[trg_audit_master_machine_field_values]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_master_machine_field_values] ON [master].[machine_field_values]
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
                    ''master.machine_field_values'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [master].[machine_field_values] ENABLE TRIGGER [trg_audit_master_machine_field_values]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[machine_iluo_requirements]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[machine_iluo_requirements](
	[id] [uniqueidentifier] NOT NULL,
	[machine_id] [uniqueidentifier] NOT NULL,
	[phase_type_id] [uniqueidentifier] NULL,
	[minimum_level] [char](1) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_critical] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[updated_at] [datetime2](7) NOT NULL,
 CONSTRAINT [PK_machine_iluo_requirements] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[machine_iluo_requirements]') AND name = N'IX_machine_iluo_requirements_phase_type_id_fk')
CREATE NONCLUSTERED INDEX [IX_machine_iluo_requirements_phase_type_id_fk] ON [master].[machine_iluo_requirements]
(
	[phase_type_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[machine_iluo_requirements]') AND name = N'UX_mir_machine_generic')
CREATE UNIQUE NONCLUSTERED INDEX [UX_mir_machine_generic] ON [master].[machine_iluo_requirements]
(
	[machine_id] ASC
)
WHERE ([phase_type_id] IS NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[machine_iluo_requirements]') AND name = N'UX_mir_machine_specific_phase')
CREATE UNIQUE NONCLUSTERED INDEX [UX_mir_machine_specific_phase] ON [master].[machine_iluo_requirements]
(
	[machine_id] ASC,
	[phase_type_id] ASC
)
WHERE ([phase_type_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__machine_iluo__id__615494E1]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machine_iluo_requirements] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_mir_is_critical]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machine_iluo_requirements] ADD  CONSTRAINT [DF_mir_is_critical]  DEFAULT ((0)) FOR [is_critical]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_mir_created_at]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machine_iluo_requirements] ADD  CONSTRAINT [DF_mir_created_at]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_mir_updated_at]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machine_iluo_requirements] ADD  CONSTRAINT [DF_mir_updated_at]  DEFAULT (sysutcdatetime()) FOR [updated_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_mir_machine]') AND parent_object_id = OBJECT_ID(N'[master].[machine_iluo_requirements]'))
ALTER TABLE [master].[machine_iluo_requirements]  WITH CHECK ADD  CONSTRAINT [FK_mir_machine] FOREIGN KEY([machine_id])
REFERENCES [master].[machines] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_mir_machine]') AND parent_object_id = OBJECT_ID(N'[master].[machine_iluo_requirements]'))
ALTER TABLE [master].[machine_iluo_requirements] CHECK CONSTRAINT [FK_mir_machine]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_mir_phase_type]') AND parent_object_id = OBJECT_ID(N'[master].[machine_iluo_requirements]'))
ALTER TABLE [master].[machine_iluo_requirements]  WITH CHECK ADD  CONSTRAINT [FK_mir_phase_type] FOREIGN KEY([phase_type_id])
REFERENCES [master].[manufacturing_phase_types] ([id])
ON DELETE SET NULL
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_mir_phase_type]') AND parent_object_id = OBJECT_ID(N'[master].[machine_iluo_requirements]'))
ALTER TABLE [master].[machine_iluo_requirements] CHECK CONSTRAINT [FK_mir_phase_type]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_mir_minimum_level]') AND parent_object_id = OBJECT_ID(N'[master].[machine_iluo_requirements]'))
ALTER TABLE [master].[machine_iluo_requirements]  WITH CHECK ADD  CONSTRAINT [CK_mir_minimum_level] CHECK  (([minimum_level]='O' OR [minimum_level]='U' OR [minimum_level]='L' OR [minimum_level]='I'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_mir_minimum_level]') AND parent_object_id = OBJECT_ID(N'[master].[machine_iluo_requirements]'))
ALTER TABLE [master].[machine_iluo_requirements] CHECK CONSTRAINT [CK_mir_minimum_level]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[machine_phase_assignments]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[machine_phase_assignments](
	[machine_id] [uniqueidentifier] NOT NULL,
	[phase_type_id] [uniqueidentifier] NOT NULL,
	[machine_rate_override] [decimal](12, 4) NULL,
	[is_primary] [bit] NOT NULL,
	[notes] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [pk_machine_phase_assignments] PRIMARY KEY CLUSTERED 
(
	[machine_id] ASC,
	[phase_type_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[machine_phase_assignments]') AND name = N'IX_machine_phase_assignments_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_machine_phase_assignments_created_by_fk] ON [master].[machine_phase_assignments]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[machine_phase_assignments]') AND name = N'IX_machine_phase_assignments_phase_type_id')
CREATE NONCLUSTERED INDEX [IX_machine_phase_assignments_phase_type_id] ON [master].[machine_phase_assignments]
(
	[phase_type_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__machine_p__is_pr__526429B0]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machine_phase_assignments] ADD  DEFAULT ((1)) FOR [is_primary]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__machine_p__is_ac__53584DE9]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machine_phase_assignments] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__machine_p__creat__544C7222]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machine_phase_assignments] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__machine_p__modif__599E6480]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machine_phase_assignments] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_machine_phase_assignments_created_by]') AND parent_object_id = OBJECT_ID(N'[master].[machine_phase_assignments]'))
ALTER TABLE [master].[machine_phase_assignments]  WITH CHECK ADD  CONSTRAINT [FK_machine_phase_assignments_created_by] FOREIGN KEY([created_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_machine_phase_assignments_created_by]') AND parent_object_id = OBJECT_ID(N'[master].[machine_phase_assignments]'))
ALTER TABLE [master].[machine_phase_assignments] CHECK CONSTRAINT [FK_machine_phase_assignments_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[fk_mpa_machine]') AND parent_object_id = OBJECT_ID(N'[master].[machine_phase_assignments]'))
ALTER TABLE [master].[machine_phase_assignments]  WITH CHECK ADD  CONSTRAINT [fk_mpa_machine] FOREIGN KEY([machine_id])
REFERENCES [master].[machines] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[fk_mpa_machine]') AND parent_object_id = OBJECT_ID(N'[master].[machine_phase_assignments]'))
ALTER TABLE [master].[machine_phase_assignments] CHECK CONSTRAINT [fk_mpa_machine]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[fk_mpa_phase_type]') AND parent_object_id = OBJECT_ID(N'[master].[machine_phase_assignments]'))
ALTER TABLE [master].[machine_phase_assignments]  WITH CHECK ADD  CONSTRAINT [fk_mpa_phase_type] FOREIGN KEY([phase_type_id])
REFERENCES [master].[manufacturing_phase_types] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[fk_mpa_phase_type]') AND parent_object_id = OBJECT_ID(N'[master].[machine_phase_assignments]'))
ALTER TABLE [master].[machine_phase_assignments] CHECK CONSTRAINT [fk_mpa_phase_type]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_mpa_rate]') AND parent_object_id = OBJECT_ID(N'[master].[machine_phase_assignments]'))
ALTER TABLE [master].[machine_phase_assignments]  WITH CHECK ADD  CONSTRAINT [ck_mpa_rate] CHECK  (([machine_rate_override] IS NULL OR [machine_rate_override]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_mpa_rate]') AND parent_object_id = OBJECT_ID(N'[master].[machine_phase_assignments]'))
ALTER TABLE [master].[machine_phase_assignments] CHECK CONSTRAINT [ck_mpa_rate]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[tr_machine_phase_assignments_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_machine_phase_assignments_audit] ON [master].[machine_phase_assignments]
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
        VALUES (''machine_phase_assignments'', ''master'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [master].[machine_phase_assignments] ENABLE TRIGGER [tr_machine_phase_assignments_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[TR_machine_phase_assignments_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [master].[TR_machine_phase_assignments_modified_at] ON [master].[machine_phase_assignments] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [master].[machine_phase_assignments] t
        INNER JOIN inserted i ON i.[machine_id] = t.[machine_id];
    END
END' 
GO
ALTER TABLE [master].[machine_phase_assignments] ENABLE TRIGGER [TR_machine_phase_assignments_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[trg_audit_master_machine_phase_assignments]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_master_machine_phase_assignments] ON [master].[machine_phase_assignments]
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
                    ''master.machine_phase_assignments'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [master].[machine_phase_assignments] ENABLE TRIGGER [trg_audit_master_machine_phase_assignments]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[machine_rate_history]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[machine_rate_history](
	[id] [uniqueidentifier] NOT NULL,
	[machine_id] [uniqueidentifier] NOT NULL,
	[rate_eur_hour] [decimal](10, 2) NOT NULL,
	[effective_from] [datetime2](7) NOT NULL,
	[effective_to] [datetime2](7) NULL,
	[changed_by] [uniqueidentifier] NULL,
	[change_reason] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
 CONSTRAINT [PK_machine_rate_history] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_mrh_machine_effective] UNIQUE NONCLUSTERED 
(
	[machine_id] ASC,
	[effective_from] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[machine_rate_history]') AND name = N'IX_machine_rate_history_changed_by_fk')
CREATE NONCLUSTERED INDEX [IX_machine_rate_history_changed_by_fk] ON [master].[machine_rate_history]
(
	[changed_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[machine_rate_history]') AND name = N'UX_mrh_one_open_period_per_machine')
CREATE UNIQUE NONCLUSTERED INDEX [UX_mrh_one_open_period_per_machine] ON [master].[machine_rate_history]
(
	[machine_id] ASC
)
WHERE ([effective_to] IS NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__machine_rate__id__7684BBF1]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machine_rate_history] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_mrh_effective_from]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machine_rate_history] ADD  CONSTRAINT [DF_mrh_effective_from]  DEFAULT (sysutcdatetime()) FOR [effective_from]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_mrh_created_at]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machine_rate_history] ADD  CONSTRAINT [DF_mrh_created_at]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_mrh_changed_by]') AND parent_object_id = OBJECT_ID(N'[master].[machine_rate_history]'))
ALTER TABLE [master].[machine_rate_history]  WITH CHECK ADD  CONSTRAINT [FK_mrh_changed_by] FOREIGN KEY([changed_by])
REFERENCES [box00_adn].[staff] ([id])
ON DELETE SET NULL
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_mrh_changed_by]') AND parent_object_id = OBJECT_ID(N'[master].[machine_rate_history]'))
ALTER TABLE [master].[machine_rate_history] CHECK CONSTRAINT [FK_mrh_changed_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_mrh_machine]') AND parent_object_id = OBJECT_ID(N'[master].[machine_rate_history]'))
ALTER TABLE [master].[machine_rate_history]  WITH CHECK ADD  CONSTRAINT [FK_mrh_machine] FOREIGN KEY([machine_id])
REFERENCES [master].[machines] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_mrh_machine]') AND parent_object_id = OBJECT_ID(N'[master].[machine_rate_history]'))
ALTER TABLE [master].[machine_rate_history] CHECK CONSTRAINT [FK_mrh_machine]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_mrh_period_coherence]') AND parent_object_id = OBJECT_ID(N'[master].[machine_rate_history]'))
ALTER TABLE [master].[machine_rate_history]  WITH CHECK ADD  CONSTRAINT [CK_mrh_period_coherence] CHECK  (([effective_to] IS NULL OR [effective_to]>[effective_from]))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_mrh_period_coherence]') AND parent_object_id = OBJECT_ID(N'[master].[machine_rate_history]'))
ALTER TABLE [master].[machine_rate_history] CHECK CONSTRAINT [CK_mrh_period_coherence]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_mrh_rate_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[machine_rate_history]'))
ALTER TABLE [master].[machine_rate_history]  WITH CHECK ADD  CONSTRAINT [CK_mrh_rate_nonneg] CHECK  (([rate_eur_hour]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_mrh_rate_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[machine_rate_history]'))
ALTER TABLE [master].[machine_rate_history] CHECK CONSTRAINT [CK_mrh_rate_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[machines]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[machines](
	[id] [uniqueidentifier] NOT NULL,
	[asset_code] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[name] [nvarchar](150) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[machine_category] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[manufacturer] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[model] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[serial_number] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[manufacture_year] [smallint] NULL,
	[purchase_date] [date] NULL,
	[location_id] [uniqueidentifier] NULL,
	[work_cell_id] [uniqueidentifier] NULL,
	[num_axes] [tinyint] NULL,
	[max_dim_x_mm] [decimal](10, 2) NULL,
	[max_dim_y_mm] [decimal](10, 2) NULL,
	[max_dim_z_mm] [decimal](10, 2) NULL,
	[max_workpiece_weight_kg] [decimal](10, 2) NULL,
	[max_spindle_rpm] [int] NULL,
	[positioning_accuracy_mm] [decimal](10, 4) NULL,
	[repeatability_mm] [decimal](10, 4) NULL,
	[tech_specs] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[machine_rate_eur_hour] [decimal](12, 4) NOT NULL,
	[status] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[maintenance_interval_hours] [decimal](10, 2) NULL,
	[last_maintenance_date] [date] NULL,
	[next_maintenance_date] [date] NULL,
	[total_hours_operated] [decimal](18, 2) NOT NULL,
	[mtbf_hours] [decimal](10, 2) NULL,
	[mttr_hours] [decimal](10, 2) NULL,
	[calibration_required] [bit] NOT NULL,
	[calibration_interval_days] [int] NULL,
	[last_calibration_date] [date] NULL,
	[next_calibration_date] [date] NULL,
	[calibration_certificate_ref] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[rated_power_kw] [decimal](10, 2) NULL,
	[avg_power_kw] [decimal](10, 2) NULL,
	[energy_class] [nvarchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[target_oee_pct] [decimal](5, 2) NULL,
	[target_availability_pct] [decimal](5, 2) NULL,
	[target_performance_pct] [decimal](5, 2) NULL,
	[target_quality_pct] [decimal](5, 2) NULL,
	[purchase_cost_eur] [decimal](18, 2) NULL,
	[depreciation_years] [smallint] NULL,
	[residual_value_eur] [decimal](18, 2) NULL,
	[insurance_value_eur] [decimal](18, 2) NULL,
	[maintenance_budget_eur_year] [decimal](18, 2) NULL,
	[opcua_endpoint] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[iot_device_id] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[is_iot_connected] [bit] NOT NULL,
	[notes] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[modified_by] [uniqueidentifier] NULL,
	[sys_start_time] [datetime2](7) GENERATED ALWAYS AS ROW START NOT NULL,
	[sys_end_time] [datetime2](7) GENERATED ALWAYS AS ROW END NOT NULL,
	[department_id] [uniqueidentifier] NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[hostname] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[ip_address] [varchar](45) COLLATE Modern_Spanish_CI_AS NULL,
	[os_version] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[amortization_months] [int] NULL,
 CONSTRAINT [pk_machines] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF, DATA_COMPRESSION = PAGE) ON [PRIMARY],
 CONSTRAINT [uq_machines_asset_code] UNIQUE NONCLUSTERED 
(
	[company_id] ASC,
	[asset_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
	PERIOD FOR SYSTEM_TIME ([sys_start_time], [sys_end_time])
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
WITH
(
SYSTEM_VERSIONING = ON (HISTORY_TABLE = [master].[machines_History])
)
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[machines]') AND name = N'IX_machines_calibration_expiry')
CREATE NONCLUSTERED INDEX [IX_machines_calibration_expiry] ON [master].[machines]
(
	[next_calibration_date] ASC,
	[company_id] ASC
)
WHERE ([is_active]=(1) AND [calibration_required]=(1) AND [next_calibration_date] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[machines]') AND name = N'IX_machines_category_status')
CREATE NONCLUSTERED INDEX [IX_machines_category_status] ON [master].[machines]
(
	[machine_category] ASC,
	[status] ASC,
	[company_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[machines]') AND name = N'IX_machines_company')
CREATE NONCLUSTERED INDEX [IX_machines_company] ON [master].[machines]
(
	[company_id] ASC
)
INCLUDE([created_at]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[machines]') AND name = N'IX_machines_created_by')
CREATE NONCLUSTERED INDEX [IX_machines_created_by] ON [master].[machines]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[machines]') AND name = N'ix_machines_department')
CREATE NONCLUSTERED INDEX [ix_machines_department] ON [master].[machines]
(
	[department_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[machines]') AND name = N'IX_machines_location_id')
CREATE NONCLUSTERED INDEX [IX_machines_location_id] ON [master].[machines]
(
	[location_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[machines]') AND name = N'IX_machines_modified_by')
CREATE NONCLUSTERED INDEX [IX_machines_modified_by] ON [master].[machines]
(
	[modified_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[machines]') AND name = N'IX_machines_next_maintenance')
CREATE NONCLUSTERED INDEX [IX_machines_next_maintenance] ON [master].[machines]
(
	[next_maintenance_date] ASC,
	[company_id] ASC
)
WHERE ([is_active]=(1) AND [next_maintenance_date] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[machines]') AND name = N'IX_machines_work_cell_id')
CREATE NONCLUSTERED INDEX [IX_machines_work_cell_id] ON [master].[machines]
(
	[work_cell_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__machines__id__35C7EB02]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machines] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__machines__machin__3A8CA01F]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machines] ADD  DEFAULT ((0.0000)) FOR [machine_rate_eur_hour]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__machines__status__3C74E891]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machines] ADD  DEFAULT ('available') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__machines__total___3E5D3103]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machines] ADD  DEFAULT ((0)) FOR [total_hours_operated]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__machines__calibr__3F51553C]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machines] ADD  DEFAULT ((0)) FOR [calibration_required]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__machines__target__40457975]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machines] ADD  DEFAULT ((85.00)) FOR [target_oee_pct]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__machines__target__422DC1E7]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machines] ADD  DEFAULT ((90.00)) FOR [target_availability_pct]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__machines__target__44160A59]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machines] ADD  DEFAULT ((95.00)) FOR [target_performance_pct]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__machines__target__45FE52CB]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machines] ADD  DEFAULT ((99.50)) FOR [target_quality_pct]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__machines__is_iot__47E69B3D]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machines] ADD  DEFAULT ((0)) FOR [is_iot_connected]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__machines__is_act__48DABF76]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machines] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__machines__create__49CEE3AF]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machines] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__machines__modifi__4BB72C21]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machines] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_machines_sys_start]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machines] ADD  CONSTRAINT [DF_machines_sys_start]  DEFAULT (sysutcdatetime()) FOR [sys_start_time]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_machines_sys_end]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machines] ADD  CONSTRAINT [DF_machines_sys_end]  DEFAULT (CONVERT([datetime2],'9999-12-31 23:59:59.9999999')) FOR [sys_end_time]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__machines__amorti__648F5D91]') AND type = 'D')
BEGIN
ALTER TABLE [master].[machines] ADD  DEFAULT ((48)) FOR [amortization_months]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[fk_machines_created_by]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines]  WITH CHECK ADD  CONSTRAINT [fk_machines_created_by] FOREIGN KEY([created_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[fk_machines_created_by]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines] CHECK CONSTRAINT [fk_machines_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[fk_machines_department]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines]  WITH CHECK ADD  CONSTRAINT [fk_machines_department] FOREIGN KEY([department_id])
REFERENCES [box00_adn].[departments] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[fk_machines_department]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines] CHECK CONSTRAINT [fk_machines_department]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[fk_machines_location]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines]  WITH CHECK ADD  CONSTRAINT [fk_machines_location] FOREIGN KEY([location_id])
REFERENCES [master].[locations] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[fk_machines_location]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines] CHECK CONSTRAINT [fk_machines_location]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[fk_machines_modified_by]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines]  WITH CHECK ADD  CONSTRAINT [fk_machines_modified_by] FOREIGN KEY([modified_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[fk_machines_modified_by]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines] CHECK CONSTRAINT [fk_machines_modified_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[fk_machines_work_cell]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines]  WITH CHECK ADD  CONSTRAINT [fk_machines_work_cell] FOREIGN KEY([work_cell_id])
REFERENCES [maintenance].[work_cells] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[fk_machines_work_cell]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines] CHECK CONSTRAINT [fk_machines_work_cell]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_master_machines_company]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines]  WITH CHECK ADD  CONSTRAINT [FK_master_machines_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_master_machines_company]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines] CHECK CONSTRAINT [FK_master_machines_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CHK_master_machines_purchase_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines]  WITH CHECK ADD  CONSTRAINT [CHK_master_machines_purchase_cost_eur_nn] CHECK  (([purchase_cost_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CHK_master_machines_purchase_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines] CHECK CONSTRAINT [CHK_master_machines_purchase_cost_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CHK_master_machines_total_hours_operated_nn]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines]  WITH CHECK ADD  CONSTRAINT [CHK_master_machines_total_hours_operated_nn] CHECK  (([total_hours_operated]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CHK_master_machines_total_hours_operated_nn]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines] CHECK CONSTRAINT [CHK_master_machines_total_hours_operated_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_machines_avail]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines]  WITH CHECK ADD  CONSTRAINT [ck_machines_avail] CHECK  (([target_availability_pct] IS NULL OR [target_availability_pct]>=(0) AND [target_availability_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_machines_avail]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines] CHECK CONSTRAINT [ck_machines_avail]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_machines_calibration_interval_days_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines]  WITH CHECK ADD  CONSTRAINT [CK_machines_calibration_interval_days_nonneg] CHECK  (([calibration_interval_days] IS NULL OR [calibration_interval_days]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_machines_calibration_interval_days_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines] CHECK CONSTRAINT [CK_machines_calibration_interval_days_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_machines_category]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines]  WITH CHECK ADD  CONSTRAINT [ck_machines_category] CHECK  (([machine_category]='phone' OR [machine_category]='tablet' OR [machine_category]='server' OR [machine_category]='network' OR [machine_category]='printer' OR [machine_category]='computer' OR [machine_category]='fixture' OR [machine_category]='tumbler' OR [machine_category]='vibratory_finisher' OR [machine_category]='degreaser' OR [machine_category]='welder' OR [machine_category]='other' OR [machine_category]='cmm' OR [machine_category]='bench' OR [machine_category]='saw' OR [machine_category]='feeder' OR [machine_category]='press_servo' OR [machine_category]='press_hydraulic' OR [machine_category]='press_mechanical' OR [machine_category]='edm_sink' OR [machine_category]='edm_wire' OR [machine_category]='grinder' OR [machine_category]='cnc_lathe' OR [machine_category]='cnc_mill'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_machines_category]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines] CHECK CONSTRAINT [ck_machines_category]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_machines_insurance_value_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines]  WITH CHECK ADD  CONSTRAINT [CK_machines_insurance_value_eur_nonneg] CHECK  (([insurance_value_eur] IS NULL OR [insurance_value_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_machines_insurance_value_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines] CHECK CONSTRAINT [CK_machines_insurance_value_eur_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_machines_maint_budget_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines]  WITH CHECK ADD  CONSTRAINT [CK_machines_maint_budget_nonneg] CHECK  (([maintenance_budget_eur_year]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_machines_maint_budget_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines] CHECK CONSTRAINT [CK_machines_maint_budget_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_machines_maintenance_interval_hours_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines]  WITH CHECK ADD  CONSTRAINT [CK_machines_maintenance_interval_hours_nonneg] CHECK  (([maintenance_interval_hours] IS NULL OR [maintenance_interval_hours]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_machines_maintenance_interval_hours_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines] CHECK CONSTRAINT [CK_machines_maintenance_interval_hours_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_machines_max_dim_x_mm_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines]  WITH CHECK ADD  CONSTRAINT [CK_machines_max_dim_x_mm_nonneg] CHECK  (([max_dim_x_mm] IS NULL OR [max_dim_x_mm]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_machines_max_dim_x_mm_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines] CHECK CONSTRAINT [CK_machines_max_dim_x_mm_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_machines_max_dim_y_mm_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines]  WITH CHECK ADD  CONSTRAINT [CK_machines_max_dim_y_mm_nonneg] CHECK  (([max_dim_y_mm] IS NULL OR [max_dim_y_mm]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_machines_max_dim_y_mm_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines] CHECK CONSTRAINT [CK_machines_max_dim_y_mm_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_machines_max_dim_z_mm_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines]  WITH CHECK ADD  CONSTRAINT [CK_machines_max_dim_z_mm_nonneg] CHECK  (([max_dim_z_mm] IS NULL OR [max_dim_z_mm]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_machines_max_dim_z_mm_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines] CHECK CONSTRAINT [CK_machines_max_dim_z_mm_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_machines_max_workpiece_weight_kg_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines]  WITH CHECK ADD  CONSTRAINT [CK_machines_max_workpiece_weight_kg_nonneg] CHECK  (([max_workpiece_weight_kg] IS NULL OR [max_workpiece_weight_kg]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_machines_max_workpiece_weight_kg_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines] CHECK CONSTRAINT [CK_machines_max_workpiece_weight_kg_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_machines_mtbf_hours_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines]  WITH CHECK ADD  CONSTRAINT [CK_machines_mtbf_hours_nonneg] CHECK  (([mtbf_hours] IS NULL OR [mtbf_hours]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_machines_mtbf_hours_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines] CHECK CONSTRAINT [CK_machines_mtbf_hours_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_machines_mttr_hours_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines]  WITH CHECK ADD  CONSTRAINT [CK_machines_mttr_hours_nonneg] CHECK  (([mttr_hours] IS NULL OR [mttr_hours]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_machines_mttr_hours_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines] CHECK CONSTRAINT [CK_machines_mttr_hours_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_machines_oee]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines]  WITH CHECK ADD  CONSTRAINT [ck_machines_oee] CHECK  (([target_oee_pct] IS NULL OR [target_oee_pct]>=(0) AND [target_oee_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_machines_oee]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines] CHECK CONSTRAINT [ck_machines_oee]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_machines_perf]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines]  WITH CHECK ADD  CONSTRAINT [ck_machines_perf] CHECK  (([target_performance_pct] IS NULL OR [target_performance_pct]>=(0) AND [target_performance_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_machines_perf]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines] CHECK CONSTRAINT [ck_machines_perf]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_machines_positioning_accuracy_mm_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines]  WITH CHECK ADD  CONSTRAINT [CK_machines_positioning_accuracy_mm_nonneg] CHECK  (([positioning_accuracy_mm] IS NULL OR [positioning_accuracy_mm]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_machines_positioning_accuracy_mm_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines] CHECK CONSTRAINT [CK_machines_positioning_accuracy_mm_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_machines_qual]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines]  WITH CHECK ADD  CONSTRAINT [ck_machines_qual] CHECK  (([target_quality_pct] IS NULL OR [target_quality_pct]>=(0) AND [target_quality_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_machines_qual]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines] CHECK CONSTRAINT [ck_machines_qual]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_machines_rate_positive]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines]  WITH CHECK ADD  CONSTRAINT [ck_machines_rate_positive] CHECK  (([machine_rate_eur_hour]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_machines_rate_positive]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines] CHECK CONSTRAINT [ck_machines_rate_positive]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_machines_repeatability_mm_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines]  WITH CHECK ADD  CONSTRAINT [CK_machines_repeatability_mm_nonneg] CHECK  (([repeatability_mm] IS NULL OR [repeatability_mm]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_machines_repeatability_mm_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines] CHECK CONSTRAINT [CK_machines_repeatability_mm_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_machines_residual_value_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines]  WITH CHECK ADD  CONSTRAINT [CK_machines_residual_value_eur_nonneg] CHECK  (([residual_value_eur] IS NULL OR [residual_value_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_machines_residual_value_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines] CHECK CONSTRAINT [CK_machines_residual_value_eur_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_machines_status]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines]  WITH CHECK ADD  CONSTRAINT [ck_machines_status] CHECK  (([status]='decommissioned' OR [status]='retired' OR [status]='breakdown' OR [status]='maintenance' OR [status]='in_use' OR [status]='available'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_machines_status]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines] CHECK CONSTRAINT [ck_machines_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_machines_tech_specs_json]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines]  WITH CHECK ADD  CONSTRAINT [ck_machines_tech_specs_json] CHECK  (([tech_specs] IS NULL OR isjson([tech_specs])=(1)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_machines_tech_specs_json]') AND parent_object_id = OBJECT_ID(N'[master].[machines]'))
ALTER TABLE [master].[machines] CHECK CONSTRAINT [ck_machines_tech_specs_json]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[tr_machines_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_machines_audit] ON [master].[machines]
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
        VALUES (''machines'', ''master'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [master].[machines] ENABLE TRIGGER [tr_machines_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[TR_machines_object_index]'))
EXEC dbo.sp_executesql @statement = N'
-- Fix trigger: @cid TINYINT -> UNIQUEIDENTIFIER
CREATE TRIGGER [master].[TR_machines_object_index]
ON [master].[machines] AFTER INSERT, UPDATE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @uuid UNIQUEIDENTIFIER, @asset_code NVARCHAR(50), @name NVARCHAR(300), @status VARCHAR(30), @cid UNIQUEIDENTIFIER;
    DECLARE @friendly NVARCHAR(300);
    DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT id, asset_code, name, status, company_id FROM inserted;
    OPEN cur; FETCH NEXT FROM cur INTO @uuid, @asset_code, @name, @status, @cid;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        SET @friendly = @asset_code + N'' - '' + @name;
        EXEC nexus.sp_object_index_upsert @uuid, ''machine'', ''master'', ''machines'', @cid, @friendly;
        FETCH NEXT FROM cur INTO @uuid, @asset_code, @name, @status, @cid;
    END;
    CLOSE cur; DEALLOCATE cur;
END;
PRINT ''TR_machines_object_index fixed'';
' 
GO
ALTER TABLE [master].[machines] ENABLE TRIGGER [TR_machines_object_index]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[trg_audit_master_machines]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_master_machines] ON [master].[machines]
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
                    ''master.machines'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [master].[machines] ENABLE TRIGGER [trg_audit_master_machines]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[trg_machines_rate_history]'))
EXEC dbo.sp_executesql @statement = N'
CREATE TRIGGER [master].[trg_machines_rate_history]
ON [master].[machines]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    -- Filtrar SOLO las filas donde machine_rate_eur_hour realmente cambiÃ³
    -- (JOIN inserted/deleted â€” cubre NULLâ†’valor, valorâ†’NULL, valorâ†’otroValor)
    IF NOT EXISTS (
        SELECT 1
        FROM inserted AS i
        INNER JOIN deleted AS d ON i.id = d.id
        WHERE (i.machine_rate_eur_hour <> d.machine_rate_eur_hour)
           OR (i.machine_rate_eur_hour IS NOT NULL AND d.machine_rate_eur_hour IS NULL)
           OR (i.machine_rate_eur_hour IS NULL     AND d.machine_rate_eur_hour IS NOT NULL)
    )
        RETURN;

    DECLARE @ahora      DATETIME2        = SYSUTCDATETIME();
    DECLARE @usuario_id UNIQUEIDENTIFIER = TRY_CAST(SESSION_CONTEXT(N''user_id'') AS UNIQUEIDENTIFIER);

    -- Construir conjunto de mÃ¡quinas con cambio real de tarifa
    SELECT
        i.id                        AS machine_id,
        i.machine_rate_eur_hour     AS nueva_tarifa,
        d.machine_rate_eur_hour     AS tarifa_anterior,
        i.company_id                AS company_id
    INTO #cambios_tarifa
    FROM inserted AS i
    INNER JOIN deleted AS d ON i.id = d.id
    WHERE (i.machine_rate_eur_hour <> d.machine_rate_eur_hour)
       OR (i.machine_rate_eur_hour IS NOT NULL AND d.machine_rate_eur_hour IS NULL)
       OR (i.machine_rate_eur_hour IS NULL     AND d.machine_rate_eur_hour IS NOT NULL);

    BEGIN TRANSACTION;
    BEGIN TRY

        -- Cierre del perÃ­odo vigente con bloqueos de concurrencia
        -- UPDLOCK: evita que otro hilo lea y luego actualice la misma fila
        -- HOLDLOCK: mantiene el bloqueo hasta COMMIT (serializable a nivel de fila)
        -- ROWLOCK: granularidad mÃ­nima para evitar escalado a tabla
        UPDATE mrh
        SET mrh.effective_to = @ahora
        FROM master.machine_rate_history AS mrh WITH (UPDLOCK, HOLDLOCK, ROWLOCK)
        INNER JOIN #cambios_tarifa AS c ON mrh.machine_id = c.machine_id
        WHERE mrh.effective_to IS NULL;

        -- Apertura de nuevo perÃ­odo con la nueva tarifa
        INSERT INTO master.machine_rate_history
            (machine_id, rate_eur_hour, effective_from, effective_to, changed_by, change_reason)
        SELECT
            c.machine_id,
            ISNULL(c.nueva_tarifa, 0),
            @ahora,
            NULL,
            @usuario_id,
            N''Cambio automÃ¡tico detectado por trigger tras UPDATE en master.machines''
        FROM #cambios_tarifa AS c;

        -- AuditorÃ­a del cambio de tarifa en maintenance.audit_ledger (tabla real verificada)
        -- Columnas: table_name, record_id, action, new_values, performed_by, performed_at,
        --           company_id, is_active, created_at, modified_at
        INSERT INTO maintenance.audit_ledger
            (table_name, record_id, action, new_values, performed_by, performed_at,
             company_id, is_active, created_at, modified_at)
        SELECT
            ''master.machines'',
            c.machine_id,
            ''RATE_CHANGED'',
            CONCAT(
                ''{"tarifa_anterior":'', ISNULL(CAST(c.tarifa_anterior AS NVARCHAR(20)), ''null''),
                '',"nueva_tarifa":'',   ISNULL(CAST(c.nueva_tarifa    AS NVARCHAR(20)), ''null''), ''}''
            ),
            ISNULL(@usuario_id, ''00000000-0000-0000-0000-000000000000''),
            @ahora,
            c.company_id,
            1,
            @ahora,
            @ahora
        FROM #cambios_tarifa AS c;

        -- Si no hay usuario en contexto, registrar evidencia adicional
        IF @usuario_id IS NULL
        BEGIN
            INSERT INTO maintenance.audit_ledger
                (table_name, record_id, action, new_values, performed_by, performed_at,
                 company_id, is_active, created_at, modified_at)
            SELECT
                ''master.machines'',
                c.machine_id,
                ''RATE_CHANGE_WITHOUT_USER_CONTEXT'',
                ''{"alerta":"Cambio de tarifa sin SESSION_CONTEXT user_id definido"}'',
                ''00000000-0000-0000-0000-000000000000'',
                @ahora,
                c.company_id,
                1,
                @ahora,
                @ahora
            FROM #cambios_tarifa AS c;
        END

        COMMIT TRANSACTION;

    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        DROP TABLE IF EXISTS #cambios_tarifa;
        THROW;
    END CATCH

    DROP TABLE IF EXISTS #cambios_tarifa;
END;
' 
GO
ALTER TABLE [master].[machines] ENABLE TRIGGER [trg_machines_rate_history]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[machines_History]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[machines_History](
	[id] [uniqueidentifier] NOT NULL,
	[asset_code] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[name] [nvarchar](150) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[machine_category] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[manufacturer] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[model] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[serial_number] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[manufacture_year] [smallint] NULL,
	[purchase_date] [date] NULL,
	[location_id] [uniqueidentifier] NULL,
	[work_cell_id] [uniqueidentifier] NULL,
	[num_axes] [tinyint] NULL,
	[max_dim_x_mm] [decimal](10, 2) NULL,
	[max_dim_y_mm] [decimal](10, 2) NULL,
	[max_dim_z_mm] [decimal](10, 2) NULL,
	[max_workpiece_weight_kg] [decimal](10, 2) NULL,
	[max_spindle_rpm] [int] NULL,
	[positioning_accuracy_mm] [decimal](10, 4) NULL,
	[repeatability_mm] [decimal](10, 4) NULL,
	[tech_specs] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[machine_rate_eur_hour] [decimal](12, 4) NOT NULL,
	[status] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[maintenance_interval_hours] [decimal](10, 2) NULL,
	[last_maintenance_date] [date] NULL,
	[next_maintenance_date] [date] NULL,
	[total_hours_operated] [decimal](18, 2) NOT NULL,
	[mtbf_hours] [decimal](10, 2) NULL,
	[mttr_hours] [decimal](10, 2) NULL,
	[calibration_required] [bit] NOT NULL,
	[calibration_interval_days] [int] NULL,
	[last_calibration_date] [date] NULL,
	[next_calibration_date] [date] NULL,
	[calibration_certificate_ref] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[rated_power_kw] [decimal](10, 2) NULL,
	[avg_power_kw] [decimal](10, 2) NULL,
	[energy_class] [nvarchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[target_oee_pct] [decimal](5, 2) NULL,
	[target_availability_pct] [decimal](5, 2) NULL,
	[target_performance_pct] [decimal](5, 2) NULL,
	[target_quality_pct] [decimal](5, 2) NULL,
	[purchase_cost_eur] [decimal](18, 2) NULL,
	[depreciation_years] [smallint] NULL,
	[residual_value_eur] [decimal](18, 2) NULL,
	[insurance_value_eur] [decimal](18, 2) NULL,
	[maintenance_budget_eur_year] [decimal](18, 2) NULL,
	[opcua_endpoint] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[iot_device_id] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[is_iot_connected] [bit] NOT NULL,
	[notes] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[modified_by] [uniqueidentifier] NULL,
	[sys_start_time] [datetime2](7) NOT NULL,
	[sys_end_time] [datetime2](7) NOT NULL,
	[department_id] [uniqueidentifier] NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[hostname] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[ip_address] [varchar](45) COLLATE Modern_Spanish_CI_AS NULL,
	[os_version] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[amortization_months] [int] NULL
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
WITH
(
DATA_COMPRESSION = PAGE
)
END
GO
SET ANSI_PADDING OFF
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[machines_History]') AND name = N'ix_machines_History')
CREATE CLUSTERED INDEX [ix_machines_History] ON [master].[machines_History]
(
	[sys_end_time] ASC,
	[sys_start_time] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF, DATA_COMPRESSION = PAGE) ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[manufacturers]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[manufacturers](
	[manufacturer_id] [uniqueidentifier] NOT NULL,
	[manufacturer_code] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[manufacturer_type] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[company_id] [uniqueidentifier] NULL,
	[supplier_id] [uniqueidentifier] NULL,
	[legal_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[quality_certification] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[country_code] [nchar](2) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[updated_at] [datetime2](7) NULL,
 CONSTRAINT [PK_manufacturers] PRIMARY KEY CLUSTERED 
(
	[manufacturer_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_manufacturers_code] UNIQUE NONCLUSTERED 
(
	[manufacturer_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[manufacturers]') AND name = N'IX_manufacturers_company_id')
CREATE NONCLUSTERED INDEX [IX_manufacturers_company_id] ON [master].[manufacturers]
(
	[company_id] ASC
)
WHERE ([company_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[manufacturers]') AND name = N'IX_manufacturers_supplier_id')
CREATE NONCLUSTERED INDEX [IX_manufacturers_supplier_id] ON [master].[manufacturers]
(
	[supplier_id] ASC
)
WHERE ([supplier_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_manufacturers_pk]') AND type = 'D')
BEGIN
ALTER TABLE [master].[manufacturers] ADD  CONSTRAINT [DF_manufacturers_pk]  DEFAULT (newsequentialid()) FOR [manufacturer_id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_manufacturers_active]') AND type = 'D')
BEGIN
ALTER TABLE [master].[manufacturers] ADD  CONSTRAINT [DF_manufacturers_active]  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_manufacturers_created_at]') AND type = 'D')
BEGIN
ALTER TABLE [master].[manufacturers] ADD  CONSTRAINT [DF_manufacturers_created_at]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_manufacturers_type]') AND parent_object_id = OBJECT_ID(N'[master].[manufacturers]'))
ALTER TABLE [master].[manufacturers]  WITH CHECK ADD  CONSTRAINT [CK_manufacturers_type] CHECK  (([manufacturer_type]='external' OR [manufacturer_type]='internal'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_manufacturers_type]') AND parent_object_id = OBJECT_ID(N'[master].[manufacturers]'))
ALTER TABLE [master].[manufacturers] CHECK CONSTRAINT [CK_manufacturers_type]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_manufacturers_type_refs]') AND parent_object_id = OBJECT_ID(N'[master].[manufacturers]'))
ALTER TABLE [master].[manufacturers]  WITH CHECK ADD  CONSTRAINT [CK_manufacturers_type_refs] CHECK  (([manufacturer_type]='internal' AND [company_id] IS NOT NULL AND [supplier_id] IS NULL OR [manufacturer_type]='external' AND [supplier_id] IS NOT NULL AND [company_id] IS NULL))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_manufacturers_type_refs]') AND parent_object_id = OBJECT_ID(N'[master].[manufacturers]'))
ALTER TABLE [master].[manufacturers] CHECK CONSTRAINT [CK_manufacturers_type_refs]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[TR_manufacturers_audit]'))
EXEC dbo.sp_executesql @statement = N'
CREATE TRIGGER [master].[TR_manufacturers_audit]
ON [master].[manufacturers]
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            ''master'', ''manufacturers'',
            CAST(i.manufacturer_id AS NVARCHAR(40)),
            ''INSERT'',
            ''manufacturer_code+type'',
            NULL,
            CONCAT(''code='', i.manufacturer_code, ''|type='', i.manufacturer_type,
                   ''|legal_name='', i.legal_name),
            NULL, NULL
        FROM inserted i;
    END

    IF EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            ''master'', ''manufacturers'',
            CAST(i.manufacturer_id AS NVARCHAR(40)),
            ''UPDATE'',
            ''datos_fabricante'',
            CONCAT(''code='', d.manufacturer_code, ''|type='', d.manufacturer_type,
                   ''|legal_name='', d.legal_name, ''|is_active='', d.is_active),
            CONCAT(''code='', i.manufacturer_code, ''|type='', i.manufacturer_type,
                   ''|legal_name='', i.legal_name, ''|is_active='', i.is_active),
            NULL, NULL
        FROM inserted i
        JOIN deleted d ON d.manufacturer_id = i.manufacturer_id;
    END

    IF NOT EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            ''master'', ''manufacturers'',
            CAST(d.manufacturer_id AS NVARCHAR(40)),
            ''DELETE'',
            ''manufacturer_code'',
            d.manufacturer_code,
            NULL,
            NULL, NULL
        FROM deleted d;
    END
END;
' 
GO
ALTER TABLE [master].[manufacturers] ENABLE TRIGGER [TR_manufacturers_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[manufacturing_phase_types]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[manufacturing_phase_types](
	[id] [uniqueidentifier] NOT NULL,
	[code] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[name] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[default_sequence] [int] NOT NULL,
	[is_subcontractable] [bit] NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[machine_rate_eur_hour] [decimal](12, 4) NOT NULL,
	[can_overlap] [bit] NOT NULL,
	[machine_time_pct] [decimal](5, 2) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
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
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__manufacturin__id__48EFCE0F]') AND type = 'D')
BEGIN
ALTER TABLE [master].[manufacturing_phase_types] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__manufactu__defau__49E3F248]') AND type = 'D')
BEGIN
ALTER TABLE [master].[manufacturing_phase_types] ADD  DEFAULT ((0)) FOR [default_sequence]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__manufactu__is_su__4AD81681]') AND type = 'D')
BEGIN
ALTER TABLE [master].[manufacturing_phase_types] ADD  DEFAULT ((1)) FOR [is_subcontractable]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__manufactu__is_ac__4BCC3ABA]') AND type = 'D')
BEGIN
ALTER TABLE [master].[manufacturing_phase_types] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__manufactu__creat__4CC05EF3]') AND type = 'D')
BEGIN
ALTER TABLE [master].[manufacturing_phase_types] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__manufactu__modif__4DB4832C]') AND type = 'D')
BEGIN
ALTER TABLE [master].[manufacturing_phase_types] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__manufactu__machi__1CFC3D38]') AND type = 'D')
BEGIN
ALTER TABLE [master].[manufacturing_phase_types] ADD  DEFAULT ((0.00)) FOR [machine_rate_eur_hour]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__manufactu__can_o__2F1AED73]') AND type = 'D')
BEGIN
ALTER TABLE [master].[manufacturing_phase_types] ADD  DEFAULT ((0)) FOR [can_overlap]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__manufactu__machi__300F11AC]') AND type = 'D')
BEGIN
ALTER TABLE [master].[manufacturing_phase_types] ADD  DEFAULT ((100.00)) FOR [machine_time_pct]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_mpt_machine_rate_positive]') AND parent_object_id = OBJECT_ID(N'[master].[manufacturing_phase_types]'))
ALTER TABLE [master].[manufacturing_phase_types]  WITH CHECK ADD  CONSTRAINT [ck_mpt_machine_rate_positive] CHECK  (([machine_rate_eur_hour]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_mpt_machine_rate_positive]') AND parent_object_id = OBJECT_ID(N'[master].[manufacturing_phase_types]'))
ALTER TABLE [master].[manufacturing_phase_types] CHECK CONSTRAINT [ck_mpt_machine_rate_positive]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_mpt_machine_time_pct]') AND parent_object_id = OBJECT_ID(N'[master].[manufacturing_phase_types]'))
ALTER TABLE [master].[manufacturing_phase_types]  WITH CHECK ADD  CONSTRAINT [ck_mpt_machine_time_pct] CHECK  (([machine_time_pct]>=(0) AND [machine_time_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_mpt_machine_time_pct]') AND parent_object_id = OBJECT_ID(N'[master].[manufacturing_phase_types]'))
ALTER TABLE [master].[manufacturing_phase_types] CHECK CONSTRAINT [ck_mpt_machine_time_pct]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[tr_manufacturing_phase_types_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_manufacturing_phase_types_audit] ON [master].[manufacturing_phase_types]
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
        VALUES (''manufacturing_phase_types'', ''master'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [master].[manufacturing_phase_types] ENABLE TRIGGER [tr_manufacturing_phase_types_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[TR_manufacturing_phase_types_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [master].[TR_manufacturing_phase_types_modified_at] ON [master].[manufacturing_phase_types] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [master].[manufacturing_phase_types] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [master].[manufacturing_phase_types] ENABLE TRIGGER [TR_manufacturing_phase_types_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[trg_audit_master_manufacturing_phase_types]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_master_manufacturing_phase_types] ON [master].[manufacturing_phase_types]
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
                    ''master.manufacturing_phase_types'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [master].[manufacturing_phase_types] ENABLE TRIGGER [trg_audit_master_manufacturing_phase_types]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[master_data_requests]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[master_data_requests](
	[request_id] [uniqueidentifier] NOT NULL,
	[master_table_name] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[requested_value] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[requested_context] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[requested_by] [uniqueidentifier] NOT NULL,
	[requested_at] [datetime2](7) NOT NULL,
	[status] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[assigned_to] [uniqueidentifier] NULL,
	[resolved_at] [datetime2](7) NULL,
	[resolved_by] [uniqueidentifier] NULL,
	[resolution_master_record_id] [uniqueidentifier] NULL,
	[blocked_operation_id] [uniqueidentifier] NULL,
	[blocked_operation_resumed_at] [datetime2](7) NULL,
 CONSTRAINT [PK_master_data_requests] PRIMARY KEY CLUSTERED 
(
	[request_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[master_data_requests]') AND name = N'IX_master_data_requests_assigned_to')
CREATE NONCLUSTERED INDEX [IX_master_data_requests_assigned_to] ON [master].[master_data_requests]
(
	[assigned_to] ASC
)
WHERE ([assigned_to] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[master_data_requests]') AND name = N'IX_master_data_requests_requested_by')
CREATE NONCLUSTERED INDEX [IX_master_data_requests_requested_by] ON [master].[master_data_requests]
(
	[requested_by] ASC,
	[requested_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[master_data_requests]') AND name = N'IX_master_data_requests_status')
CREATE NONCLUSTERED INDEX [IX_master_data_requests_status] ON [master].[master_data_requests]
(
	[status] ASC
)
INCLUDE([master_table_name],[requested_at]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_master_data_requests_pk]') AND type = 'D')
BEGIN
ALTER TABLE [master].[master_data_requests] ADD  CONSTRAINT [DF_master_data_requests_pk]  DEFAULT (newsequentialid()) FOR [request_id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_master_data_requests_at]') AND type = 'D')
BEGIN
ALTER TABLE [master].[master_data_requests] ADD  CONSTRAINT [DF_master_data_requests_at]  DEFAULT (sysutcdatetime()) FOR [requested_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_master_data_requests_status]') AND type = 'D')
BEGIN
ALTER TABLE [master].[master_data_requests] ADD  CONSTRAINT [DF_master_data_requests_status]  DEFAULT ('pending') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_master_data_requests_status]') AND parent_object_id = OBJECT_ID(N'[master].[master_data_requests]'))
ALTER TABLE [master].[master_data_requests]  WITH CHECK ADD  CONSTRAINT [CK_master_data_requests_status] CHECK  (([status]='escalated' OR [status]='rejected' OR [status]='resolved' OR [status]='in_progress' OR [status]='pending'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_master_data_requests_status]') AND parent_object_id = OBJECT_ID(N'[master].[master_data_requests]'))
ALTER TABLE [master].[master_data_requests] CHECK CONSTRAINT [CK_master_data_requests_status]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[TR_master_data_requests_audit]'))
EXEC dbo.sp_executesql @statement = N'
CREATE TRIGGER [master].[TR_master_data_requests_audit]
ON [master].[master_data_requests]
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            ''master'', ''master_data_requests'',
            CAST(i.request_id AS NVARCHAR(40)),
            ''INSERT'',
            ''tabla+status'',
            NULL,
            CONCAT(''tabla='', i.master_table_name,
                   ''|valor='', ISNULL(i.requested_value, ''(sin valor)''),
                   ''|status='', i.status),
            i.requested_by, NULL
        FROM inserted i;
    END

    IF EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            ''master'', ''master_data_requests'',
            CAST(i.request_id AS NVARCHAR(40)),
            ''UPDATE'',
            ''status'',
            CONCAT(''status='', d.status,
                   ''|assigned_to='', CAST(ISNULL(d.assigned_to, CAST('''' AS UNIQUEIDENTIFIER)) AS NVARCHAR(40))),
            CONCAT(''status='', i.status,
                   ''|assigned_to='', CAST(ISNULL(i.assigned_to, CAST('''' AS UNIQUEIDENTIFIER)) AS NVARCHAR(40))),
            i.requested_by, NULL
        FROM inserted i
        JOIN deleted d ON d.request_id = i.request_id;
    END

    IF NOT EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            ''master'', ''master_data_requests'',
            CAST(d.request_id AS NVARCHAR(40)),
            ''DELETE'',
            ''tabla+status'',
            CONCAT(d.master_table_name, ''|'', d.status),
            NULL,
            NULL, NULL
        FROM deleted d;
    END
END;
' 
GO
ALTER TABLE [master].[master_data_requests] ENABLE TRIGGER [TR_master_data_requests_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[material_specifications]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[material_specifications](
	[spec_id] [int] IDENTITY(1,1) NOT NULL,
	[spec_code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[material_name] [varchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[material_grade] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[description] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[carbon_min] [decimal](5, 3) NULL,
	[carbon_max] [decimal](5, 3) NULL,
	[manganese_min] [decimal](5, 3) NULL,
	[manganese_max] [decimal](5, 3) NULL,
	[silicon_min] [decimal](5, 3) NULL,
	[silicon_max] [decimal](5, 3) NULL,
	[phosphorus_max] [decimal](5, 4) NULL,
	[sulfur_max] [decimal](5, 4) NULL,
	[chromium_min] [decimal](5, 3) NULL,
	[chromium_max] [decimal](5, 3) NULL,
	[yield_strength_min] [int] NULL,
	[yield_strength_max] [int] NULL,
	[tensile_strength_min] [int] NULL,
	[tensile_strength_max] [int] NULL,
	[elongation_min] [int] NULL,
	[hardness_min] [int] NULL,
	[hardness_max] [int] NULL,
	[applicable_standards] [varchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[created_date] [datetime2](7) NULL,
	[active_status] [bit] NULL,
PRIMARY KEY CLUSTERED 
(
	[spec_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[spec_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[material_specifications]') AND name = N'idx_material_specs_grade')
CREATE NONCLUSTERED INDEX [idx_material_specs_grade] ON [master].[material_specifications]
(
	[material_grade] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__material___creat__7E8FF20D]') AND type = 'D')
BEGIN
ALTER TABLE [master].[material_specifications] ADD  DEFAULT (getutcdate()) FOR [created_date]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__material___activ__7F841646]') AND type = 'D')
BEGIN
ALTER TABLE [master].[material_specifications] ADD  DEFAULT ((1)) FOR [active_status]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[materials]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[materials](
	[id] [uniqueidentifier] NOT NULL,
	[code] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[name] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[material_group] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[density_kg_m3] [decimal](10, 2) NULL,
	[hardness_hrc] [decimal](5, 1) NULL,
	[tensile_strength_mpa] [int] NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[modified_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
	[yield_strength_mpa] [int] NULL,
	[shear_strength_mpa] [int] NULL,
	[elongation_pct] [decimal](5, 2) NULL,
	[material_norm] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[material_family] [varchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[country_of_origin_iso2] [char](2) COLLATE Modern_Spanish_CI_AS NULL,
	[cn_code] [varchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[cbam_goods] [bit] NOT NULL,
	[pcf_default_kg_per_kg] [decimal](8, 4) NULL,
	[pcf_method_default] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [pk_materials] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_materials_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[materials]') AND name = N'IX_materials_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_materials_created_by_fk] ON [master].[materials]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__materials__id__04E4BC85]') AND type = 'D')
BEGIN
ALTER TABLE [master].[materials] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__materials__creat__05D8E0BE]') AND type = 'D')
BEGIN
ALTER TABLE [master].[materials] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__materials__modif__06CD04F7]') AND type = 'D')
BEGIN
ALTER TABLE [master].[materials] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__materials__is_ac__07C12930]') AND type = 'D')
BEGIN
ALTER TABLE [master].[materials] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__materials__cbam___1FBD725C]') AND type = 'D')
BEGIN
ALTER TABLE [master].[materials] ADD  DEFAULT ((0)) FOR [cbam_goods]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_materials_created_by]') AND parent_object_id = OBJECT_ID(N'[master].[materials]'))
ALTER TABLE [master].[materials]  WITH CHECK ADD  CONSTRAINT [FK_materials_created_by] FOREIGN KEY([created_by])
REFERENCES [dome_iam].[users] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_materials_created_by]') AND parent_object_id = OBJECT_ID(N'[master].[materials]'))
ALTER TABLE [master].[materials] CHECK CONSTRAINT [FK_materials_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_materials_elongation_pct_pct]') AND parent_object_id = OBJECT_ID(N'[master].[materials]'))
ALTER TABLE [master].[materials]  WITH CHECK ADD  CONSTRAINT [CK_materials_elongation_pct_pct] CHECK  (([elongation_pct] IS NULL OR [elongation_pct]>=(0) AND [elongation_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_materials_elongation_pct_pct]') AND parent_object_id = OBJECT_ID(N'[master].[materials]'))
ALTER TABLE [master].[materials] CHECK CONSTRAINT [CK_materials_elongation_pct_pct]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_materials_group]') AND parent_object_id = OBJECT_ID(N'[master].[materials]'))
ALTER TABLE [master].[materials]  WITH CHECK ADD  CONSTRAINT [ck_materials_group] CHECK  (([material_group]='aluminium' OR [material_group]='copper' OR [material_group]='other' OR [material_group]='polymer' OR [material_group]='bronze' OR [material_group]='spring_steel' OR [material_group]='carbide' OR [material_group]='hss' OR [material_group]='steel'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_materials_group]') AND parent_object_id = OBJECT_ID(N'[master].[materials]'))
ALTER TABLE [master].[materials] CHECK CONSTRAINT [ck_materials_group]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[tr_materials_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_materials_audit] ON [master].[materials]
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
        VALUES (''materials'', ''master'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [master].[materials] ENABLE TRIGGER [tr_materials_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[TR_materials_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [master].[TR_materials_modified_at] ON [master].[materials] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [master].[materials] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [master].[materials] ENABLE TRIGGER [TR_materials_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[trg_audit_master_materials]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_master_materials] ON [master].[materials]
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
                    ''master.materials'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [master].[materials] ENABLE TRIGGER [trg_audit_master_materials]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[mdct_component_types]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[mdct_component_types](
	[id] [int] IDENTITY(1,1) NOT NULL,
	[code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[name_es] [nvarchar](120) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[name_en] [nvarchar](120) COLLATE Modern_Spanish_CI_AS NULL,
	[manual_section] [varchar](15) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[mdct_range_id] [int] NOT NULL,
	[default_material] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[default_hardness] [varchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[is_normalized] [bit] NOT NULL,
	[typical_min_qty] [int] NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[sort_order] [int] NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[modified_at] [datetime2](3) NOT NULL,
 CONSTRAINT [PK_mdct_component_types] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_mdct_component_types_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[mdct_component_types]') AND name = N'IX_master_mdct_component_types_mdct_range_id_fk')
CREATE NONCLUSTERED INDEX [IX_master_mdct_component_types_mdct_range_id_fk] ON [master].[mdct_component_types]
(
	[mdct_range_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__mdct_comp__is_no__0672A1A5]') AND type = 'D')
BEGIN
ALTER TABLE [master].[mdct_component_types] ADD  DEFAULT ((0)) FOR [is_normalized]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__mdct_comp__sort___0766C5DE]') AND type = 'D')
BEGIN
ALTER TABLE [master].[mdct_component_types] ADD  DEFAULT ((0)) FOR [sort_order]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__mdct_comp__is_ac__085AEA17]') AND type = 'D')
BEGIN
ALTER TABLE [master].[mdct_component_types] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__mdct_comp__creat__094F0E50]') AND type = 'D')
BEGIN
ALTER TABLE [master].[mdct_component_types] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__mdct_comp__modif__0A433289]') AND type = 'D')
BEGIN
ALTER TABLE [master].[mdct_component_types] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_mdct_component_types_range]') AND parent_object_id = OBJECT_ID(N'[master].[mdct_component_types]'))
ALTER TABLE [master].[mdct_component_types]  WITH CHECK ADD  CONSTRAINT [FK_mdct_component_types_range] FOREIGN KEY([mdct_range_id])
REFERENCES [engineering].[mdct_position_ranges] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_mdct_component_types_range]') AND parent_object_id = OBJECT_ID(N'[master].[mdct_component_types]'))
ALTER TABLE [master].[mdct_component_types] CHECK CONSTRAINT [FK_mdct_component_types_range]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[milestone_delay_reasons]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[milestone_delay_reasons](
	[id] [int] IDENTITY(1,1) NOT NULL,
	[code] [varchar](40) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[name_es] [nvarchar](120) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[name_ca] [nvarchar](120) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[name_en] [nvarchar](120) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[name_pt] [nvarchar](120) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[category] [varchar](40) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_active] [bit] NOT NULL,
	[is_demo_data] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_mdr_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_mdr_is_active]') AND type = 'D')
BEGIN
ALTER TABLE [master].[milestone_delay_reasons] ADD  CONSTRAINT [DF_mdr_is_active]  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_milestone_delay_reasons_is_demo]') AND type = 'D')
BEGIN
ALTER TABLE [master].[milestone_delay_reasons] ADD  CONSTRAINT [DF_milestone_delay_reasons_is_demo]  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_mdr_created_at]') AND type = 'D')
BEGIN
ALTER TABLE [master].[milestone_delay_reasons] ADD  CONSTRAINT [DF_mdr_created_at]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[mime_types]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[mime_types](
	[id] [smallint] IDENTITY(1,1) NOT NULL,
	[mime_type] [varchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[extension] [varchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[description] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
 CONSTRAINT [pk_mime_types] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_mime_types_mime_type] UNIQUE NONCLUSTERED 
(
	[mime_type] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[df_mt_is_active]') AND type = 'D')
BEGIN
ALTER TABLE [master].[mime_types] ADD  CONSTRAINT [df_mt_is_active]  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[df_mt_created_at]') AND type = 'D')
BEGIN
ALTER TABLE [master].[mime_types] ADD  CONSTRAINT [df_mt_created_at]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[minimum_stock_levels]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[minimum_stock_levels](
	[level_id] [uniqueidentifier] NOT NULL,
	[item_id] [uniqueidentifier] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[min_qty] [decimal](18, 4) NOT NULL,
	[max_qty] [decimal](18, 4) NOT NULL,
	[reorder_qty] [decimal](18, 4) NULL,
	[set_by_user_id] [uniqueidentifier] NOT NULL,
	[set_at] [datetime2](7) NOT NULL,
	[rationale] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[valid_from] [datetime2](7) NOT NULL,
	[valid_to] [datetime2](7) NULL,
	[superseded_by] [uniqueidentifier] NULL,
 CONSTRAINT [PK_minimum_stock_levels] PRIMARY KEY CLUSTERED 
(
	[level_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[minimum_stock_levels]') AND name = N'IX_minimum_stock_levels_item')
CREATE NONCLUSTERED INDEX [IX_minimum_stock_levels_item] ON [master].[minimum_stock_levels]
(
	[item_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[minimum_stock_levels]') AND name = N'IX_minimum_stock_levels_vigente')
CREATE NONCLUSTERED INDEX [IX_minimum_stock_levels_vigente] ON [master].[minimum_stock_levels]
(
	[item_id] ASC,
	[company_id] ASC
)
WHERE ([valid_to] IS NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_minimum_stock_levels_pk]') AND type = 'D')
BEGIN
ALTER TABLE [master].[minimum_stock_levels] ADD  CONSTRAINT [DF_minimum_stock_levels_pk]  DEFAULT (newsequentialid()) FOR [level_id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_minimum_stock_levels_set_at]') AND type = 'D')
BEGIN
ALTER TABLE [master].[minimum_stock_levels] ADD  CONSTRAINT [DF_minimum_stock_levels_set_at]  DEFAULT (sysutcdatetime()) FOR [set_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_minimum_stock_levels_valid_from]') AND type = 'D')
BEGIN
ALTER TABLE [master].[minimum_stock_levels] ADD  CONSTRAINT [DF_minimum_stock_levels_valid_from]  DEFAULT (sysutcdatetime()) FOR [valid_from]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_minimum_stock_levels_superseded]') AND parent_object_id = OBJECT_ID(N'[master].[minimum_stock_levels]'))
ALTER TABLE [master].[minimum_stock_levels]  WITH CHECK ADD  CONSTRAINT [FK_minimum_stock_levels_superseded] FOREIGN KEY([superseded_by])
REFERENCES [master].[minimum_stock_levels] ([level_id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_minimum_stock_levels_superseded]') AND parent_object_id = OBJECT_ID(N'[master].[minimum_stock_levels]'))
ALTER TABLE [master].[minimum_stock_levels] CHECK CONSTRAINT [FK_minimum_stock_levels_superseded]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_minimum_stock_levels_min_max]') AND parent_object_id = OBJECT_ID(N'[master].[minimum_stock_levels]'))
ALTER TABLE [master].[minimum_stock_levels]  WITH CHECK ADD  CONSTRAINT [CK_minimum_stock_levels_min_max] CHECK  (([max_qty]>=[min_qty]))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_minimum_stock_levels_min_max]') AND parent_object_id = OBJECT_ID(N'[master].[minimum_stock_levels]'))
ALTER TABLE [master].[minimum_stock_levels] CHECK CONSTRAINT [CK_minimum_stock_levels_min_max]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_minimum_stock_levels_min_positive]') AND parent_object_id = OBJECT_ID(N'[master].[minimum_stock_levels]'))
ALTER TABLE [master].[minimum_stock_levels]  WITH CHECK ADD  CONSTRAINT [CK_minimum_stock_levels_min_positive] CHECK  (([min_qty]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_minimum_stock_levels_min_positive]') AND parent_object_id = OBJECT_ID(N'[master].[minimum_stock_levels]'))
ALTER TABLE [master].[minimum_stock_levels] CHECK CONSTRAINT [CK_minimum_stock_levels_min_positive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[trg_audit_master_minimum_stock_levels]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [master].[trg_audit_master_minimum_stock_levels] ON [master].[minimum_stock_levels]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''master.minimum_stock_levels'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [master].[minimum_stock_levels] ENABLE TRIGGER [trg_audit_master_minimum_stock_levels]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[mtm_standard_times]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[mtm_standard_times](
	[id] [uniqueidentifier] NOT NULL,
	[phase_type_id] [uniqueidentifier] NOT NULL,
	[complexity_level] [varchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[standard_minutes] [decimal](10, 2) NOT NULL,
	[tolerance_pct] [decimal](5, 2) NOT NULL,
	[material_category] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[modified_by] [uniqueidentifier] NULL,
	[company_id] [uniqueidentifier] NOT NULL,
 CONSTRAINT [pk_mtm_standard_times] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[mtm_standard_times]') AND name = N'ix_mtm_phase_type')
CREATE NONCLUSTERED INDEX [ix_mtm_phase_type] ON [master].[mtm_standard_times]
(
	[phase_type_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[mtm_standard_times]') AND name = N'IX_mtm_standard_times_company_id')
CREATE NONCLUSTERED INDEX [IX_mtm_standard_times_company_id] ON [master].[mtm_standard_times]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[mtm_standard_times]') AND name = N'IX_mtm_standard_times_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_mtm_standard_times_created_by_fk] ON [master].[mtm_standard_times]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[mtm_standard_times]') AND name = N'uix_mtm_phase_complexity_material')
CREATE UNIQUE NONCLUSTERED INDEX [uix_mtm_phase_complexity_material] ON [master].[mtm_standard_times]
(
	[phase_type_id] ASC,
	[complexity_level] ASC,
	[material_category] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__mtm_standard__id__2DF1BF10]') AND type = 'D')
BEGIN
ALTER TABLE [master].[mtm_standard_times] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__mtm_stand__compl__2EE5E349]') AND type = 'D')
BEGIN
ALTER TABLE [master].[mtm_standard_times] ADD  DEFAULT ('medium') FOR [complexity_level]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__mtm_stand__toler__2FDA0782]') AND type = 'D')
BEGIN
ALTER TABLE [master].[mtm_standard_times] ADD  DEFAULT ((15.00)) FOR [tolerance_pct]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__mtm_stand__is_ac__31C24FF4]') AND type = 'D')
BEGIN
ALTER TABLE [master].[mtm_standard_times] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__mtm_stand__creat__32B6742D]') AND type = 'D')
BEGIN
ALTER TABLE [master].[mtm_standard_times] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__mtm_stand__modif__33AA9866]') AND type = 'D')
BEGIN
ALTER TABLE [master].[mtm_standard_times] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_master_mtm_standard_times_company]') AND parent_object_id = OBJECT_ID(N'[master].[mtm_standard_times]'))
ALTER TABLE [master].[mtm_standard_times]  WITH CHECK ADD  CONSTRAINT [FK_master_mtm_standard_times_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_master_mtm_standard_times_company]') AND parent_object_id = OBJECT_ID(N'[master].[mtm_standard_times]'))
ALTER TABLE [master].[mtm_standard_times] CHECK CONSTRAINT [FK_master_mtm_standard_times_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[fk_mtm_phase_type]') AND parent_object_id = OBJECT_ID(N'[master].[mtm_standard_times]'))
ALTER TABLE [master].[mtm_standard_times]  WITH CHECK ADD  CONSTRAINT [fk_mtm_phase_type] FOREIGN KEY([phase_type_id])
REFERENCES [master].[manufacturing_phase_types] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[fk_mtm_phase_type]') AND parent_object_id = OBJECT_ID(N'[master].[mtm_standard_times]'))
ALTER TABLE [master].[mtm_standard_times] CHECK CONSTRAINT [fk_mtm_phase_type]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_mtm_standard_times_created_by]') AND parent_object_id = OBJECT_ID(N'[master].[mtm_standard_times]'))
ALTER TABLE [master].[mtm_standard_times]  WITH CHECK ADD  CONSTRAINT [FK_mtm_standard_times_created_by] FOREIGN KEY([created_by])
REFERENCES [dome_iam].[users] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_mtm_standard_times_created_by]') AND parent_object_id = OBJECT_ID(N'[master].[mtm_standard_times]'))
ALTER TABLE [master].[mtm_standard_times] CHECK CONSTRAINT [FK_mtm_standard_times_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_mtm_complexity]') AND parent_object_id = OBJECT_ID(N'[master].[mtm_standard_times]'))
ALTER TABLE [master].[mtm_standard_times]  WITH CHECK ADD  CONSTRAINT [ck_mtm_complexity] CHECK  (([complexity_level]='complex' OR [complexity_level]='medium' OR [complexity_level]='simple'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_mtm_complexity]') AND parent_object_id = OBJECT_ID(N'[master].[mtm_standard_times]'))
ALTER TABLE [master].[mtm_standard_times] CHECK CONSTRAINT [ck_mtm_complexity]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_mtm_standard_times_standard_minutes_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[mtm_standard_times]'))
ALTER TABLE [master].[mtm_standard_times]  WITH CHECK ADD  CONSTRAINT [CK_mtm_standard_times_standard_minutes_nonneg] CHECK  (([standard_minutes] IS NULL OR [standard_minutes]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_mtm_standard_times_standard_minutes_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[mtm_standard_times]'))
ALTER TABLE [master].[mtm_standard_times] CHECK CONSTRAINT [CK_mtm_standard_times_standard_minutes_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_mtm_std_minutes]') AND parent_object_id = OBJECT_ID(N'[master].[mtm_standard_times]'))
ALTER TABLE [master].[mtm_standard_times]  WITH CHECK ADD  CONSTRAINT [ck_mtm_std_minutes] CHECK  (([standard_minutes]>(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_mtm_std_minutes]') AND parent_object_id = OBJECT_ID(N'[master].[mtm_standard_times]'))
ALTER TABLE [master].[mtm_standard_times] CHECK CONSTRAINT [ck_mtm_std_minutes]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_mtm_tolerance]') AND parent_object_id = OBJECT_ID(N'[master].[mtm_standard_times]'))
ALTER TABLE [master].[mtm_standard_times]  WITH CHECK ADD  CONSTRAINT [ck_mtm_tolerance] CHECK  (([tolerance_pct]>=(0) AND [tolerance_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_mtm_tolerance]') AND parent_object_id = OBJECT_ID(N'[master].[mtm_standard_times]'))
ALTER TABLE [master].[mtm_standard_times] CHECK CONSTRAINT [ck_mtm_tolerance]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[tr_mtm_standard_times_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_mtm_standard_times_audit] ON [master].[mtm_standard_times]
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
        VALUES (''mtm_standard_times'', ''master'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [master].[mtm_standard_times] ENABLE TRIGGER [tr_mtm_standard_times_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[TR_mtm_standard_times_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [master].[TR_mtm_standard_times_modified_at] ON [master].[mtm_standard_times] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [master].[mtm_standard_times] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [master].[mtm_standard_times] ENABLE TRIGGER [TR_mtm_standard_times_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[trg_audit_master_mtm_standard_times]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_master_mtm_standard_times] ON [master].[mtm_standard_times]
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
                    ''master.mtm_standard_times'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [master].[mtm_standard_times] ENABLE TRIGGER [trg_audit_master_mtm_standard_times]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[nexus_object_types]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[nexus_object_types](
	[id] [smallint] IDENTITY(1,1) NOT NULL,
	[name] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
 CONSTRAINT [pk_nexus_object_types] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_nexus_object_types_name] UNIQUE NONCLUSTERED 
(
	[name] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[df_not_is_active]') AND type = 'D')
BEGIN
ALTER TABLE [master].[nexus_object_types] ADD  CONSTRAINT [df_not_is_active]  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[df_not_created_at]') AND type = 'D')
BEGIN
ALTER TABLE [master].[nexus_object_types] ADD  CONSTRAINT [df_not_created_at]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[normalized_components]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[normalized_components](
	[id] [uniqueidentifier] NOT NULL,
	[internal_code] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[component_category] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[default_material_id] [uniqueidentifier] NULL,
	[is_consumable] [bit] NOT NULL,
	[is_standard_market] [bit] NOT NULL,
	[min_stock_global] [int] NOT NULL,
	[reorder_quantity] [int] NOT NULL,
	[barcode_format] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[modified_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
	[manufacturer] [varchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[catalog_reference] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[dimensions] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[material] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[load_capacity] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[color_code] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[unit_price_eur] [decimal](10, 2) NULL,
	[supplier_id] [uniqueidentifier] NULL,
	[lead_time_days] [int] NULL,
	[min_order_qty] [int] NOT NULL,
	[current_stock] [int] NOT NULL,
	[reorder_point] [int] NOT NULL,
	[paver_internal_code] [varchar](15) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [pk_normalized_components] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_normalized_components_code] UNIQUE NONCLUSTERED 
(
	[internal_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[normalized_components]') AND name = N'ix_nc_category')
CREATE NONCLUSTERED INDEX [ix_nc_category] ON [master].[normalized_components]
(
	[component_category] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[normalized_components]') AND name = N'IX_nc_low_stock')
CREATE NONCLUSTERED INDEX [IX_nc_low_stock] ON [master].[normalized_components]
(
	[current_stock] ASC,
	[reorder_point] ASC
)
INCLUDE([internal_code],[name],[component_category],[manufacturer]) 
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[normalized_components]') AND name = N'IX_normalized_components_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_normalized_components_created_by_fk] ON [master].[normalized_components]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[normalized_components]') AND name = N'IX_normalized_components_default_material_id')
CREATE NONCLUSTERED INDEX [IX_normalized_components_default_material_id] ON [master].[normalized_components]
(
	[default_material_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[normalized_components]') AND name = N'IX_normalized_components_supplier_id_fk')
CREATE NONCLUSTERED INDEX [IX_normalized_components_supplier_id_fk] ON [master].[normalized_components]
(
	[supplier_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__normalized_c__id__34F3C25A]') AND type = 'D')
BEGIN
ALTER TABLE [master].[normalized_components] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__normalize__is_co__35E7E693]') AND type = 'D')
BEGIN
ALTER TABLE [master].[normalized_components] ADD  DEFAULT ((0)) FOR [is_consumable]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__normalize__is_st__36DC0ACC]') AND type = 'D')
BEGIN
ALTER TABLE [master].[normalized_components] ADD  DEFAULT ((1)) FOR [is_standard_market]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__normalize__min_s__37D02F05]') AND type = 'D')
BEGIN
ALTER TABLE [master].[normalized_components] ADD  DEFAULT ((0)) FOR [min_stock_global]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__normalize__reord__38C4533E]') AND type = 'D')
BEGIN
ALTER TABLE [master].[normalized_components] ADD  DEFAULT ((0)) FOR [reorder_quantity]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__normalize__barco__39B87777]') AND type = 'D')
BEGIN
ALTER TABLE [master].[normalized_components] ADD  DEFAULT ('CODE128') FOR [barcode_format]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__normalize__creat__3AAC9BB0]') AND type = 'D')
BEGIN
ALTER TABLE [master].[normalized_components] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__normalize__modif__3BA0BFE9]') AND type = 'D')
BEGIN
ALTER TABLE [master].[normalized_components] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__normalize__is_ac__3C94E422]') AND type = 'D')
BEGIN
ALTER TABLE [master].[normalized_components] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__normalize__min_o__1413882A]') AND type = 'D')
BEGIN
ALTER TABLE [master].[normalized_components] ADD  DEFAULT ((1)) FOR [min_order_qty]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__normalize__curre__1507AC63]') AND type = 'D')
BEGIN
ALTER TABLE [master].[normalized_components] ADD  DEFAULT ((0)) FOR [current_stock]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__normalize__reord__15FBD09C]') AND type = 'D')
BEGIN
ALTER TABLE [master].[normalized_components] ADD  DEFAULT ((5)) FOR [reorder_point]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[fk_nc_default_material]') AND parent_object_id = OBJECT_ID(N'[master].[normalized_components]'))
ALTER TABLE [master].[normalized_components]  WITH CHECK ADD  CONSTRAINT [fk_nc_default_material] FOREIGN KEY([default_material_id])
REFERENCES [master].[materials] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[fk_nc_default_material]') AND parent_object_id = OBJECT_ID(N'[master].[normalized_components]'))
ALTER TABLE [master].[normalized_components] CHECK CONSTRAINT [fk_nc_default_material]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_normalized_components_created_by]') AND parent_object_id = OBJECT_ID(N'[master].[normalized_components]'))
ALTER TABLE [master].[normalized_components]  WITH CHECK ADD  CONSTRAINT [FK_normalized_components_created_by] FOREIGN KEY([created_by])
REFERENCES [dome_iam].[users] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_normalized_components_created_by]') AND parent_object_id = OBJECT_ID(N'[master].[normalized_components]'))
ALTER TABLE [master].[normalized_components] CHECK CONSTRAINT [FK_normalized_components_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_normalized_components_supplier_id_to_suppliers]') AND parent_object_id = OBJECT_ID(N'[master].[normalized_components]'))
ALTER TABLE [master].[normalized_components]  WITH CHECK ADD  CONSTRAINT [FK_normalized_components_supplier_id_to_suppliers] FOREIGN KEY([supplier_id])
REFERENCES [master].[suppliers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_normalized_components_supplier_id_to_suppliers]') AND parent_object_id = OBJECT_ID(N'[master].[normalized_components]'))
ALTER TABLE [master].[normalized_components] CHECK CONSTRAINT [FK_normalized_components_supplier_id_to_suppliers]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CHK_master_normalized_components_unit_price_eur_nn]') AND parent_object_id = OBJECT_ID(N'[master].[normalized_components]'))
ALTER TABLE [master].[normalized_components]  WITH CHECK ADD  CONSTRAINT [CHK_master_normalized_components_unit_price_eur_nn] CHECK  (([unit_price_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CHK_master_normalized_components_unit_price_eur_nn]') AND parent_object_id = OBJECT_ID(N'[master].[normalized_components]'))
ALTER TABLE [master].[normalized_components] CHECK CONSTRAINT [CHK_master_normalized_components_unit_price_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_nc_barcode_format]') AND parent_object_id = OBJECT_ID(N'[master].[normalized_components]'))
ALTER TABLE [master].[normalized_components]  WITH CHECK ADD  CONSTRAINT [ck_nc_barcode_format] CHECK  (([barcode_format]='EAN13' OR [barcode_format]='QR' OR [barcode_format]='DATAMATRIX' OR [barcode_format]='CODE128'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_nc_barcode_format]') AND parent_object_id = OBJECT_ID(N'[master].[normalized_components]'))
ALTER TABLE [master].[normalized_components] CHECK CONSTRAINT [ck_nc_barcode_format]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_nc_category]') AND parent_object_id = OBJECT_ID(N'[master].[normalized_components]'))
ALTER TABLE [master].[normalized_components]  WITH CHECK ADD  CONSTRAINT [ck_nc_category] CHECK  (([component_category]='gas_cylinder' OR [component_category]='dowel_pin' OR [component_category]='limit_screw' OR [component_category]='ball_cage_bushing' OR [component_category]='cutting_punch' OR [component_category]='punch_retainer' OR [component_category]='troquel' OR [component_category]='punzon' OR [component_category]='inserto' OR [component_category]='guia' OR [component_category]='muelle' OR [component_category]='cilindro_gas' OR [component_category]='extractor' OR [component_category]='casquillo' OR [component_category]='placa' OR [component_category]='tornillo' OR [component_category]='pasador' OR [component_category]='sensor' OR [component_category]='otro' OR [component_category]='spring' OR [component_category]='screw' OR [component_category]='dowel' OR [component_category]='bushing' OR [component_category]='guide_pillar' OR [component_category]='guide_bush' OR [component_category]='ball_bearing'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_nc_category]') AND parent_object_id = OBJECT_ID(N'[master].[normalized_components]'))
ALTER TABLE [master].[normalized_components] CHECK CONSTRAINT [ck_nc_category]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_nc_reorder_positive]') AND parent_object_id = OBJECT_ID(N'[master].[normalized_components]'))
ALTER TABLE [master].[normalized_components]  WITH CHECK ADD  CONSTRAINT [ck_nc_reorder_positive] CHECK  (([reorder_quantity]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_nc_reorder_positive]') AND parent_object_id = OBJECT_ID(N'[master].[normalized_components]'))
ALTER TABLE [master].[normalized_components] CHECK CONSTRAINT [ck_nc_reorder_positive]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_nc_stock_positive]') AND parent_object_id = OBJECT_ID(N'[master].[normalized_components]'))
ALTER TABLE [master].[normalized_components]  WITH CHECK ADD  CONSTRAINT [ck_nc_stock_positive] CHECK  (([min_stock_global]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_nc_stock_positive]') AND parent_object_id = OBJECT_ID(N'[master].[normalized_components]'))
ALTER TABLE [master].[normalized_components] CHECK CONSTRAINT [ck_nc_stock_positive]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_normalized_components_lead_time_days_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[normalized_components]'))
ALTER TABLE [master].[normalized_components]  WITH CHECK ADD  CONSTRAINT [CK_normalized_components_lead_time_days_nonneg] CHECK  (([lead_time_days] IS NULL OR [lead_time_days]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_normalized_components_lead_time_days_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[normalized_components]'))
ALTER TABLE [master].[normalized_components] CHECK CONSTRAINT [CK_normalized_components_lead_time_days_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[tr_normalized_components_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_normalized_components_audit] ON [master].[normalized_components]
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
        VALUES (''normalized_components'', ''master'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [master].[normalized_components] ENABLE TRIGGER [tr_normalized_components_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[TR_normalized_components_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [master].[TR_normalized_components_modified_at] ON [master].[normalized_components] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [master].[normalized_components] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [master].[normalized_components] ENABLE TRIGGER [TR_normalized_components_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[trg_audit_master_normalized_components]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_master_normalized_components] ON [master].[normalized_components]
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
                    ''master.normalized_components'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [master].[normalized_components] ENABLE TRIGGER [trg_audit_master_normalized_components]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[notification_routes]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[notification_routes](
	[route_id] [uniqueidentifier] NOT NULL,
	[master_table_name] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[responsible_role_code] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[notification_channels] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[sla_minutes] [int] NOT NULL,
	[escalation_role_code] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[updated_at] [datetime2](7) NULL,
 CONSTRAINT [PK_notification_routes] PRIMARY KEY CLUSTERED 
(
	[route_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[notification_routes]') AND name = N'IX_notification_routes_table_name')
CREATE NONCLUSTERED INDEX [IX_notification_routes_table_name] ON [master].[notification_routes]
(
	[master_table_name] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_notification_routes_pk]') AND type = 'D')
BEGIN
ALTER TABLE [master].[notification_routes] ADD  CONSTRAINT [DF_notification_routes_pk]  DEFAULT (newsequentialid()) FOR [route_id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_notification_routes_active]') AND type = 'D')
BEGIN
ALTER TABLE [master].[notification_routes] ADD  CONSTRAINT [DF_notification_routes_active]  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_notification_routes_created_at]') AND type = 'D')
BEGIN
ALTER TABLE [master].[notification_routes] ADD  CONSTRAINT [DF_notification_routes_created_at]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_notification_routes_sla]') AND parent_object_id = OBJECT_ID(N'[master].[notification_routes]'))
ALTER TABLE [master].[notification_routes]  WITH CHECK ADD  CONSTRAINT [CK_notification_routes_sla] CHECK  (([sla_minutes]>(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_notification_routes_sla]') AND parent_object_id = OBJECT_ID(N'[master].[notification_routes]'))
ALTER TABLE [master].[notification_routes] CHECK CONSTRAINT [CK_notification_routes_sla]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[TR_notification_routes_audit]'))
EXEC dbo.sp_executesql @statement = N'
CREATE TRIGGER [master].[TR_notification_routes_audit]
ON [master].[notification_routes]
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            ''master'', ''notification_routes'',
            CAST(i.route_id AS NVARCHAR(40)),
            ''INSERT'',
            ''tabla+rol+sla'',
            NULL,
            CONCAT(''tabla='', i.master_table_name,
                   ''|rol='', i.responsible_role_code,
                   ''|sla_min='', i.sla_minutes),
            NULL, NULL
        FROM inserted i;
    END

    IF EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            ''master'', ''notification_routes'',
            CAST(i.route_id AS NVARCHAR(40)),
            ''UPDATE'',
            ''ruta_notificacion'',
            CONCAT(''tabla='', d.master_table_name,
                   ''|rol='', d.responsible_role_code,
                   ''|sla_min='', d.sla_minutes,
                   ''|escalacion='', ISNULL(d.escalation_role_code, ''ninguna'')),
            CONCAT(''tabla='', i.master_table_name,
                   ''|rol='', i.responsible_role_code,
                   ''|sla_min='', i.sla_minutes,
                   ''|escalacion='', ISNULL(i.escalation_role_code, ''ninguna'')),
            NULL, NULL
        FROM inserted i
        JOIN deleted d ON d.route_id = i.route_id;
    END

    IF NOT EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            ''master'', ''notification_routes'',
            CAST(d.route_id AS NVARCHAR(40)),
            ''DELETE'',
            ''tabla+rol'',
            CONCAT(d.master_table_name, ''|'', d.responsible_role_code),
            NULL,
            NULL, NULL
        FROM deleted d;
    END
END;
' 
GO
ALTER TABLE [master].[notification_routes] ENABLE TRIGGER [TR_notification_routes_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[paver_internal_code_counter]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[paver_internal_code_counter](
	[prefix] [char](1) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[next_value] [int] NOT NULL,
	[last_used_at] [datetime2](3) NULL,
	[notes] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
PRIMARY KEY CLUSTERED 
(
	[prefix] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__paver_int__next___11E45451]') AND type = 'D')
BEGIN
ALTER TABLE [master].[paver_internal_code_counter] ADD  DEFAULT ((1)) FOR [next_value]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_paver_counter_prefix]') AND parent_object_id = OBJECT_ID(N'[master].[paver_internal_code_counter]'))
ALTER TABLE [master].[paver_internal_code_counter]  WITH CHECK ADD  CONSTRAINT [CK_paver_counter_prefix] CHECK  (([prefix]='S' OR [prefix]='F' OR [prefix]='N'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_paver_counter_prefix]') AND parent_object_id = OBJECT_ID(N'[master].[paver_internal_code_counter]'))
ALTER TABLE [master].[paver_internal_code_counter] CHECK CONSTRAINT [CK_paver_counter_prefix]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[pgo_expert_obsessions]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[pgo_expert_obsessions](
	[expert_id] [tinyint] NOT NULL,
	[expert_role] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[tribunal] [varchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[obsession] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[pillar_id] [tinyint] NOT NULL,
	[beneficiary] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
PRIMARY KEY CLUSTERED 
(
	[expert_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[pgo_expert_obsessions]') AND name = N'IX_pgo_expert_obsessions_pillar_id')
CREATE NONCLUSTERED INDEX [IX_pgo_expert_obsessions_pillar_id] ON [master].[pgo_expert_obsessions]
(
	[pillar_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__pgo_exper__benef__4A6ECD84]') AND type = 'D')
BEGIN
ALTER TABLE [master].[pgo_expert_obsessions] ADD  DEFAULT ('companero') FOR [beneficiary]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__pgo_exper__is_ac__4B62F1BD]') AND type = 'D')
BEGIN
ALTER TABLE [master].[pgo_expert_obsessions] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__pgo_exper__creat__66B6D1CE]') AND type = 'D')
BEGIN
ALTER TABLE [master].[pgo_expert_obsessions] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__pgo_exper__modif__40D2B6B6]') AND type = 'D')
BEGIN
ALTER TABLE [master].[pgo_expert_obsessions] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK__pgo_exper__pilla__497AA94B]') AND parent_object_id = OBJECT_ID(N'[master].[pgo_expert_obsessions]'))
ALTER TABLE [master].[pgo_expert_obsessions]  WITH CHECK ADD FOREIGN KEY([pillar_id])
REFERENCES [master].[pgo_pillars] ([id])
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[tr_pgo_expert_obsessions_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_pgo_expert_obsessions_audit] ON [master].[pgo_expert_obsessions]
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
        VALUES (''pgo_expert_obsessions'', ''master'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [master].[pgo_expert_obsessions] ENABLE TRIGGER [tr_pgo_expert_obsessions_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[TR_pgo_expert_obsessions_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [master].[TR_pgo_expert_obsessions_modified_at] ON [master].[pgo_expert_obsessions] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [master].[pgo_expert_obsessions] t
        INNER JOIN inserted i ON i.[expert_id] = t.[expert_id];
    END
END' 
GO
ALTER TABLE [master].[pgo_expert_obsessions] ENABLE TRIGGER [TR_pgo_expert_obsessions_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[trg_audit_master_pgo_expert_obsessions]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_master_pgo_expert_obsessions] ON [master].[pgo_expert_obsessions]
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
                    ''master.pgo_expert_obsessions'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [master].[pgo_expert_obsessions] ENABLE TRIGGER [trg_audit_master_pgo_expert_obsessions]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[pgo_pillars]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[pgo_pillars](
	[id] [tinyint] NOT NULL,
	[pillar_code] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[pillar_name] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[icon] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[color_hex] [char](7) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[measurement] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[target] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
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
	[pillar_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__pgo_pilla__creat__67AAF607]') AND type = 'D')
BEGIN
ALTER TABLE [master].[pgo_pillars] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__pgo_pilla__modif__36552843]') AND type = 'D')
BEGIN
ALTER TABLE [master].[pgo_pillars] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[tr_pgo_pillars_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_pgo_pillars_audit] ON [master].[pgo_pillars]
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
        VALUES (''pgo_pillars'', ''master'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [master].[pgo_pillars] ENABLE TRIGGER [tr_pgo_pillars_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[TR_pgo_pillars_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [master].[TR_pgo_pillars_modified_at] ON [master].[pgo_pillars] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [master].[pgo_pillars] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [master].[pgo_pillars] ENABLE TRIGGER [TR_pgo_pillars_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[trg_audit_master_pgo_pillars]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_master_pgo_pillars] ON [master].[pgo_pillars]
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
                    ''master.pgo_pillars'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [master].[pgo_pillars] ENABLE TRIGGER [trg_audit_master_pgo_pillars]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[phase_types]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[phase_types](
	[phase_type_id] [uniqueidentifier] NOT NULL,
	[code] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[name] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[duration_typical_months] [int] NULL,
	[is_active] [bit] NOT NULL,
	[is_demo_data] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [nvarchar](128) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[modified_by] [nvarchar](128) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[sys_start_time] [datetime2](7) GENERATED ALWAYS AS ROW START NOT NULL,
	[sys_end_time] [datetime2](7) GENERATED ALWAYS AS ROW END NOT NULL,
 CONSTRAINT [PK_phase_types] PRIMARY KEY CLUSTERED 
(
	[phase_type_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_phase_types_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
	PERIOD FOR SYSTEM_TIME ([sys_start_time], [sys_end_time])
) ON [PRIMARY]
WITH
(
SYSTEM_VERSIONING = ON (HISTORY_TABLE = [master].[phase_types_history])
)
END
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_phase_types_id]') AND type = 'D')
BEGIN
ALTER TABLE [master].[phase_types] ADD  CONSTRAINT [DF_phase_types_id]  DEFAULT (newid()) FOR [phase_type_id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_phase_types_active]') AND type = 'D')
BEGIN
ALTER TABLE [master].[phase_types] ADD  CONSTRAINT [DF_phase_types_active]  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_phase_types_is_demo]') AND type = 'D')
BEGIN
ALTER TABLE [master].[phase_types] ADD  CONSTRAINT [DF_phase_types_is_demo]  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_phase_types_created_at]') AND type = 'D')
BEGIN
ALTER TABLE [master].[phase_types] ADD  CONSTRAINT [DF_phase_types_created_at]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_phase_types_created_by]') AND type = 'D')
BEGIN
ALTER TABLE [master].[phase_types] ADD  CONSTRAINT [DF_phase_types_created_by]  DEFAULT (suser_sname()) FOR [created_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_phase_types_modified_at]') AND type = 'D')
BEGIN
ALTER TABLE [master].[phase_types] ADD  CONSTRAINT [DF_phase_types_modified_at]  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_phase_types_modified_by]') AND type = 'D')
BEGIN
ALTER TABLE [master].[phase_types] ADD  CONSTRAINT [DF_phase_types_modified_by]  DEFAULT (suser_sname()) FOR [modified_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_phase_types_sys_start]') AND type = 'D')
BEGIN
ALTER TABLE [master].[phase_types] ADD  CONSTRAINT [DF_phase_types_sys_start]  DEFAULT (sysutcdatetime()) FOR [sys_start_time]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_phase_types_sys_end]') AND type = 'D')
BEGIN
ALTER TABLE [master].[phase_types] ADD  CONSTRAINT [DF_phase_types_sys_end]  DEFAULT (CONVERT([datetime2](7),'9999-12-31 23:59:59.9999999')) FOR [sys_end_time]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_phase_types_duration]') AND parent_object_id = OBJECT_ID(N'[master].[phase_types]'))
ALTER TABLE [master].[phase_types]  WITH CHECK ADD  CONSTRAINT [CK_phase_types_duration] CHECK  (([duration_typical_months] IS NULL OR [duration_typical_months]>=(0) AND [duration_typical_months]<=(600)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_phase_types_duration]') AND parent_object_id = OBJECT_ID(N'[master].[phase_types]'))
ALTER TABLE [master].[phase_types] CHECK CONSTRAINT [CK_phase_types_duration]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[phase_types_history]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[phase_types_history](
	[phase_type_id] [uniqueidentifier] NOT NULL,
	[code] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[name] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[duration_typical_months] [int] NULL,
	[is_active] [bit] NOT NULL,
	[is_demo_data] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [nvarchar](128) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[modified_by] [nvarchar](128) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[sys_start_time] [datetime2](7) NOT NULL,
	[sys_end_time] [datetime2](7) NOT NULL
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[phase_types_history]') AND name = N'ix_phase_types_history')
CREATE CLUSTERED INDEX [ix_phase_types_history] ON [master].[phase_types_history]
(
	[sys_end_time] ASC,
	[sys_start_time] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[press_adjustments]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[press_adjustments](
	[id] [uniqueidentifier] NOT NULL,
	[die_id] [uniqueidentifier] NOT NULL,
	[machine_id] [uniqueidentifier] NOT NULL,
	[of_id] [uniqueidentifier] NULL,
	[staff_id] [uniqueidentifier] NOT NULL,
	[adjustment_type] [varchar](25) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[parameter_name] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[value_before] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[value_after] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[unit] [varchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[reason] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NULL,
	[result] [varchar](15) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[photo_path] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](3) NOT NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
 CONSTRAINT [pk_press_adjustments] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[press_adjustments]') AND name = N'idx_FK_master_press_adjustments_company')
CREATE NONCLUSTERED INDEX [idx_FK_master_press_adjustments_company] ON [master].[press_adjustments]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[press_adjustments]') AND name = N'ix_pa_die')
CREATE NONCLUSTERED INDEX [ix_pa_die] ON [master].[press_adjustments]
(
	[die_id] ASC,
	[created_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[press_adjustments]') AND name = N'ix_pa_machine')
CREATE NONCLUSTERED INDEX [ix_pa_machine] ON [master].[press_adjustments]
(
	[machine_id] ASC,
	[created_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[press_adjustments]') AND name = N'ix_pa_staff')
CREATE NONCLUSTERED INDEX [ix_pa_staff] ON [master].[press_adjustments]
(
	[staff_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__press_adjust__id__0313195A]') AND type = 'D')
BEGIN
ALTER TABLE [master].[press_adjustments] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__press_adj__resul__04FB61CC]') AND type = 'D')
BEGIN
ALTER TABLE [master].[press_adjustments] ADD  DEFAULT ('pending') FOR [result]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__press_adj__creat__07D7CE77]') AND type = 'D')
BEGIN
ALTER TABLE [master].[press_adjustments] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__press_adj__modif__31066341]') AND type = 'D')
BEGIN
ALTER TABLE [master].[press_adjustments] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_press_adjustments_is_active]') AND type = 'D')
BEGIN
ALTER TABLE [master].[press_adjustments] ADD  CONSTRAINT [DF_press_adjustments_is_active]  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_master_press_adjustments_company]') AND parent_object_id = OBJECT_ID(N'[master].[press_adjustments]'))
ALTER TABLE [master].[press_adjustments]  WITH CHECK ADD  CONSTRAINT [FK_master_press_adjustments_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_master_press_adjustments_company]') AND parent_object_id = OBJECT_ID(N'[master].[press_adjustments]'))
ALTER TABLE [master].[press_adjustments] CHECK CONSTRAINT [FK_master_press_adjustments_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_press_adjustments_die_id]') AND parent_object_id = OBJECT_ID(N'[master].[press_adjustments]'))
ALTER TABLE [master].[press_adjustments]  WITH CHECK ADD  CONSTRAINT [FK_press_adjustments_die_id] FOREIGN KEY([die_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_press_adjustments_die_id]') AND parent_object_id = OBJECT_ID(N'[master].[press_adjustments]'))
ALTER TABLE [master].[press_adjustments] CHECK CONSTRAINT [FK_press_adjustments_die_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_press_adjustments_machine_id]') AND parent_object_id = OBJECT_ID(N'[master].[press_adjustments]'))
ALTER TABLE [master].[press_adjustments]  WITH CHECK ADD  CONSTRAINT [FK_press_adjustments_machine_id] FOREIGN KEY([machine_id])
REFERENCES [master].[machines] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_press_adjustments_machine_id]') AND parent_object_id = OBJECT_ID(N'[master].[press_adjustments]'))
ALTER TABLE [master].[press_adjustments] CHECK CONSTRAINT [FK_press_adjustments_machine_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_press_adjustments_staff_id]') AND parent_object_id = OBJECT_ID(N'[master].[press_adjustments]'))
ALTER TABLE [master].[press_adjustments]  WITH CHECK ADD  CONSTRAINT [FK_press_adjustments_staff_id] FOREIGN KEY([staff_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_press_adjustments_staff_id]') AND parent_object_id = OBJECT_ID(N'[master].[press_adjustments]'))
ALTER TABLE [master].[press_adjustments] CHECK CONSTRAINT [FK_press_adjustments_staff_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_pa_result]') AND parent_object_id = OBJECT_ID(N'[master].[press_adjustments]'))
ALTER TABLE [master].[press_adjustments]  WITH CHECK ADD  CONSTRAINT [ck_pa_result] CHECK  (([result]='reverted' OR [result]='failed' OR [result]='partial' OR [result]='success' OR [result]='pending'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_pa_result]') AND parent_object_id = OBJECT_ID(N'[master].[press_adjustments]'))
ALTER TABLE [master].[press_adjustments] CHECK CONSTRAINT [ck_pa_result]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_pa_type]') AND parent_object_id = OBJECT_ID(N'[master].[press_adjustments]'))
ALTER TABLE [master].[press_adjustments]  WITH CHECK ADD  CONSTRAINT [ck_pa_type] CHECK  (([adjustment_type]='other' OR [adjustment_type]='sensor_calibration' OR [adjustment_type]='lubrication' OR [adjustment_type]='die_clearance' OR [adjustment_type]='punch_replace' OR [adjustment_type]='spring_change' OR [adjustment_type]='pilot' OR [adjustment_type]='strip_guide' OR [adjustment_type]='feed_length' OR [adjustment_type]='pressure' OR [adjustment_type]='timing' OR [adjustment_type]='parallelism' OR [adjustment_type]='height'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_pa_type]') AND parent_object_id = OBJECT_ID(N'[master].[press_adjustments]'))
ALTER TABLE [master].[press_adjustments] CHECK CONSTRAINT [ck_pa_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[tr_press_adjustments_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_press_adjustments_audit] ON [master].[press_adjustments]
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
        VALUES (''press_adjustments'', ''master'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [master].[press_adjustments] ENABLE TRIGGER [tr_press_adjustments_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[TR_press_adjustments_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [master].[TR_press_adjustments_modified_at] ON [master].[press_adjustments] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [master].[press_adjustments] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [master].[press_adjustments] ENABLE TRIGGER [TR_press_adjustments_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[trg_audit_master_press_adjustments]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_master_press_adjustments] ON [master].[press_adjustments]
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
                    ''master.press_adjustments'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [master].[press_adjustments] ENABLE TRIGGER [trg_audit_master_press_adjustments]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[press_setup_profiles]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[press_setup_profiles](
	[id] [uniqueidentifier] NOT NULL,
	[die_id] [uniqueidentifier] NOT NULL,
	[machine_id] [uniqueidentifier] NOT NULL,
	[product_id] [uniqueidentifier] NULL,
	[profile_name] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[shut_height_mm] [decimal](8, 2) NULL,
	[stroke_length_mm] [decimal](8, 2) NULL,
	[spm_target] [smallint] NULL,
	[tonnage_target_ton] [decimal](8, 1) NULL,
	[feed_length_mm] [decimal](8, 2) NULL,
	[feed_speed_mm_s] [decimal](8, 1) NULL,
	[cushion_pressure_bar] [decimal](6, 1) NULL,
	[lubrication_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[strip_width_mm] [decimal](8, 2) NULL,
	[strip_thickness_mm] [decimal](6, 3) NULL,
	[material_grade] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[parameters_json] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[is_golden] [bit] NOT NULL,
	[validated_by] [uniqueidentifier] NULL,
	[validated_at] [datetime2](3) NULL,
	[oee_achieved_pct] [decimal](5, 2) NULL,
	[quality_ppm] [int] NULL,
	[total_runs_used] [int] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [pk_press_setup_profiles] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[press_setup_profiles]') AND name = N'idx_FK_master_press_setup_profiles_company')
CREATE NONCLUSTERED INDEX [idx_FK_master_press_setup_profiles_company] ON [master].[press_setup_profiles]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[press_setup_profiles]') AND name = N'idx_FK_press_setup_profiles_created_by')
CREATE NONCLUSTERED INDEX [idx_FK_press_setup_profiles_created_by] ON [master].[press_setup_profiles]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[press_setup_profiles]') AND name = N'IX_press_setup_profiles_machine_id_fk')
CREATE NONCLUSTERED INDEX [IX_press_setup_profiles_machine_id_fk] ON [master].[press_setup_profiles]
(
	[machine_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[press_setup_profiles]') AND name = N'IX_press_setup_profiles_product_id_fk')
CREATE NONCLUSTERED INDEX [IX_press_setup_profiles_product_id_fk] ON [master].[press_setup_profiles]
(
	[product_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[press_setup_profiles]') AND name = N'ix_psp_die_machine')
CREATE NONCLUSTERED INDEX [ix_psp_die_machine] ON [master].[press_setup_profiles]
(
	[die_id] ASC,
	[machine_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[press_setup_profiles]') AND name = N'ix_psp_golden')
CREATE NONCLUSTERED INDEX [ix_psp_golden] ON [master].[press_setup_profiles]
(
	[is_golden] ASC
)
WHERE ([is_golden]=(1) AND [is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__press_setup___id__0AB43B22]') AND type = 'D')
BEGIN
ALTER TABLE [master].[press_setup_profiles] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__press_set__is_go__0BA85F5B]') AND type = 'D')
BEGIN
ALTER TABLE [master].[press_setup_profiles] ADD  DEFAULT ((0)) FOR [is_golden]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__press_set__total__0C9C8394]') AND type = 'D')
BEGIN
ALTER TABLE [master].[press_setup_profiles] ADD  DEFAULT ((0)) FOR [total_runs_used]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__press_set__creat__0E84CC06]') AND type = 'D')
BEGIN
ALTER TABLE [master].[press_setup_profiles] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__press_set__is_ac__0F78F03F]') AND type = 'D')
BEGIN
ALTER TABLE [master].[press_setup_profiles] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__press_set__modif__4E96C628]') AND type = 'D')
BEGIN
ALTER TABLE [master].[press_setup_profiles] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_master_press_setup_profiles_company]') AND parent_object_id = OBJECT_ID(N'[master].[press_setup_profiles]'))
ALTER TABLE [master].[press_setup_profiles]  WITH CHECK ADD  CONSTRAINT [FK_master_press_setup_profiles_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_master_press_setup_profiles_company]') AND parent_object_id = OBJECT_ID(N'[master].[press_setup_profiles]'))
ALTER TABLE [master].[press_setup_profiles] CHECK CONSTRAINT [FK_master_press_setup_profiles_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_press_setup_profiles_created_by]') AND parent_object_id = OBJECT_ID(N'[master].[press_setup_profiles]'))
ALTER TABLE [master].[press_setup_profiles]  WITH CHECK ADD  CONSTRAINT [FK_press_setup_profiles_created_by] FOREIGN KEY([created_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_press_setup_profiles_created_by]') AND parent_object_id = OBJECT_ID(N'[master].[press_setup_profiles]'))
ALTER TABLE [master].[press_setup_profiles] CHECK CONSTRAINT [FK_press_setup_profiles_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_press_setup_profiles_die_id]') AND parent_object_id = OBJECT_ID(N'[master].[press_setup_profiles]'))
ALTER TABLE [master].[press_setup_profiles]  WITH CHECK ADD  CONSTRAINT [FK_press_setup_profiles_die_id] FOREIGN KEY([die_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_press_setup_profiles_die_id]') AND parent_object_id = OBJECT_ID(N'[master].[press_setup_profiles]'))
ALTER TABLE [master].[press_setup_profiles] CHECK CONSTRAINT [FK_press_setup_profiles_die_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_press_setup_profiles_machine_id]') AND parent_object_id = OBJECT_ID(N'[master].[press_setup_profiles]'))
ALTER TABLE [master].[press_setup_profiles]  WITH CHECK ADD  CONSTRAINT [FK_press_setup_profiles_machine_id] FOREIGN KEY([machine_id])
REFERENCES [master].[machines] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_press_setup_profiles_machine_id]') AND parent_object_id = OBJECT_ID(N'[master].[press_setup_profiles]'))
ALTER TABLE [master].[press_setup_profiles] CHECK CONSTRAINT [FK_press_setup_profiles_machine_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_press_setup_profiles_product_id]') AND parent_object_id = OBJECT_ID(N'[master].[press_setup_profiles]'))
ALTER TABLE [master].[press_setup_profiles]  WITH CHECK ADD  CONSTRAINT [FK_press_setup_profiles_product_id] FOREIGN KEY([product_id])
REFERENCES [engineering].[products] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_press_setup_profiles_product_id]') AND parent_object_id = OBJECT_ID(N'[master].[press_setup_profiles]'))
ALTER TABLE [master].[press_setup_profiles] CHECK CONSTRAINT [FK_press_setup_profiles_product_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CHK_master_press_setup_profiles_total_runs_used_nn]') AND parent_object_id = OBJECT_ID(N'[master].[press_setup_profiles]'))
ALTER TABLE [master].[press_setup_profiles]  WITH CHECK ADD  CONSTRAINT [CHK_master_press_setup_profiles_total_runs_used_nn] CHECK  (([total_runs_used]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CHK_master_press_setup_profiles_total_runs_used_nn]') AND parent_object_id = OBJECT_ID(N'[master].[press_setup_profiles]'))
ALTER TABLE [master].[press_setup_profiles] CHECK CONSTRAINT [CHK_master_press_setup_profiles_total_runs_used_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_press_setup_profiles_feed_length_mm_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[press_setup_profiles]'))
ALTER TABLE [master].[press_setup_profiles]  WITH CHECK ADD  CONSTRAINT [CK_press_setup_profiles_feed_length_mm_nonneg] CHECK  (([feed_length_mm] IS NULL OR [feed_length_mm]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_press_setup_profiles_feed_length_mm_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[press_setup_profiles]'))
ALTER TABLE [master].[press_setup_profiles] CHECK CONSTRAINT [CK_press_setup_profiles_feed_length_mm_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_press_setup_profiles_oee_achieved_pct_pct]') AND parent_object_id = OBJECT_ID(N'[master].[press_setup_profiles]'))
ALTER TABLE [master].[press_setup_profiles]  WITH CHECK ADD  CONSTRAINT [CK_press_setup_profiles_oee_achieved_pct_pct] CHECK  (([oee_achieved_pct] IS NULL OR [oee_achieved_pct]>=(0) AND [oee_achieved_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_press_setup_profiles_oee_achieved_pct_pct]') AND parent_object_id = OBJECT_ID(N'[master].[press_setup_profiles]'))
ALTER TABLE [master].[press_setup_profiles] CHECK CONSTRAINT [CK_press_setup_profiles_oee_achieved_pct_pct]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_press_setup_profiles_shut_height_mm_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[press_setup_profiles]'))
ALTER TABLE [master].[press_setup_profiles]  WITH CHECK ADD  CONSTRAINT [CK_press_setup_profiles_shut_height_mm_nonneg] CHECK  (([shut_height_mm] IS NULL OR [shut_height_mm]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_press_setup_profiles_shut_height_mm_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[press_setup_profiles]'))
ALTER TABLE [master].[press_setup_profiles] CHECK CONSTRAINT [CK_press_setup_profiles_shut_height_mm_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_press_setup_profiles_strip_thickness_mm_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[press_setup_profiles]'))
ALTER TABLE [master].[press_setup_profiles]  WITH CHECK ADD  CONSTRAINT [CK_press_setup_profiles_strip_thickness_mm_nonneg] CHECK  (([strip_thickness_mm] IS NULL OR [strip_thickness_mm]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_press_setup_profiles_strip_thickness_mm_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[press_setup_profiles]'))
ALTER TABLE [master].[press_setup_profiles] CHECK CONSTRAINT [CK_press_setup_profiles_strip_thickness_mm_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_press_setup_profiles_strip_width_mm_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[press_setup_profiles]'))
ALTER TABLE [master].[press_setup_profiles]  WITH CHECK ADD  CONSTRAINT [CK_press_setup_profiles_strip_width_mm_nonneg] CHECK  (([strip_width_mm] IS NULL OR [strip_width_mm]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_press_setup_profiles_strip_width_mm_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[press_setup_profiles]'))
ALTER TABLE [master].[press_setup_profiles] CHECK CONSTRAINT [CK_press_setup_profiles_strip_width_mm_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_press_setup_profiles_stroke_length_mm_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[press_setup_profiles]'))
ALTER TABLE [master].[press_setup_profiles]  WITH CHECK ADD  CONSTRAINT [CK_press_setup_profiles_stroke_length_mm_nonneg] CHECK  (([stroke_length_mm] IS NULL OR [stroke_length_mm]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_press_setup_profiles_stroke_length_mm_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[press_setup_profiles]'))
ALTER TABLE [master].[press_setup_profiles] CHECK CONSTRAINT [CK_press_setup_profiles_stroke_length_mm_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[tr_press_setup_profiles_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_press_setup_profiles_audit] ON [master].[press_setup_profiles]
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
        VALUES (''press_setup_profiles'', ''master'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [master].[press_setup_profiles] ENABLE TRIGGER [tr_press_setup_profiles_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[TR_press_setup_profiles_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [master].[TR_press_setup_profiles_modified_at] ON [master].[press_setup_profiles] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [master].[press_setup_profiles] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [master].[press_setup_profiles] ENABLE TRIGGER [TR_press_setup_profiles_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[trg_audit_master_press_setup_profiles]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_master_press_setup_profiles] ON [master].[press_setup_profiles]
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
                    ''master.press_setup_profiles'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [master].[press_setup_profiles] ENABLE TRIGGER [trg_audit_master_press_setup_profiles]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[quality_dimensions]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[quality_dimensions](
	[dimension_id] [int] IDENTITY(1,1) NOT NULL,
	[code] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[name] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[unit] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[dimension_type] [nvarchar](40) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_active] [bit] NOT NULL,
	[is_demo_data] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [nvarchar](128) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[modified_by] [nvarchar](128) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[sys_start_time] [datetime2](7) GENERATED ALWAYS AS ROW START NOT NULL,
	[sys_end_time] [datetime2](7) GENERATED ALWAYS AS ROW END NOT NULL,
 CONSTRAINT [PK_quality_dimensions] PRIMARY KEY CLUSTERED 
(
	[dimension_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_quality_dimensions_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
	PERIOD FOR SYSTEM_TIME ([sys_start_time], [sys_end_time])
) ON [PRIMARY]
WITH
(
SYSTEM_VERSIONING = ON (HISTORY_TABLE = [master].[quality_dimensions_history])
)
END
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_quality_dim_active]') AND type = 'D')
BEGIN
ALTER TABLE [master].[quality_dimensions] ADD  CONSTRAINT [DF_quality_dim_active]  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_quality_dim_is_demo]') AND type = 'D')
BEGIN
ALTER TABLE [master].[quality_dimensions] ADD  CONSTRAINT [DF_quality_dim_is_demo]  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_quality_dim_created_at]') AND type = 'D')
BEGIN
ALTER TABLE [master].[quality_dimensions] ADD  CONSTRAINT [DF_quality_dim_created_at]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_quality_dim_created_by]') AND type = 'D')
BEGIN
ALTER TABLE [master].[quality_dimensions] ADD  CONSTRAINT [DF_quality_dim_created_by]  DEFAULT (suser_sname()) FOR [created_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_quality_dim_modified_at]') AND type = 'D')
BEGIN
ALTER TABLE [master].[quality_dimensions] ADD  CONSTRAINT [DF_quality_dim_modified_at]  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_quality_dim_modified_by]') AND type = 'D')
BEGIN
ALTER TABLE [master].[quality_dimensions] ADD  CONSTRAINT [DF_quality_dim_modified_by]  DEFAULT (suser_sname()) FOR [modified_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_quality_dim_sys_start]') AND type = 'D')
BEGIN
ALTER TABLE [master].[quality_dimensions] ADD  CONSTRAINT [DF_quality_dim_sys_start]  DEFAULT (sysutcdatetime()) FOR [sys_start_time]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_quality_dim_sys_end]') AND type = 'D')
BEGIN
ALTER TABLE [master].[quality_dimensions] ADD  CONSTRAINT [DF_quality_dim_sys_end]  DEFAULT (CONVERT([datetime2](7),'9999-12-31 23:59:59.9999999')) FOR [sys_end_time]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_quality_dim_type]') AND parent_object_id = OBJECT_ID(N'[master].[quality_dimensions]'))
ALTER TABLE [master].[quality_dimensions]  WITH CHECK ADD  CONSTRAINT [CK_quality_dim_type] CHECK  (([dimension_type]=N'roughness' OR [dimension_type]=N'hardness' OR [dimension_type]=N'force' OR [dimension_type]=N'weight' OR [dimension_type]=N'angle' OR [dimension_type]=N'length'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_quality_dim_type]') AND parent_object_id = OBJECT_ID(N'[master].[quality_dimensions]'))
ALTER TABLE [master].[quality_dimensions] CHECK CONSTRAINT [CK_quality_dim_type]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_quality_dim_unit]') AND parent_object_id = OBJECT_ID(N'[master].[quality_dimensions]'))
ALTER TABLE [master].[quality_dimensions]  WITH CHECK ADD  CONSTRAINT [CK_quality_dim_unit] CHECK  (([unit]=N'Ra' OR [unit]=N'HV' OR [unit]=N'HRC' OR [unit]=N'N' OR [unit]=N'kg' OR [unit]=N'deg' OR [unit]=N'um' OR [unit]=N'mm'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_quality_dim_unit]') AND parent_object_id = OBJECT_ID(N'[master].[quality_dimensions]'))
ALTER TABLE [master].[quality_dimensions] CHECK CONSTRAINT [CK_quality_dim_unit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[quality_dimensions_history]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[quality_dimensions_history](
	[dimension_id] [int] NOT NULL,
	[code] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[name] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[unit] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[dimension_type] [nvarchar](40) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_active] [bit] NOT NULL,
	[is_demo_data] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [nvarchar](128) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[modified_by] [nvarchar](128) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[sys_start_time] [datetime2](7) NOT NULL,
	[sys_end_time] [datetime2](7) NOT NULL
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[quality_dimensions_history]') AND name = N'ix_quality_dimensions_history')
CREATE CLUSTERED INDEX [ix_quality_dimensions_history] ON [master].[quality_dimensions_history]
(
	[sys_end_time] ASC,
	[sys_start_time] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[reach_svhc_substances]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[reach_svhc_substances](
	[cas_number] [varchar](15) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[ec_number] [varchar](15) COLLATE Modern_Spanish_CI_AS NULL,
	[substance_name] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[svhc_inclusion_date] [date] NOT NULL,
	[svhc_concern] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[is_authorized] [bit] NULL,
	[is_restricted] [bit] NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](3) NOT NULL,
 CONSTRAINT [PK_reach_svhc_substances] PRIMARY KEY CLUSTERED 
(
	[cas_number] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_reach_svhc_created]') AND type = 'D')
BEGIN
ALTER TABLE [master].[reach_svhc_substances] ADD  CONSTRAINT [DF_reach_svhc_created]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_reach_svhc_concern]') AND parent_object_id = OBJECT_ID(N'[master].[reach_svhc_substances]'))
ALTER TABLE [master].[reach_svhc_substances]  WITH CHECK ADD  CONSTRAINT [CK_reach_svhc_concern] CHECK  (([svhc_concern]='Equivalent' OR [svhc_concern]='ED' OR [svhc_concern]='vPvB' OR [svhc_concern]='PBT' OR [svhc_concern]='CMR' OR [svhc_concern] IS NULL))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_reach_svhc_concern]') AND parent_object_id = OBJECT_ID(N'[master].[reach_svhc_substances]'))
ALTER TABLE [master].[reach_svhc_substances] CHECK CONSTRAINT [CK_reach_svhc_concern]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[reject_reasons]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[reject_reasons](
	[reject_reason_id] [int] IDENTITY(1,1) NOT NULL,
	[code] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[name] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[category] [nvarchar](40) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[failure_mode_id] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
	[is_demo_data] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [nvarchar](128) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[modified_by] [nvarchar](128) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[sys_start_time] [datetime2](7) GENERATED ALWAYS AS ROW START NOT NULL,
	[sys_end_time] [datetime2](7) GENERATED ALWAYS AS ROW END NOT NULL,
 CONSTRAINT [PK_reject_reasons] PRIMARY KEY CLUSTERED 
(
	[reject_reason_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_reject_reasons_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
	PERIOD FOR SYSTEM_TIME ([sys_start_time], [sys_end_time])
) ON [PRIMARY]
WITH
(
SYSTEM_VERSIONING = ON (HISTORY_TABLE = [master].[reject_reasons_history])
)
END
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_reject_reasons_active]') AND type = 'D')
BEGIN
ALTER TABLE [master].[reject_reasons] ADD  CONSTRAINT [DF_reject_reasons_active]  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_reject_reasons_is_demo]') AND type = 'D')
BEGIN
ALTER TABLE [master].[reject_reasons] ADD  CONSTRAINT [DF_reject_reasons_is_demo]  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_reject_reasons_created_at]') AND type = 'D')
BEGIN
ALTER TABLE [master].[reject_reasons] ADD  CONSTRAINT [DF_reject_reasons_created_at]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_reject_reasons_created_by]') AND type = 'D')
BEGIN
ALTER TABLE [master].[reject_reasons] ADD  CONSTRAINT [DF_reject_reasons_created_by]  DEFAULT (suser_sname()) FOR [created_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_reject_reasons_modified_at]') AND type = 'D')
BEGIN
ALTER TABLE [master].[reject_reasons] ADD  CONSTRAINT [DF_reject_reasons_modified_at]  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_reject_reasons_modified_by]') AND type = 'D')
BEGIN
ALTER TABLE [master].[reject_reasons] ADD  CONSTRAINT [DF_reject_reasons_modified_by]  DEFAULT (suser_sname()) FOR [modified_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_reject_reasons_sys_start]') AND type = 'D')
BEGIN
ALTER TABLE [master].[reject_reasons] ADD  CONSTRAINT [DF_reject_reasons_sys_start]  DEFAULT (sysutcdatetime()) FOR [sys_start_time]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_reject_reasons_sys_end]') AND type = 'D')
BEGIN
ALTER TABLE [master].[reject_reasons] ADD  CONSTRAINT [DF_reject_reasons_sys_end]  DEFAULT (CONVERT([datetime2](7),'9999-12-31 23:59:59.9999999')) FOR [sys_end_time]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_reject_reasons_failure_mode]') AND parent_object_id = OBJECT_ID(N'[master].[reject_reasons]'))
ALTER TABLE [master].[reject_reasons]  WITH CHECK ADD  CONSTRAINT [FK_reject_reasons_failure_mode] FOREIGN KEY([failure_mode_id])
REFERENCES [quality].[amfe_lines] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_reject_reasons_failure_mode]') AND parent_object_id = OBJECT_ID(N'[master].[reject_reasons]'))
ALTER TABLE [master].[reject_reasons] CHECK CONSTRAINT [FK_reject_reasons_failure_mode]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_reject_reasons_category]') AND parent_object_id = OBJECT_ID(N'[master].[reject_reasons]'))
ALTER TABLE [master].[reject_reasons]  WITH CHECK ADD  CONSTRAINT [CK_reject_reasons_category] CHECK  (([category]=N'other' OR [category]=N'operator' OR [category]=N'machine' OR [category]=N'process' OR [category]=N'material'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_reject_reasons_category]') AND parent_object_id = OBJECT_ID(N'[master].[reject_reasons]'))
ALTER TABLE [master].[reject_reasons] CHECK CONSTRAINT [CK_reject_reasons_category]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[reject_reasons_history]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[reject_reasons_history](
	[reject_reason_id] [int] NOT NULL,
	[code] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[name] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[category] [nvarchar](40) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[failure_mode_id] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
	[is_demo_data] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [nvarchar](128) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[modified_by] [nvarchar](128) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[sys_start_time] [datetime2](7) NOT NULL,
	[sys_end_time] [datetime2](7) NOT NULL
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[reject_reasons_history]') AND name = N'ix_reject_reasons_history')
CREATE CLUSTERED INDEX [ix_reject_reasons_history] ON [master].[reject_reasons_history]
(
	[sys_end_time] ASC,
	[sys_start_time] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[root_cause_taxonomy]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[root_cause_taxonomy](
	[id] [int] IDENTITY(1,1) NOT NULL,
	[code] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[parent_code] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[name_es] [nvarchar](120) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
 CONSTRAINT [PK_root_cause_taxonomy] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_root_cause_taxonomy_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[root_cause_taxonomy]') AND name = N'IX_master_root_cause_taxonomy_parent_code_fk')
CREATE NONCLUSTERED INDEX [IX_master_root_cause_taxonomy_parent_code_fk] ON [master].[root_cause_taxonomy]
(
	[parent_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__root_caus__is_ac__2BA42654]') AND type = 'D')
BEGIN
ALTER TABLE [master].[root_cause_taxonomy] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_root_cause_parent]') AND parent_object_id = OBJECT_ID(N'[master].[root_cause_taxonomy]'))
ALTER TABLE [master].[root_cause_taxonomy]  WITH CHECK ADD  CONSTRAINT [FK_root_cause_parent] FOREIGN KEY([parent_code])
REFERENCES [master].[root_cause_taxonomy] ([code])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_root_cause_parent]') AND parent_object_id = OBJECT_ID(N'[master].[root_cause_taxonomy]'))
ALTER TABLE [master].[root_cause_taxonomy] CHECK CONSTRAINT [FK_root_cause_parent]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[smelter_list_3tg]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[smelter_list_3tg](
	[id] [int] IDENTITY(1,1) NOT NULL,
	[smelter_id] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[smelter_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[mineral] [varchar](2) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[country_iso2] [char](2) COLLATE Modern_Spanish_CI_AS NULL,
	[conformance_status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[last_audit_date] [date] NULL,
	[rmi_url] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](3) NOT NULL,
	[modified_at] [datetime2](3) NOT NULL,
 CONSTRAINT [PK_smelter_list_3tg] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_smelter_id_mineral] UNIQUE NONCLUSTERED 
(
	[smelter_id] ASC,
	[mineral] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[smelter_list_3tg]') AND name = N'IX_smelter_mineral_conformance')
CREATE NONCLUSTERED INDEX [IX_smelter_mineral_conformance] ON [master].[smelter_list_3tg]
(
	[mineral] ASC,
	[conformance_status] ASC
)
INCLUDE([smelter_id],[smelter_name],[country_iso2],[last_audit_date]) 
WHERE ([conformance_status] IN ('conformant', 'active'))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_smelter_created]') AND type = 'D')
BEGIN
ALTER TABLE [master].[smelter_list_3tg] ADD  CONSTRAINT [DF_smelter_created]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_smelter_modified]') AND type = 'D')
BEGIN
ALTER TABLE [master].[smelter_list_3tg] ADD  CONSTRAINT [DF_smelter_modified]  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_smelter_conformance]') AND parent_object_id = OBJECT_ID(N'[master].[smelter_list_3tg]'))
ALTER TABLE [master].[smelter_list_3tg]  WITH CHECK ADD  CONSTRAINT [CK_smelter_conformance] CHECK  (([conformance_status]='inactive' OR [conformance_status]='red_flag' OR [conformance_status]='active' OR [conformance_status]='conformant'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_smelter_conformance]') AND parent_object_id = OBJECT_ID(N'[master].[smelter_list_3tg]'))
ALTER TABLE [master].[smelter_list_3tg] CHECK CONSTRAINT [CK_smelter_conformance]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_smelter_mineral]') AND parent_object_id = OBJECT_ID(N'[master].[smelter_list_3tg]'))
ALTER TABLE [master].[smelter_list_3tg]  WITH CHECK ADD  CONSTRAINT [CK_smelter_mineral] CHECK  (([mineral]='Au' OR [mineral]='W' OR [mineral]='Ta' OR [mineral]='Sn'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_smelter_mineral]') AND parent_object_id = OBJECT_ID(N'[master].[smelter_list_3tg]'))
ALTER TABLE [master].[smelter_list_3tg] CHECK CONSTRAINT [CK_smelter_mineral]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[spare_part_categories]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[spare_part_categories](
	[category_id] [int] IDENTITY(1,1) NOT NULL,
	[component_category] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[mdct_subcategory] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[is_spare] [bit] NOT NULL,
	[classification_reason] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[requires_traceability] [bit] NOT NULL,
	[source_doc] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [uniqueidentifier] NULL,
	[concurrency_token] [timestamp] NOT NULL,
 CONSTRAINT [pk_spare_part_categories] PRIMARY KEY CLUSTERED 
(
	[category_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uk_spc_combo] UNIQUE NONCLUSTERED 
(
	[component_category] ASC,
	[mdct_subcategory] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[spare_part_categories]') AND name = N'ix_spc_lookup')
CREATE NONCLUSTERED INDEX [ix_spc_lookup] ON [master].[spare_part_categories]
(
	[component_category] ASC,
	[mdct_subcategory] ASC,
	[is_active] ASC
)
INCLUDE([is_spare],[requires_traceability]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[df_spc_trazab]') AND type = 'D')
BEGIN
ALTER TABLE [master].[spare_part_categories] ADD  CONSTRAINT [df_spc_trazab]  DEFAULT ((0)) FOR [requires_traceability]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[df_spc_active]') AND type = 'D')
BEGIN
ALTER TABLE [master].[spare_part_categories] ADD  CONSTRAINT [df_spc_active]  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[df_spc_created]') AND type = 'D')
BEGIN
ALTER TABLE [master].[spare_part_categories] ADD  CONSTRAINT [df_spc_created]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[chk_spc_reason_len]') AND parent_object_id = OBJECT_ID(N'[master].[spare_part_categories]'))
ALTER TABLE [master].[spare_part_categories]  WITH CHECK ADD  CONSTRAINT [chk_spc_reason_len] CHECK  ((len([classification_reason])>=(10)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[chk_spc_reason_len]') AND parent_object_id = OBJECT_ID(N'[master].[spare_part_categories]'))
ALTER TABLE [master].[spare_part_categories] CHECK CONSTRAINT [chk_spc_reason_len]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[chk_spc_source_len]') AND parent_object_id = OBJECT_ID(N'[master].[spare_part_categories]'))
ALTER TABLE [master].[spare_part_categories]  WITH CHECK ADD  CONSTRAINT [chk_spc_source_len] CHECK  ((len([source_doc])>=(3)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[chk_spc_source_len]') AND parent_object_id = OBJECT_ID(N'[master].[spare_part_categories]'))
ALTER TABLE [master].[spare_part_categories] CHECK CONSTRAINT [chk_spc_source_len]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[stop_types]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[stop_types](
	[stop_type_id] [int] IDENTITY(1,1) NOT NULL,
	[code] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[name] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[category] [nvarchar](40) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[color_hex] [nchar](7) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_active] [bit] NOT NULL,
	[is_demo_data] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [nvarchar](128) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[modified_by] [nvarchar](128) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[sys_start_time] [datetime2](7) GENERATED ALWAYS AS ROW START NOT NULL,
	[sys_end_time] [datetime2](7) GENERATED ALWAYS AS ROW END NOT NULL,
 CONSTRAINT [PK_stop_types] PRIMARY KEY CLUSTERED 
(
	[stop_type_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_stop_types_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
	PERIOD FOR SYSTEM_TIME ([sys_start_time], [sys_end_time])
) ON [PRIMARY]
WITH
(
SYSTEM_VERSIONING = ON (HISTORY_TABLE = [master].[stop_types_history])
)
END
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_stop_types_color]') AND type = 'D')
BEGIN
ALTER TABLE [master].[stop_types] ADD  CONSTRAINT [DF_stop_types_color]  DEFAULT (N'#808080') FOR [color_hex]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_stop_types_active]') AND type = 'D')
BEGIN
ALTER TABLE [master].[stop_types] ADD  CONSTRAINT [DF_stop_types_active]  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_stop_types_is_demo]') AND type = 'D')
BEGIN
ALTER TABLE [master].[stop_types] ADD  CONSTRAINT [DF_stop_types_is_demo]  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_stop_types_created_at]') AND type = 'D')
BEGIN
ALTER TABLE [master].[stop_types] ADD  CONSTRAINT [DF_stop_types_created_at]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_stop_types_created_by]') AND type = 'D')
BEGIN
ALTER TABLE [master].[stop_types] ADD  CONSTRAINT [DF_stop_types_created_by]  DEFAULT (suser_sname()) FOR [created_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_stop_types_modified_at]') AND type = 'D')
BEGIN
ALTER TABLE [master].[stop_types] ADD  CONSTRAINT [DF_stop_types_modified_at]  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_stop_types_modified_by]') AND type = 'D')
BEGIN
ALTER TABLE [master].[stop_types] ADD  CONSTRAINT [DF_stop_types_modified_by]  DEFAULT (suser_sname()) FOR [modified_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_stop_types_sys_start]') AND type = 'D')
BEGIN
ALTER TABLE [master].[stop_types] ADD  CONSTRAINT [DF_stop_types_sys_start]  DEFAULT (sysutcdatetime()) FOR [sys_start_time]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_stop_types_sys_end]') AND type = 'D')
BEGIN
ALTER TABLE [master].[stop_types] ADD  CONSTRAINT [DF_stop_types_sys_end]  DEFAULT (CONVERT([datetime2](7),'9999-12-31 23:59:59.9999999')) FOR [sys_end_time]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_stop_types_category]') AND parent_object_id = OBJECT_ID(N'[master].[stop_types]'))
ALTER TABLE [master].[stop_types]  WITH CHECK ADD  CONSTRAINT [CK_stop_types_category] CHECK  (([category]=N'control' OR [category]=N'no_planificada' OR [category]=N'planificada'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_stop_types_category]') AND parent_object_id = OBJECT_ID(N'[master].[stop_types]'))
ALTER TABLE [master].[stop_types] CHECK CONSTRAINT [CK_stop_types_category]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_stop_types_color_hex]') AND parent_object_id = OBJECT_ID(N'[master].[stop_types]'))
ALTER TABLE [master].[stop_types]  WITH CHECK ADD  CONSTRAINT [CK_stop_types_color_hex] CHECK  (([color_hex] like N'#[0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f]'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_stop_types_color_hex]') AND parent_object_id = OBJECT_ID(N'[master].[stop_types]'))
ALTER TABLE [master].[stop_types] CHECK CONSTRAINT [CK_stop_types_color_hex]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[stop_types_history]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[stop_types_history](
	[stop_type_id] [int] NOT NULL,
	[code] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[name] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[category] [nvarchar](40) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[color_hex] [nchar](7) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_active] [bit] NOT NULL,
	[is_demo_data] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [nvarchar](128) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[modified_by] [nvarchar](128) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[sys_start_time] [datetime2](7) NOT NULL,
	[sys_end_time] [datetime2](7) NOT NULL
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[stop_types_history]') AND name = N'ix_stop_types_history')
CREATE CLUSTERED INDEX [ix_stop_types_history] ON [master].[stop_types_history]
(
	[sys_end_time] ASC,
	[sys_start_time] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[supplier_services]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[supplier_services](
	[id] [uniqueidentifier] NOT NULL,
	[supplier_id] [uniqueidentifier] NOT NULL,
	[service_code] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[service_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[service_category] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[price_eur] [decimal](10, 2) NULL,
	[price_unit] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[min_order_qty] [int] NULL,
	[lead_time_days] [int] NULL,
	[capacity_notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[is_preferred] [bit] NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_supplier_service] UNIQUE NONCLUSTERED 
(
	[supplier_id] ASC,
	[service_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[supplier_services]') AND name = N'ix_ss_category')
CREATE NONCLUSTERED INDEX [ix_ss_category] ON [master].[supplier_services]
(
	[service_category] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__supplier_ser__id__0C477DD9]') AND type = 'D')
BEGIN
ALTER TABLE [master].[supplier_services] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__supplier___price__0F23EA84]') AND type = 'D')
BEGIN
ALTER TABLE [master].[supplier_services] ADD  DEFAULT ('pieza') FOR [price_unit]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__supplier___min_o__10180EBD]') AND type = 'D')
BEGIN
ALTER TABLE [master].[supplier_services] ADD  DEFAULT ((1)) FOR [min_order_qty]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__supplier___is_pr__110C32F6]') AND type = 'D')
BEGIN
ALTER TABLE [master].[supplier_services] ADD  DEFAULT ((0)) FOR [is_preferred]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__supplier___is_ac__1200572F]') AND type = 'D')
BEGIN
ALTER TABLE [master].[supplier_services] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__supplier___creat__12F47B68]') AND type = 'D')
BEGIN
ALTER TABLE [master].[supplier_services] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__supplier___modif__535B7B45]') AND type = 'D')
BEGIN
ALTER TABLE [master].[supplier_services] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK__supplier___suppl__0D3BA212]') AND parent_object_id = OBJECT_ID(N'[master].[supplier_services]'))
ALTER TABLE [master].[supplier_services]  WITH CHECK ADD FOREIGN KEY([supplier_id])
REFERENCES [master].[suppliers] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CHK_master_supplier_services_price_eur_nn]') AND parent_object_id = OBJECT_ID(N'[master].[supplier_services]'))
ALTER TABLE [master].[supplier_services]  WITH CHECK ADD  CONSTRAINT [CHK_master_supplier_services_price_eur_nn] CHECK  (([price_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CHK_master_supplier_services_price_eur_nn]') AND parent_object_id = OBJECT_ID(N'[master].[supplier_services]'))
ALTER TABLE [master].[supplier_services] CHECK CONSTRAINT [CHK_master_supplier_services_price_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK__supplier___servi__0E2FC64B]') AND parent_object_id = OBJECT_ID(N'[master].[supplier_services]'))
ALTER TABLE [master].[supplier_services]  WITH CHECK ADD CHECK  (([service_category]='otro' OR [service_category]='consumibles' OR [service_category]='componentes' OR [service_category]='materia_prima' OR [service_category]='transporte' OR [service_category]='ensayos' OR [service_category]='metrologia' OR [service_category]='recubrimiento' OR [service_category]='tratamiento_termico' OR [service_category]='pulido' OR [service_category]='rectificado' OR [service_category]='edm_penetracion' OR [service_category]='edm_hilo' OR [service_category]='mecanizado_torno' OR [service_category]='mecanizado_fresa'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_supplier_services_lead_time_days_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[supplier_services]'))
ALTER TABLE [master].[supplier_services]  WITH CHECK ADD  CONSTRAINT [CK_supplier_services_lead_time_days_nonneg] CHECK  (([lead_time_days] IS NULL OR [lead_time_days]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_supplier_services_lead_time_days_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[supplier_services]'))
ALTER TABLE [master].[supplier_services] CHECK CONSTRAINT [CK_supplier_services_lead_time_days_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[tr_supplier_services_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_supplier_services_audit] ON [master].[supplier_services]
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
        VALUES (''supplier_services'', ''master'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [master].[supplier_services] ENABLE TRIGGER [tr_supplier_services_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[TR_supplier_services_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [master].[TR_supplier_services_modified_at] ON [master].[supplier_services] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [master].[supplier_services] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [master].[supplier_services] ENABLE TRIGGER [TR_supplier_services_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[trg_audit_master_supplier_services]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_master_supplier_services] ON [master].[supplier_services]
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
                    ''master.supplier_services'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [master].[supplier_services] ENABLE TRIGGER [trg_audit_master_supplier_services]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[suppliers]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[suppliers](
	[id] [uniqueidentifier] NOT NULL,
	[code] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[tax_id] [varchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[country_code] [char](2) COLLATE Modern_Spanish_CI_AS NULL,
	[is_homologated] [bit] NOT NULL,
	[supplier_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[lead_time_days] [int] NULL,
	[payment_terms_days] [int] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[modified_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
	[sys_start_time] [datetime2](7) GENERATED ALWAYS AS ROW START NOT NULL,
	[sys_end_time] [datetime2](7) GENERATED ALWAYS AS ROW END NOT NULL,
	[contact_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[contact_email] [nvarchar](200) COLLATE Modern_Spanish_CI_AS MASKED WITH (FUNCTION = 'email()') NULL,
	[contact_phone] [varchar](30) COLLATE Modern_Spanish_CI_AS MASKED WITH (FUNCTION = 'partial(2, "****", 2)') NULL,
	[address_line1] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NULL,
	[address_line2] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[city] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[postal_code] [varchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[province] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[iban] [varchar](34) COLLATE Modern_Spanish_CI_AS MASKED WITH (FUNCTION = 'partial(2, "XXXX-XXXX-XXXX-XXXX-XX", 2)') NULL,
	[swift_bic] [varchar](11) COLLATE Modern_Spanish_CI_AS NULL,
	[currency_code] [char](3) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[delivery_terms] [varchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[freight_included] [bit] NOT NULL,
	[discount_pct] [decimal](5, 2) NULL,
	[website] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NULL,
	[notes] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NULL,
	[cert_iso_9001] [bit] NOT NULL,
	[cert_iso_14001] [bit] NOT NULL,
	[cert_iatf_16949] [bit] NOT NULL,
	[cert_nadcap] [bit] NOT NULL,
	[cert_other] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NULL,
	[cert_expiry_date] [date] NULL,
	[quality_score] [decimal](5, 2) NULL,
	[delivery_score] [decimal](5, 2) NULL,
	[price_score] [decimal](5, 2) NULL,
	[overall_score] [decimal](5, 2) NULL,
	[homologation_status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[last_audit_date] [date] NULL,
	[kraljic_category] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[incoterm] [varchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[last_audit_score] [decimal](5, 1) NULL,
	[services_offered] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[supplier_code] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[region] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[certifications] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[tier_level] [tinyint] NULL,
	[is_approved] [bit] NULL,
	[risk_level] [varchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[financial_risk] [nvarchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[geographic_risk] [nvarchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[esg_score] [decimal](5, 2) NULL,
	[clinical_score] [decimal](5, 2) NULL,
	[nonconformities_ytd] [int] NULL,
	[corrective_actions_open] [int] NULL,
	[last_audit_result] [varchar](5) COLLATE Modern_Spanish_CI_AS NULL,
	[last_incident_date] [date] NULL,
	[avg_lead_deviation_days] [decimal](6, 2) NULL,
	[country_iso2] [char](2) COLLATE Modern_Spanish_CI_AS NULL,
	[website_url] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NULL,
	[is_visi_catalog] [bit] NOT NULL,
	[sector_focus] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[tier] [tinyint] NULL,
 CONSTRAINT [pk_suppliers] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_suppliers_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
	PERIOD FOR SYSTEM_TIME ([sys_start_time], [sys_end_time])
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
WITH
(
SYSTEM_VERSIONING = ON (HISTORY_TABLE = [master].[suppliers_History])
)
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[suppliers]') AND name = N'IX_suppliers_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_suppliers_created_by_fk] ON [master].[suppliers]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__suppliers__id__1332DBDC]') AND type = 'D')
BEGIN
ALTER TABLE [master].[suppliers] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__suppliers__is_ho__14270015]') AND type = 'D')
BEGIN
ALTER TABLE [master].[suppliers] ADD  DEFAULT ((0)) FOR [is_homologated]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__suppliers__payme__151B244E]') AND type = 'D')
BEGIN
ALTER TABLE [master].[suppliers] ADD  DEFAULT ((30)) FOR [payment_terms_days]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__suppliers__creat__160F4887]') AND type = 'D')
BEGIN
ALTER TABLE [master].[suppliers] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__suppliers__modif__17036CC0]') AND type = 'D')
BEGIN
ALTER TABLE [master].[suppliers] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__suppliers__is_ac__17F790F9]') AND type = 'D')
BEGIN
ALTER TABLE [master].[suppliers] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__suppliers__sys_s__7306036C]') AND type = 'D')
BEGIN
ALTER TABLE [master].[suppliers] ADD  DEFAULT (sysutcdatetime()) FOR [sys_start_time]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__suppliers__sys_e__73FA27A5]') AND type = 'D')
BEGIN
ALTER TABLE [master].[suppliers] ADD  DEFAULT (CONVERT([datetime2](7),'9999-12-31 23:59:59.9999999')) FOR [sys_end_time]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__suppliers__curre__7934A965]') AND type = 'D')
BEGIN
ALTER TABLE [master].[suppliers] ADD  DEFAULT ('EUR') FOR [currency_code]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__suppliers__deliv__7B1CF1D7]') AND type = 'D')
BEGIN
ALTER TABLE [master].[suppliers] ADD  DEFAULT ('DDP') FOR [delivery_terms]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__suppliers__freig__7D053A49]') AND type = 'D')
BEGIN
ALTER TABLE [master].[suppliers] ADD  DEFAULT ((1)) FOR [freight_included]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__suppliers__disco__7EED82BB]') AND type = 'D')
BEGIN
ALTER TABLE [master].[suppliers] ADD  DEFAULT ((0)) FOR [discount_pct]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__suppliers__cert___00D5CB2D]') AND type = 'D')
BEGIN
ALTER TABLE [master].[suppliers] ADD  DEFAULT ((0)) FOR [cert_iso_9001]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__suppliers__cert___02BE139F]') AND type = 'D')
BEGIN
ALTER TABLE [master].[suppliers] ADD  DEFAULT ((0)) FOR [cert_iso_14001]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__suppliers__cert___04A65C11]') AND type = 'D')
BEGIN
ALTER TABLE [master].[suppliers] ADD  DEFAULT ((0)) FOR [cert_iatf_16949]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__suppliers__cert___068EA483]') AND type = 'D')
BEGIN
ALTER TABLE [master].[suppliers] ADD  DEFAULT ((0)) FOR [cert_nadcap]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__suppliers__homol__0876ECF5]') AND type = 'D')
BEGIN
ALTER TABLE [master].[suppliers] ADD  DEFAULT ('homologado') FOR [homologation_status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__suppliers__tier___3D8A9F09]') AND type = 'D')
BEGIN
ALTER TABLE [master].[suppliers] ADD  DEFAULT ((1)) FOR [tier_level]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__suppliers__is_ap__3F72E77B]') AND type = 'D')
BEGIN
ALTER TABLE [master].[suppliers] ADD  DEFAULT ((1)) FOR [is_approved]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__suppliers__geogr__415B2FED]') AND type = 'D')
BEGIN
ALTER TABLE [master].[suppliers] ADD  DEFAULT ('low') FOR [geographic_risk]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__suppliers__nonco__4343785F]') AND type = 'D')
BEGIN
ALTER TABLE [master].[suppliers] ADD  DEFAULT ((0)) FOR [nonconformities_ytd]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__suppliers__corre__452BC0D1]') AND type = 'D')
BEGIN
ALTER TABLE [master].[suppliers] ADD  DEFAULT ((0)) FOR [corrective_actions_open]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__suppliers__is_vi__21A5BACE]') AND type = 'D')
BEGIN
ALTER TABLE [master].[suppliers] ADD  DEFAULT ((0)) FOR [is_visi_catalog]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_suppliers_created_by]') AND parent_object_id = OBJECT_ID(N'[master].[suppliers]'))
ALTER TABLE [master].[suppliers]  WITH CHECK ADD  CONSTRAINT [FK_suppliers_created_by] FOREIGN KEY([created_by])
REFERENCES [dome_iam].[users] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_suppliers_created_by]') AND parent_object_id = OBJECT_ID(N'[master].[suppliers]'))
ALTER TABLE [master].[suppliers] CHECK CONSTRAINT [FK_suppliers_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CHK_master_suppliers_price_score_nn]') AND parent_object_id = OBJECT_ID(N'[master].[suppliers]'))
ALTER TABLE [master].[suppliers]  WITH CHECK ADD  CONSTRAINT [CHK_master_suppliers_price_score_nn] CHECK  (([price_score]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CHK_master_suppliers_price_score_nn]') AND parent_object_id = OBJECT_ID(N'[master].[suppliers]'))
ALTER TABLE [master].[suppliers] CHECK CONSTRAINT [CHK_master_suppliers_price_score_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_suppliers_discount_pct_pct]') AND parent_object_id = OBJECT_ID(N'[master].[suppliers]'))
ALTER TABLE [master].[suppliers]  WITH CHECK ADD  CONSTRAINT [CK_suppliers_discount_pct_pct] CHECK  (([discount_pct] IS NULL OR [discount_pct]>=(0) AND [discount_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_suppliers_discount_pct_pct]') AND parent_object_id = OBJECT_ID(N'[master].[suppliers]'))
ALTER TABLE [master].[suppliers] CHECK CONSTRAINT [CK_suppliers_discount_pct_pct]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_suppliers_homologation_status]') AND parent_object_id = OBJECT_ID(N'[master].[suppliers]'))
ALTER TABLE [master].[suppliers]  WITH CHECK ADD  CONSTRAINT [ck_suppliers_homologation_status] CHECK  (([homologation_status]='suspendido' OR [homologation_status]='bloqueado' OR [homologation_status]='homologado' OR [homologation_status]='en_evaluacion' OR [homologation_status]='pendiente'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_suppliers_homologation_status]') AND parent_object_id = OBJECT_ID(N'[master].[suppliers]'))
ALTER TABLE [master].[suppliers] CHECK CONSTRAINT [ck_suppliers_homologation_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_suppliers_lead_time_days_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[suppliers]'))
ALTER TABLE [master].[suppliers]  WITH CHECK ADD  CONSTRAINT [CK_suppliers_lead_time_days_nonneg] CHECK  (([lead_time_days] IS NULL OR [lead_time_days]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_suppliers_lead_time_days_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[suppliers]'))
ALTER TABLE [master].[suppliers] CHECK CONSTRAINT [CK_suppliers_lead_time_days_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_suppliers_payment_terms_days_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[suppliers]'))
ALTER TABLE [master].[suppliers]  WITH CHECK ADD  CONSTRAINT [CK_suppliers_payment_terms_days_nonneg] CHECK  (([payment_terms_days] IS NULL OR [payment_terms_days]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_suppliers_payment_terms_days_nonneg]') AND parent_object_id = OBJECT_ID(N'[master].[suppliers]'))
ALTER TABLE [master].[suppliers] CHECK CONSTRAINT [CK_suppliers_payment_terms_days_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_suppliers_type]') AND parent_object_id = OBJECT_ID(N'[master].[suppliers]'))
ALTER TABLE [master].[suppliers]  WITH CHECK ADD  CONSTRAINT [ck_suppliers_type] CHECK  (([supplier_type]='service' OR [supplier_type]='subcontractor' OR [supplier_type]='distributor' OR [supplier_type]='manufacturer'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_suppliers_type]') AND parent_object_id = OBJECT_ID(N'[master].[suppliers]'))
ALTER TABLE [master].[suppliers] CHECK CONSTRAINT [ck_suppliers_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[tr_suppliers_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_suppliers_audit] ON [master].[suppliers]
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
        VALUES (''suppliers'', ''master'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [master].[suppliers] ENABLE TRIGGER [tr_suppliers_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[trg_audit_master_suppliers]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_master_suppliers] ON [master].[suppliers]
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
                    ''master.suppliers'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [master].[suppliers] ENABLE TRIGGER [trg_audit_master_suppliers]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[suppliers_History]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[suppliers_History](
	[id] [uniqueidentifier] NOT NULL,
	[code] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[tax_id] [varchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[country_code] [char](2) COLLATE Modern_Spanish_CI_AS NULL,
	[is_homologated] [bit] NOT NULL,
	[supplier_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[lead_time_days] [int] NULL,
	[payment_terms_days] [int] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[modified_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
	[sys_start_time] [datetime2](7) NOT NULL,
	[sys_end_time] [datetime2](7) NOT NULL,
	[contact_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[contact_email] [nvarchar](200) COLLATE Modern_Spanish_CI_AS MASKED WITH (FUNCTION = 'email()') NULL,
	[contact_phone] [varchar](30) COLLATE Modern_Spanish_CI_AS MASKED WITH (FUNCTION = 'partial(2, "****", 2)') NULL,
	[address_line1] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NULL,
	[address_line2] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[city] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[postal_code] [varchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[province] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[iban] [varchar](34) COLLATE Modern_Spanish_CI_AS MASKED WITH (FUNCTION = 'partial(2, "XXXX-XXXX-XXXX-XXXX-XX", 2)') NULL,
	[swift_bic] [varchar](11) COLLATE Modern_Spanish_CI_AS NULL,
	[currency_code] [char](3) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[delivery_terms] [varchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[freight_included] [bit] NOT NULL,
	[discount_pct] [decimal](5, 2) NULL,
	[website] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NULL,
	[notes] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NULL,
	[cert_iso_9001] [bit] NOT NULL,
	[cert_iso_14001] [bit] NOT NULL,
	[cert_iatf_16949] [bit] NOT NULL,
	[cert_nadcap] [bit] NOT NULL,
	[cert_other] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NULL,
	[cert_expiry_date] [date] NULL,
	[quality_score] [decimal](5, 2) NULL,
	[delivery_score] [decimal](5, 2) NULL,
	[price_score] [decimal](5, 2) NULL,
	[overall_score] [decimal](5, 2) NULL,
	[homologation_status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[last_audit_date] [date] NULL,
	[kraljic_category] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[incoterm] [varchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[last_audit_score] [decimal](5, 1) NULL,
	[services_offered] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[supplier_code] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[region] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[certifications] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[tier_level] [tinyint] NULL,
	[is_approved] [bit] NULL,
	[risk_level] [varchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[financial_risk] [nvarchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[geographic_risk] [nvarchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[esg_score] [decimal](5, 2) NULL,
	[clinical_score] [decimal](5, 2) NULL,
	[nonconformities_ytd] [int] NULL,
	[corrective_actions_open] [int] NULL,
	[last_audit_result] [varchar](5) COLLATE Modern_Spanish_CI_AS NULL,
	[last_incident_date] [date] NULL,
	[avg_lead_deviation_days] [decimal](6, 2) NULL,
	[country_iso2] [char](2) COLLATE Modern_Spanish_CI_AS NULL,
	[website_url] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NULL,
	[is_visi_catalog] [bit] NOT NULL,
	[sector_focus] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[tier] [tinyint] NULL
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
WITH
(
DATA_COMPRESSION = PAGE
)
END
GO
SET ANSI_PADDING OFF
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[suppliers_History]') AND name = N'ix_suppliers_History')
CREATE CLUSTERED INDEX [ix_suppliers_History] ON [master].[suppliers_History]
(
	[sys_end_time] ASC,
	[sys_start_time] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF, DATA_COMPRESSION = PAGE) ON [PRIMARY]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[tool_instances]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[tool_instances](
	[instance_id] [uniqueidentifier] NOT NULL,
	[tool_id] [uniqueidentifier] NOT NULL,
	[barcode_id] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[purchased_at] [datetime2](7) NOT NULL,
	[grinding_count] [int] NOT NULL,
	[expected_max_grindings] [int] NULL,
	[lifecycle_status] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[discarded_at] [datetime2](7) NULL,
	[discarded_reason] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[row_version] [timestamp] NOT NULL,
 CONSTRAINT [PK_tool_instances] PRIMARY KEY CLUSTERED 
(
	[instance_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_tool_instances_barcode] UNIQUE NONCLUSTERED 
(
	[barcode_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_tool_instances_pk]') AND type = 'D')
BEGIN
ALTER TABLE [master].[tool_instances] ADD  CONSTRAINT [DF_tool_instances_pk]  DEFAULT (newsequentialid()) FOR [instance_id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_tool_instances_purchased]') AND type = 'D')
BEGIN
ALTER TABLE [master].[tool_instances] ADD  CONSTRAINT [DF_tool_instances_purchased]  DEFAULT (sysutcdatetime()) FOR [purchased_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_tool_instances_grindings]') AND type = 'D')
BEGIN
ALTER TABLE [master].[tool_instances] ADD  CONSTRAINT [DF_tool_instances_grindings]  DEFAULT ((0)) FOR [grinding_count]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_tool_instances_status]') AND type = 'D')
BEGIN
ALTER TABLE [master].[tool_instances] ADD  CONSTRAINT [DF_tool_instances_status]  DEFAULT ('comprado') FOR [lifecycle_status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_tool_instances_tool]') AND parent_object_id = OBJECT_ID(N'[master].[tool_instances]'))
ALTER TABLE [master].[tool_instances]  WITH CHECK ADD  CONSTRAINT [FK_tool_instances_tool] FOREIGN KEY([tool_id])
REFERENCES [master].[tools_inventory] ([tool_id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_tool_instances_tool]') AND parent_object_id = OBJECT_ID(N'[master].[tool_instances]'))
ALTER TABLE [master].[tool_instances] CHECK CONSTRAINT [FK_tool_instances_tool]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_tool_instances_status]') AND parent_object_id = OBJECT_ID(N'[master].[tool_instances]'))
ALTER TABLE [master].[tool_instances]  WITH CHECK ADD  CONSTRAINT [CK_tool_instances_status] CHECK  (([lifecycle_status]='desechado' OR [lifecycle_status]='afilado' OR [lifecycle_status]='comprado'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_tool_instances_status]') AND parent_object_id = OBJECT_ID(N'[master].[tool_instances]'))
ALTER TABLE [master].[tool_instances] CHECK CONSTRAINT [CK_tool_instances_status]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[tool_movements]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[tool_movements](
	[movement_id] [uniqueidentifier] NOT NULL,
	[tool_id] [uniqueidentifier] NOT NULL,
	[instance_id] [uniqueidentifier] NULL,
	[movement_type] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[quantity] [int] NOT NULL,
	[occurred_at] [datetime2](7) NOT NULL,
	[occurred_by] [uniqueidentifier] NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [PK_tool_movements] PRIMARY KEY CLUSTERED 
(
	[movement_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[tool_movements]') AND name = N'IX_tool_movements_tool')
CREATE NONCLUSTERED INDEX [IX_tool_movements_tool] ON [master].[tool_movements]
(
	[tool_id] ASC,
	[occurred_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_tool_movements_pk]') AND type = 'D')
BEGIN
ALTER TABLE [master].[tool_movements] ADD  CONSTRAINT [DF_tool_movements_pk]  DEFAULT (newsequentialid()) FOR [movement_id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_tool_movements_qty]') AND type = 'D')
BEGIN
ALTER TABLE [master].[tool_movements] ADD  CONSTRAINT [DF_tool_movements_qty]  DEFAULT ((1)) FOR [quantity]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_tool_movements_occurred]') AND type = 'D')
BEGIN
ALTER TABLE [master].[tool_movements] ADD  CONSTRAINT [DF_tool_movements_occurred]  DEFAULT (sysutcdatetime()) FOR [occurred_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_tool_movements_instance]') AND parent_object_id = OBJECT_ID(N'[master].[tool_movements]'))
ALTER TABLE [master].[tool_movements]  WITH CHECK ADD  CONSTRAINT [FK_tool_movements_instance] FOREIGN KEY([instance_id])
REFERENCES [master].[tool_instances] ([instance_id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_tool_movements_instance]') AND parent_object_id = OBJECT_ID(N'[master].[tool_movements]'))
ALTER TABLE [master].[tool_movements] CHECK CONSTRAINT [FK_tool_movements_instance]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_tool_movements_tool]') AND parent_object_id = OBJECT_ID(N'[master].[tool_movements]'))
ALTER TABLE [master].[tool_movements]  WITH CHECK ADD  CONSTRAINT [FK_tool_movements_tool] FOREIGN KEY([tool_id])
REFERENCES [master].[tools_inventory] ([tool_id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_tool_movements_tool]') AND parent_object_id = OBJECT_ID(N'[master].[tool_movements]'))
ALTER TABLE [master].[tool_movements] CHECK CONSTRAINT [FK_tool_movements_tool]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_tool_movements_type]') AND parent_object_id = OBJECT_ID(N'[master].[tool_movements]'))
ALTER TABLE [master].[tool_movements]  WITH CHECK ADD  CONSTRAINT [CK_tool_movements_type] CHECK  (([movement_type]='adjust' OR [movement_type]='discard' OR [movement_type]='grinding' OR [movement_type]='out' OR [movement_type]='in'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_tool_movements_type]') AND parent_object_id = OBJECT_ID(N'[master].[tool_movements]'))
ALTER TABLE [master].[tool_movements] CHECK CONSTRAINT [CK_tool_movements_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[tools_inventory]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[tools_inventory](
	[tool_id] [uniqueidentifier] NOT NULL,
	[tool_code] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[tool_type] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[category_id] [uniqueidentifier] NULL,
	[current_stock_qty] [int] NOT NULL,
	[avg_grinding_count] [int] NOT NULL,
	[tracking_mode] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[lifecycle_status] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[updated_at] [datetime2](7) NULL,
 CONSTRAINT [PK_tools_inventory] PRIMARY KEY CLUSTERED 
(
	[tool_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_tools_inventory_code] UNIQUE NONCLUSTERED 
(
	[tool_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[tools_inventory]') AND name = N'IX_tools_inventory_type')
CREATE NONCLUSTERED INDEX [IX_tools_inventory_type] ON [master].[tools_inventory]
(
	[tool_type] ASC,
	[lifecycle_status] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_tools_inventory_pk]') AND type = 'D')
BEGIN
ALTER TABLE [master].[tools_inventory] ADD  CONSTRAINT [DF_tools_inventory_pk]  DEFAULT (newsequentialid()) FOR [tool_id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_tools_inventory_stock]') AND type = 'D')
BEGIN
ALTER TABLE [master].[tools_inventory] ADD  CONSTRAINT [DF_tools_inventory_stock]  DEFAULT ((0)) FOR [current_stock_qty]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_tools_inventory_grindings]') AND type = 'D')
BEGIN
ALTER TABLE [master].[tools_inventory] ADD  CONSTRAINT [DF_tools_inventory_grindings]  DEFAULT ((0)) FOR [avg_grinding_count]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_tools_inventory_mode]') AND type = 'D')
BEGIN
ALTER TABLE [master].[tools_inventory] ADD  CONSTRAINT [DF_tools_inventory_mode]  DEFAULT ('aggregate') FOR [tracking_mode]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_tools_inventory_status]') AND type = 'D')
BEGIN
ALTER TABLE [master].[tools_inventory] ADD  CONSTRAINT [DF_tools_inventory_status]  DEFAULT ('comprado') FOR [lifecycle_status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF_tools_inventory_created]') AND type = 'D')
BEGIN
ALTER TABLE [master].[tools_inventory] ADD  CONSTRAINT [DF_tools_inventory_created]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_tools_inventory_mode]') AND parent_object_id = OBJECT_ID(N'[master].[tools_inventory]'))
ALTER TABLE [master].[tools_inventory]  WITH CHECK ADD  CONSTRAINT [CK_tools_inventory_mode] CHECK  (([tracking_mode]='individual' OR [tracking_mode]='aggregate'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_tools_inventory_mode]') AND parent_object_id = OBJECT_ID(N'[master].[tools_inventory]'))
ALTER TABLE [master].[tools_inventory] CHECK CONSTRAINT [CK_tools_inventory_mode]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_tools_inventory_status]') AND parent_object_id = OBJECT_ID(N'[master].[tools_inventory]'))
ALTER TABLE [master].[tools_inventory]  WITH CHECK ADD  CONSTRAINT [CK_tools_inventory_status] CHECK  (([lifecycle_status]='desechado' OR [lifecycle_status]='afilado' OR [lifecycle_status]='comprado'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_tools_inventory_status]') AND parent_object_id = OBJECT_ID(N'[master].[tools_inventory]'))
ALTER TABLE [master].[tools_inventory] CHECK CONSTRAINT [CK_tools_inventory_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_tools_inventory_stock]') AND parent_object_id = OBJECT_ID(N'[master].[tools_inventory]'))
ALTER TABLE [master].[tools_inventory]  WITH CHECK ADD  CONSTRAINT [CK_tools_inventory_stock] CHECK  (([current_stock_qty]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[CK_tools_inventory_stock]') AND parent_object_id = OBJECT_ID(N'[master].[tools_inventory]'))
ALTER TABLE [master].[tools_inventory] CHECK CONSTRAINT [CK_tools_inventory_stock]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[trg_audit_master_tools_inventory]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [master].[trg_audit_master_tools_inventory] ON [master].[tools_inventory]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''master.tools_inventory'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [master].[tools_inventory] ENABLE TRIGGER [trg_audit_master_tools_inventory]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[units_of_measure]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[units_of_measure](
	[id] [uniqueidentifier] NOT NULL,
	[code] [varchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[name] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[uom_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[modified_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
 CONSTRAINT [pk_units_of_measure] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_uom_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[master].[units_of_measure]') AND name = N'IX_units_of_measure_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_units_of_measure_created_by_fk] ON [master].[units_of_measure]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__units_of_mea__id__25518C17]') AND type = 'D')
BEGIN
ALTER TABLE [master].[units_of_measure] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__units_of___creat__2645B050]') AND type = 'D')
BEGIN
ALTER TABLE [master].[units_of_measure] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__units_of___modif__2739D489]') AND type = 'D')
BEGIN
ALTER TABLE [master].[units_of_measure] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__units_of___is_ac__282DF8C2]') AND type = 'D')
BEGIN
ALTER TABLE [master].[units_of_measure] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_units_of_measure_created_by]') AND parent_object_id = OBJECT_ID(N'[master].[units_of_measure]'))
ALTER TABLE [master].[units_of_measure]  WITH CHECK ADD  CONSTRAINT [FK_units_of_measure_created_by] FOREIGN KEY([created_by])
REFERENCES [dome_iam].[users] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[master].[FK_units_of_measure_created_by]') AND parent_object_id = OBJECT_ID(N'[master].[units_of_measure]'))
ALTER TABLE [master].[units_of_measure] CHECK CONSTRAINT [FK_units_of_measure_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_uom_type]') AND parent_object_id = OBJECT_ID(N'[master].[units_of_measure]'))
ALTER TABLE [master].[units_of_measure]  WITH CHECK ADD  CONSTRAINT [ck_uom_type] CHECK  (([uom_type]='currency' OR [uom_type]='time' OR [uom_type]='quantity' OR [uom_type]='weight' OR [uom_type]='length'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[master].[ck_uom_type]') AND parent_object_id = OBJECT_ID(N'[master].[units_of_measure]'))
ALTER TABLE [master].[units_of_measure] CHECK CONSTRAINT [ck_uom_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[tr_units_of_measure_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_units_of_measure_audit] ON [master].[units_of_measure]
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
        VALUES (''units_of_measure'', ''master'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [master].[units_of_measure] ENABLE TRIGGER [tr_units_of_measure_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[TR_units_of_measure_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [master].[TR_units_of_measure_modified_at] ON [master].[units_of_measure] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [master].[units_of_measure] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [master].[units_of_measure] ENABLE TRIGGER [TR_units_of_measure_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[master].[trg_audit_master_units_of_measure]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_master_units_of_measure] ON [master].[units_of_measure]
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
                    ''master.units_of_measure'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [master].[units_of_measure] ENABLE TRIGGER [trg_audit_master_units_of_measure]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[work_order_operation_types]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[work_order_operation_types](
	[id] [smallint] IDENTITY(1,1) NOT NULL,
	[code] [varchar](60) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
 CONSTRAINT [pk_work_order_operation_types] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_woot_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_woot_name] UNIQUE NONCLUSTERED 
(
	[name] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[df_woot_is_active]') AND type = 'D')
BEGIN
ALTER TABLE [master].[work_order_operation_types] ADD  CONSTRAINT [df_woot_is_active]  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[df_woot_created_at]') AND type = 'D')
BEGIN
ALTER TABLE [master].[work_order_operation_types] ADD  CONSTRAINT [df_woot_created_at]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[zt_ai_action_proposals_proposal_type]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[zt_ai_action_proposals_proposal_type](
	[id] [uniqueidentifier] NOT NULL,
	[code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[label] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_zt_ai_action_proposals_proposal_type_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_ai_action__id__3BDA8E1D]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_ai_action_proposals_proposal_type] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_ai_act__is_ac__3CCEB256]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_ai_action_proposals_proposal_type] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_ai_act__creat__3DC2D68F]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_ai_action_proposals_proposal_type] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_ai_act__is_de__3EB6FAC8]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_ai_action_proposals_proposal_type] ADD  DEFAULT ((1)) FOR [is_demo_data]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[zt_ai_decision_rationales_decision_type]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[zt_ai_decision_rationales_decision_type](
	[id] [uniqueidentifier] NOT NULL,
	[code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[label] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_zt_ai_decision_rationales_decision_type_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_ai_decisi__id__3FAB1F01]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_ai_decision_rationales_decision_type] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_ai_dec__is_ac__409F433A]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_ai_decision_rationales_decision_type] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_ai_dec__creat__41936773]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_ai_decision_rationales_decision_type] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_ai_dec__is_de__42878BAC]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_ai_decision_rationales_decision_type] ADD  DEFAULT ((1)) FOR [is_demo_data]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[zt_ai_predictive_models_model_type]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[zt_ai_predictive_models_model_type](
	[id] [uniqueidentifier] NOT NULL,
	[code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[label] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_zt_ai_predictive_models_model_type_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_ai_predic__id__437BAFE5]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_ai_predictive_models_model_type] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_ai_pre__is_ac__446FD41E]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_ai_predictive_models_model_type] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_ai_pre__creat__4563F857]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_ai_predictive_models_model_type] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_ai_pre__is_de__46581C90]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_ai_predictive_models_model_type] ADD  DEFAULT ((1)) FOR [is_demo_data]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[zt_commercial_client_claims_defect_type]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[zt_commercial_client_claims_defect_type](
	[id] [uniqueidentifier] NOT NULL,
	[code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[label] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_zt_commercial_client_claims_defect_type_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_commercia__id__474C40C9]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_commercial_client_claims_defect_type] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_commer__is_ac__48406502]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_commercial_client_claims_defect_type] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_commer__creat__4934893B]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_commercial_client_claims_defect_type] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_commer__is_de__4A28AD74]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_commercial_client_claims_defect_type] ADD  DEFAULT ((1)) FOR [is_demo_data]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[zt_compliance_material_batches_material_type]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[zt_compliance_material_batches_material_type](
	[id] [uniqueidentifier] NOT NULL,
	[code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[label] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_zt_compliance_material_batches_material_type_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_complianc__id__4B1CD1AD]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_compliance_material_batches_material_type] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_compli__is_ac__4C10F5E6]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_compliance_material_batches_material_type] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_compli__creat__4D051A1F]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_compliance_material_batches_material_type] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_compli__is_de__4DF93E58]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_compliance_material_batches_material_type] ADD  DEFAULT ((1)) FOR [is_demo_data]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[zt_compliance_rls_policies_enforcement_type]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[zt_compliance_rls_policies_enforcement_type](
	[id] [uniqueidentifier] NOT NULL,
	[code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[label] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_zt_compliance_rls_policies_enforcement_type_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_complianc__id__4EED6291]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_compliance_rls_policies_enforcement_type] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_compli__is_ac__4FE186CA]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_compliance_rls_policies_enforcement_type] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_compli__creat__50D5AB03]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_compliance_rls_policies_enforcement_type] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_compli__is_de__51C9CF3C]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_compliance_rls_policies_enforcement_type] ADD  DEFAULT ((1)) FOR [is_demo_data]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[zt_compliance_supplier_certs_3_1_cert_type]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[zt_compliance_supplier_certs_3_1_cert_type](
	[id] [uniqueidentifier] NOT NULL,
	[code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[label] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_zt_compliance_supplier_certs_3_1_cert_type_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_complianc__id__52BDF375]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_compliance_supplier_certs_3_1_cert_type] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_compli__is_ac__53B217AE]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_compliance_supplier_certs_3_1_cert_type] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_compli__creat__54A63BE7]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_compliance_supplier_certs_3_1_cert_type] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_compli__is_de__559A6020]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_compliance_supplier_certs_3_1_cert_type] ADD  DEFAULT ((1)) FOR [is_demo_data]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[zt_dms_format_registry_mime_type]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[zt_dms_format_registry_mime_type](
	[id] [uniqueidentifier] NOT NULL,
	[code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[label] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_zt_dms_format_registry_mime_type_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_dms_forma__id__568E8459]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_dms_format_registry_mime_type] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_dms_fo__is_ac__5782A892]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_dms_format_registry_mime_type] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_dms_fo__creat__5876CCCB]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_dms_format_registry_mime_type] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_dms_fo__is_de__596AF104]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_dms_format_registry_mime_type] ADD  DEFAULT ((1)) FOR [is_demo_data]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[zt_dome_core_quorum_requests_operation_type]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[zt_dome_core_quorum_requests_operation_type](
	[id] [uniqueidentifier] NOT NULL,
	[code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[label] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_zt_dome_core_quorum_requests_operation_type_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_dome_core__id__5A5F153D]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_dome_core_quorum_requests_operation_type] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_dome_c__is_ac__5B533976]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_dome_core_quorum_requests_operation_type] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_dome_c__creat__5C475DAF]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_dome_core_quorum_requests_operation_type] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_dome_c__is_de__5D3B81E8]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_dome_core_quorum_requests_operation_type] ADD  DEFAULT ((1)) FOR [is_demo_data]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[zt_dome_core_survival_journal_operation_type]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[zt_dome_core_survival_journal_operation_type](
	[id] [uniqueidentifier] NOT NULL,
	[code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[label] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_zt_dome_core_survival_journal_operation_type_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_dome_core__id__5E2FA621]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_dome_core_survival_journal_operation_type] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_dome_c__is_ac__5F23CA5A]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_dome_core_survival_journal_operation_type] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_dome_c__creat__6017EE93]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_dome_core_survival_journal_operation_type] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_dome_c__is_de__610C12CC]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_dome_core_survival_journal_operation_type] ADD  DEFAULT ((1)) FOR [is_demo_data]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[zt_dome_iam_cache_strategy_metadata_data_type]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[zt_dome_iam_cache_strategy_metadata_data_type](
	[id] [uniqueidentifier] NOT NULL,
	[code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[label] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_zt_dome_iam_cache_strategy_metadata_data_type_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_dome_iam___id__62003705]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_dome_iam_cache_strategy_metadata_data_type] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_dome_i__is_ac__62F45B3E]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_dome_iam_cache_strategy_metadata_data_type] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_dome_i__creat__63E87F77]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_dome_iam_cache_strategy_metadata_data_type] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_dome_i__is_de__64DCA3B0]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_dome_iam_cache_strategy_metadata_data_type] ADD  DEFAULT ((1)) FOR [is_demo_data]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[zt_dome_iam_permissions_resource_type]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[zt_dome_iam_permissions_resource_type](
	[id] [uniqueidentifier] NOT NULL,
	[code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[label] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_zt_dome_iam_permissions_resource_type_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_dome_iam___id__65D0C7E9]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_dome_iam_permissions_resource_type] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_dome_i__is_ac__66C4EC22]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_dome_iam_permissions_resource_type] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_dome_i__creat__67B9105B]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_dome_iam_permissions_resource_type] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_dome_i__is_de__68AD3494]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_dome_iam_permissions_resource_type] ADD  DEFAULT ((1)) FOR [is_demo_data]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[zt_dome_monitoring_monitoring_alerts_alert_type]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[zt_dome_monitoring_monitoring_alerts_alert_type](
	[id] [uniqueidentifier] NOT NULL,
	[code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[label] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_zt_dome_monitoring_monitoring_alerts_alert_type_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_dome_moni__id__69A158CD]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_dome_monitoring_monitoring_alerts_alert_type] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_dome_m__is_ac__6A957D06]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_dome_monitoring_monitoring_alerts_alert_type] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_dome_m__creat__6B89A13F]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_dome_monitoring_monitoring_alerts_alert_type] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_dome_m__is_de__6C7DC578]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_dome_monitoring_monitoring_alerts_alert_type] ADD  DEFAULT ((1)) FOR [is_demo_data]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[zt_dome_sec_aegis_alerts_alert_type]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[zt_dome_sec_aegis_alerts_alert_type](
	[id] [uniqueidentifier] NOT NULL,
	[code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[label] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_zt_dome_sec_aegis_alerts_alert_type_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_dome_sec___id__6D71E9B1]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_dome_sec_aegis_alerts_alert_type] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_dome_s__is_ac__6E660DEA]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_dome_sec_aegis_alerts_alert_type] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_dome_s__creat__6F5A3223]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_dome_sec_aegis_alerts_alert_type] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_dome_s__is_de__704E565C]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_dome_sec_aegis_alerts_alert_type] ADD  DEFAULT ((1)) FOR [is_demo_data]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[zt_dome_sec_permission_changes_change_type]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[zt_dome_sec_permission_changes_change_type](
	[id] [uniqueidentifier] NOT NULL,
	[code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[label] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_zt_dome_sec_permission_changes_change_type_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_dome_sec___id__71427A95]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_dome_sec_permission_changes_change_type] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_dome_s__is_ac__72369ECE]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_dome_sec_permission_changes_change_type] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_dome_s__creat__732AC307]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_dome_sec_permission_changes_change_type] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_dome_s__is_de__741EE740]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_dome_sec_permission_changes_change_type] ADD  DEFAULT ((1)) FOR [is_demo_data]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[zt_dome_sec_vulnerability_scans_scan_type]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[zt_dome_sec_vulnerability_scans_scan_type](
	[id] [uniqueidentifier] NOT NULL,
	[code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[label] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_zt_dome_sec_vulnerability_scans_scan_type_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_dome_sec___id__75130B79]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_dome_sec_vulnerability_scans_scan_type] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_dome_s__is_ac__76072FB2]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_dome_sec_vulnerability_scans_scan_type] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_dome_s__creat__76FB53EB]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_dome_sec_vulnerability_scans_scan_type] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_dome_s__is_de__77EF7824]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_dome_sec_vulnerability_scans_scan_type] ADD  DEFAULT ((1)) FOR [is_demo_data]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[zt_engineering_feasibility_studies_required_press_type]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[zt_engineering_feasibility_studies_required_press_type](
	[id] [uniqueidentifier] NOT NULL,
	[code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[label] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_zt_engineering_feasibility_studies_required_press_type_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_engineeri__id__78E39C5D]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_engineering_feasibility_studies_required_press_type] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_engine__is_ac__79D7C096]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_engineering_feasibility_studies_required_press_type] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_engine__creat__7ACBE4CF]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_engineering_feasibility_studies_required_press_type] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_engine__is_de__7BC00908]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_engineering_feasibility_studies_required_press_type] ADD  DEFAULT ((1)) FOR [is_demo_data]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[zt_engineering_press_setup_recipes_lubrication_type]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[zt_engineering_press_setup_recipes_lubrication_type](
	[id] [uniqueidentifier] NOT NULL,
	[code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[label] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_zt_engineering_press_setup_recipes_lubrication_type_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_engineeri__id__7CB42D41]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_engineering_press_setup_recipes_lubrication_type] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_engine__is_ac__7DA8517A]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_engineering_press_setup_recipes_lubrication_type] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_engine__creat__7E9C75B3]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_engineering_press_setup_recipes_lubrication_type] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_engine__is_de__7F9099EC]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_engineering_press_setup_recipes_lubrication_type] ADD  DEFAULT ((1)) FOR [is_demo_data]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[zt_engineering_wear_model_params_material_type]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[zt_engineering_wear_model_params_material_type](
	[id] [uniqueidentifier] NOT NULL,
	[code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[label] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_zt_engineering_wear_model_params_material_type_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_engineeri__id__0084BE25]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_engineering_wear_model_params_material_type] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_engine__is_ac__0178E25E]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_engineering_wear_model_params_material_type] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_engine__creat__026D0697]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_engineering_wear_model_params_material_type] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_engine__is_de__03612AD0]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_engineering_wear_model_params_material_type] ADD  DEFAULT ((1)) FOR [is_demo_data]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[zt_maintenance_calibration_instruments_instrument_type]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[zt_maintenance_calibration_instruments_instrument_type](
	[id] [uniqueidentifier] NOT NULL,
	[code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[label] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_zt_maintenance_calibration_instruments_instrument_type_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_maintenan__id__04554F09]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_maintenance_calibration_instruments_instrument_type] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_mainte__is_ac__05497342]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_maintenance_calibration_instruments_instrument_type] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_mainte__creat__063D977B]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_maintenance_calibration_instruments_instrument_type] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_mainte__is_de__0731BBB4]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_maintenance_calibration_instruments_instrument_type] ADD  DEFAULT ((1)) FOR [is_demo_data]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[zt_maintenance_wo_escalation_rules_event_type]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[zt_maintenance_wo_escalation_rules_event_type](
	[id] [uniqueidentifier] NOT NULL,
	[code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[label] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_zt_maintenance_wo_escalation_rules_event_type_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_maintenan__id__0825DFED]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_maintenance_wo_escalation_rules_event_type] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_mainte__is_ac__091A0426]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_maintenance_wo_escalation_rules_event_type] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_mainte__creat__0A0E285F]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_maintenance_wo_escalation_rules_event_type] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_mainte__is_de__0B024C98]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_maintenance_wo_escalation_rules_event_type] ADD  DEFAULT ((1)) FOR [is_demo_data]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[zt_maintenance_work_order_operations_operation_name]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[zt_maintenance_work_order_operations_operation_name](
	[id] [uniqueidentifier] NOT NULL,
	[code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[label] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_zt_maintenance_work_order_operations_operation_name_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_maintenan__id__0BF670D1]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_maintenance_work_order_operations_operation_name] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_mainte__is_ac__0CEA950A]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_maintenance_work_order_operations_operation_name] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_mainte__creat__0DDEB943]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_maintenance_work_order_operations_operation_name] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_mainte__is_de__0ED2DD7C]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_maintenance_work_order_operations_operation_name] ADD  DEFAULT ((1)) FOR [is_demo_data]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[zt_master_coatings_coating_type]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[zt_master_coatings_coating_type](
	[id] [uniqueidentifier] NOT NULL,
	[code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[label] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_zt_master_coatings_coating_type_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_master_co__id__0FC701B5]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_master_coatings_coating_type] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_master__is_ac__10BB25EE]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_master_coatings_coating_type] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_master__creat__11AF4A27]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_master_coatings_coating_type] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_master__is_de__12A36E60]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_master_coatings_coating_type] ADD  DEFAULT ((1)) FOR [is_demo_data]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[zt_master_departments_department_type]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[zt_master_departments_department_type](
	[id] [uniqueidentifier] NOT NULL,
	[code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[label] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_zt_master_departments_department_type_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_master_de__id__13979299]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_master_departments_department_type] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_master__is_ac__148BB6D2]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_master_departments_department_type] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_master__creat__157FDB0B]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_master_departments_department_type] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_master__is_de__1673FF44]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_master_departments_department_type] ADD  DEFAULT ((1)) FOR [is_demo_data]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[zt_nexus_digital_thread_links_link_type]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[zt_nexus_digital_thread_links_link_type](
	[id] [uniqueidentifier] NOT NULL,
	[code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[label] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_zt_nexus_digital_thread_links_link_type_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_nexus_dig__id__1768237D]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_nexus_digital_thread_links_link_type] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_nexus___is_ac__185C47B6]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_nexus_digital_thread_links_link_type] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_nexus___creat__19506BEF]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_nexus_digital_thread_links_link_type] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_nexus___is_de__1A449028]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_nexus_digital_thread_links_link_type] ADD  DEFAULT ((1)) FOR [is_demo_data]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[zt_nexus_event_bus_event_type]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[zt_nexus_event_bus_event_type](
	[id] [uniqueidentifier] NOT NULL,
	[code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[label] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_zt_nexus_event_bus_event_type_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_nexus_eve__id__1B38B461]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_nexus_event_bus_event_type] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_nexus___is_ac__1C2CD89A]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_nexus_event_bus_event_type] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_nexus___creat__1D20FCD3]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_nexus_event_bus_event_type] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_nexus___is_de__1E15210C]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_nexus_event_bus_event_type] ADD  DEFAULT ((1)) FOR [is_demo_data]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[zt_nexus_i18n_overrides_entity_type]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[zt_nexus_i18n_overrides_entity_type](
	[id] [uniqueidentifier] NOT NULL,
	[code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[label] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_zt_nexus_i18n_overrides_entity_type_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_nexus_i18__id__1F094545]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_nexus_i18n_overrides_entity_type] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_nexus___is_ac__1FFD697E]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_nexus_i18n_overrides_entity_type] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_nexus___creat__20F18DB7]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_nexus_i18n_overrides_entity_type] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_nexus___is_de__21E5B1F0]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_nexus_i18n_overrides_entity_type] ADD  DEFAULT ((1)) FOR [is_demo_data]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[zt_nexus_inbox_entity_type]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[zt_nexus_inbox_entity_type](
	[id] [uniqueidentifier] NOT NULL,
	[code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[label] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_zt_nexus_inbox_entity_type_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_nexus_inb__id__22D9D629]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_nexus_inbox_entity_type] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_nexus___is_ac__23CDFA62]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_nexus_inbox_entity_type] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_nexus___creat__24C21E9B]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_nexus_inbox_entity_type] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_nexus___is_de__25B642D4]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_nexus_inbox_entity_type] ADD  DEFAULT ((1)) FOR [is_demo_data]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[zt_nexus_workflow_templates_entity_type]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[zt_nexus_workflow_templates_entity_type](
	[id] [uniqueidentifier] NOT NULL,
	[code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[label] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_zt_nexus_workflow_templates_entity_type_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_nexus_wor__id__26AA670D]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_nexus_workflow_templates_entity_type] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_nexus___is_ac__279E8B46]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_nexus_workflow_templates_entity_type] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_nexus___creat__2892AF7F]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_nexus_workflow_templates_entity_type] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_nexus___is_de__2986D3B8]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_nexus_workflow_templates_entity_type] ADD  DEFAULT ((1)) FOR [is_demo_data]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[zt_quality_amfe_lines_potential_failure_mode]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[zt_quality_amfe_lines_potential_failure_mode](
	[id] [uniqueidentifier] NOT NULL,
	[code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[label] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_zt_quality_amfe_lines_potential_failure_mode_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_quality_a__id__2A7AF7F1]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_quality_amfe_lines_potential_failure_mode] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_qualit__is_ac__2B6F1C2A]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_quality_amfe_lines_potential_failure_mode] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_qualit__creat__2C634063]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_quality_amfe_lines_potential_failure_mode] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_qualit__is_de__2D57649C]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_quality_amfe_lines_potential_failure_mode] ADD  DEFAULT ((1)) FOR [is_demo_data]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[zt_quality_control_plan_characteristics_gauge_type]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[zt_quality_control_plan_characteristics_gauge_type](
	[id] [uniqueidentifier] NOT NULL,
	[code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[label] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_zt_quality_control_plan_characteristics_gauge_type_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_quality_c__id__2E4B88D5]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_quality_control_plan_characteristics_gauge_type] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_qualit__is_ac__2F3FAD0E]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_quality_control_plan_characteristics_gauge_type] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_qualit__creat__3033D147]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_quality_control_plan_characteristics_gauge_type] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_qualit__is_de__3127F580]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_quality_control_plan_characteristics_gauge_type] ADD  DEFAULT ((1)) FOR [is_demo_data]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[zt_quality_fmea_items_failure_mode]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[zt_quality_fmea_items_failure_mode](
	[id] [uniqueidentifier] NOT NULL,
	[code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[label] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_zt_quality_fmea_items_failure_mode_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_quality_f__id__321C19B9]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_quality_fmea_items_failure_mode] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_qualit__is_ac__33103DF2]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_quality_fmea_items_failure_mode] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_qualit__creat__3404622B]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_quality_fmea_items_failure_mode] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_qualit__is_de__34F88664]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_quality_fmea_items_failure_mode] ADD  DEFAULT ((1)) FOR [is_demo_data]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[zt_quality_homologation_checklists_checklist_type]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[zt_quality_homologation_checklists_checklist_type](
	[id] [uniqueidentifier] NOT NULL,
	[code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[label] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_zt_quality_homologation_checklists_checklist_type_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_quality_h__id__35ECAA9D]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_quality_homologation_checklists_checklist_type] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_qualit__is_ac__36E0CED6]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_quality_homologation_checklists_checklist_type] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_qualit__creat__37D4F30F]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_quality_homologation_checklists_checklist_type] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_qualit__is_de__38C91748]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_quality_homologation_checklists_checklist_type] ADD  DEFAULT ((1)) FOR [is_demo_data]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[zt_quality_incoming_inspections_material_type]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[zt_quality_incoming_inspections_material_type](
	[id] [uniqueidentifier] NOT NULL,
	[code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[label] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_zt_quality_incoming_inspections_material_type_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_quality_i__id__39BD3B81]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_quality_incoming_inspections_material_type] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_qualit__is_ac__3AB15FBA]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_quality_incoming_inspections_material_type] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_qualit__creat__3BA583F3]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_quality_incoming_inspections_material_type] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_qualit__is_de__3C99A82C]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_quality_incoming_inspections_material_type] ADD  DEFAULT ((1)) FOR [is_demo_data]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[zt_rdi_stamping_trials_lubricant_type]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[zt_rdi_stamping_trials_lubricant_type](
	[id] [uniqueidentifier] NOT NULL,
	[code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[label] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_zt_rdi_stamping_trials_lubricant_type_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_rdi_stamp__id__3D8DCC65]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_rdi_stamping_trials_lubricant_type] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_rdi_st__is_ac__3E81F09E]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_rdi_stamping_trials_lubricant_type] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_rdi_st__creat__3F7614D7]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_rdi_stamping_trials_lubricant_type] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_rdi_st__is_de__406A3910]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_rdi_stamping_trials_lubricant_type] ADD  DEFAULT ((1)) FOR [is_demo_data]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[zt_sustainability_energy_readings_energy_source]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[zt_sustainability_energy_readings_energy_source](
	[id] [uniqueidentifier] NOT NULL,
	[code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[label] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_zt_sustainability_energy_readings_energy_source_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_sustainab__id__415E5D49]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_sustainability_energy_readings_energy_source] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_sustai__is_ac__42528182]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_sustainability_energy_readings_energy_source] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_sustai__creat__4346A5BB]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_sustainability_energy_readings_energy_source] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_sustai__is_de__443AC9F4]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_sustainability_energy_readings_energy_source] ADD  DEFAULT ((1)) FOR [is_demo_data]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[zt_ui_ai_widget_contexts_data_source]') AND type in (N'U'))
BEGIN
CREATE TABLE [master].[zt_ui_ai_widget_contexts_data_source](
	[id] [uniqueidentifier] NOT NULL,
	[code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[label] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_zt_ui_ai_widget_contexts_data_source_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_ui_ai_wid__id__452EEE2D]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_ui_ai_widget_contexts_data_source] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_ui_ai___is_ac__46231266]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_ui_ai_widget_contexts_data_source] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_ui_ai___creat__4717369F]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_ui_ai_widget_contexts_data_source] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[DF__zt_ui_ai___is_de__480B5AD8]') AND type = 'D')
BEGIN
ALTER TABLE [master].[zt_ui_ai_widget_contexts_data_source] ADD  DEFAULT ((1)) FOR [is_demo_data]
END

GO

-- ##### VISTAS (14) — IF NOT EXISTS #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[master].[v_assets]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW [master].[v_assets]
AS
SELECT
    CAST(d.id AS NVARCHAR(36))           AS asset_id,
    CAST(''die'' AS VARCHAR(50))           AS asset_type,
    CAST(d.die_number AS NVARCHAR(100))  AS asset_code,
    CAST(d.die_number AS NVARCHAR(255))  AS asset_name,
    CAST(d.status AS NVARCHAR(50))       AS asset_status,
    d.company_id                          AS company_id,
    d.is_active                           AS is_active,
    d.created_at                          AS created_at,
    CAST(''engineering.dies'' AS VARCHAR(64)) AS source_table
FROM engineering.dies d
UNION ALL
SELECT CAST(m.id AS NVARCHAR(36)), CAST(''machine'' AS VARCHAR(50)),
       CAST(m.asset_code AS NVARCHAR(100)), CAST(m.name AS NVARCHAR(255)),
       CAST(m.status AS NVARCHAR(50)), m.company_id, m.is_active, m.created_at,
       CAST(''master.machines'' AS VARCHAR(64))
FROM master.machines m
UNION ALL
SELECT CAST(al.id AS NVARCHAR(36)), CAST(al.asset_type AS VARCHAR(50)),
       CAST(NULL AS NVARCHAR(100)), CAST(al.asset_name AS NVARCHAR(255)),
       CAST(NULL AS NVARCHAR(50)), al.company_id, al.is_active, al.created_at,
       CAST(''master.asset_lifecycle'' AS VARCHAR(64))
FROM master.asset_lifecycle al
UNION ALL
SELECT CAST(ar.id AS NVARCHAR(36)), CAST(''asset_register'' AS VARCHAR(50)),
       CAST(ar.asset_code AS NVARCHAR(100)), CAST(ar.asset_name AS NVARCHAR(255)),
       CAST(NULL AS NVARCHAR(50)), ar.company_id, ISNULL(ar.is_active, 1), ar.created_at,
       CAST(''maintenance.asset_register'' AS VARCHAR(64))
FROM maintenance.asset_register ar
UNION ALL
SELECT CAST(ga.id AS NVARCHAR(36)), CAST(''gct_asset'' AS VARCHAR(50)),
       CAST(NULL AS NVARCHAR(100)), CAST(ga.asset_name AS NVARCHAR(255)),
       CAST(NULL AS NVARCHAR(50)), ga.company_id, ga.is_active, ga.created_at,
       CAST(''costing.gct_assets'' AS VARCHAR(64))
FROM costing.gct_assets ga;

' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[master].[v_code_lookup]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE VIEW master.v_code_lookup
        AS
        /*
          Vista de consulta bidireccional Smart-Code â†” MDCT.
          Generada por PaverOS V001 Sprint 1.1 (ADR-004 decisiÃ³n 15).
          Consulta segura de solo lectura â€” no modificar datos aquÃ­.
        */
        SELECT
            ct.instance_id,
            ct.smart_code,
            ct.mdct_code,
            -- CÃ³digo Smart-Code completo: posiciÃ³n + revisiÃ³n (ej: ''P010-01'')
            CONCAT(ct.smart_code_position, ''-'', ct.smart_code_revision)
                AS smart_full,
            -- CÃ³digo MDCT completo: posiciÃ³n-troquel-revisiÃ³n-lote (formato MDCT v6.3)
            CONCAT(
                ct.mdct_position, ''-'',
                ct.mdct_die_number, ''-'',
                ct.mdct_revision, ''-'',
                ct.mdct_lot
            ) AS mdct_full
        FROM master.code_translations ct;
        ' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[master].[v_current_min_stock]'))
EXEC dbo.sp_executesql @statement = N'
CREATE   VIEW master.v_current_min_stock AS
/*
  Vista PaverOS V004 Sprint 1.4.
  Muestra Ãºnicamente los niveles Min-Max vigentes (valid_to IS NULL).
  DecisiÃ³n 16 ADR-004: el dato operativo para el Responsable Mantenimiento Troqueles.
  El trigger tr_paveros_minmax_append_only garantiza que solo haya 1 registro
  vigente por (item_id, company_id) en cualquier momento.
  Columna set_by_user_id: Sprint 1.7 cruzarÃ¡ con master.users para nombre real.
*/
SELECT
    level_id,
    item_id,
    company_id,
    min_qty,
    max_qty,
    reorder_qty,
    set_by_user_id,
    set_at,
    rationale,
    valid_from
FROM master.minimum_stock_levels
WHERE valid_to IS NULL;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[master].[v_department_coverage]'))
EXEC dbo.sp_executesql @statement = N'
-- ============================================================================
-- BLOQUE 5: Vista master.v_department_coverage
-- Cobertura: cuantas maquinas y operarios tiene cada departamento
-- ============================================================================

CREATE   VIEW master.v_department_coverage
AS
SELECT
    c.id                                AS company_id,
    c.name                              AS company_name,
    d.id                                AS department_id,
    d.department_code,
    d.department_name,
    d.department_type,
    (SELECT COUNT(*) FROM master.machines m
        WHERE m.department_id = d.id AND m.is_active = 1)  AS machines_count,
    (SELECT COUNT(*) FROM box00_adn.staff s
        WHERE s.department_id = d.id AND s.is_active = 1)  AS staff_count
FROM master.departments AS d
INNER JOIN box00_adn.companies AS c ON c.id = d.company_id
WHERE d.is_active = 1;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[master].[v_departments_by_company]'))
EXEC dbo.sp_executesql @statement = N'
-- ============================================================================
-- BLOQUE 4: Vista master.v_departments_by_company
-- ============================================================================

CREATE   VIEW master.v_departments_by_company
AS
SELECT
    c.id                        AS company_id,
    c.name                      AS company_name,
    d.id                        AS department_id,
    d.department_code,
    d.department_name,
    d.department_type,
    d.parent_department_id,
    p.department_name           AS parent_department_name,
    s.first_name + N'' '' + s.last_name AS head_name,
    d.cost_center,
    d.is_active
FROM master.departments AS d
INNER JOIN box00_adn.companies AS c ON c.id = d.company_id
LEFT JOIN master.departments AS p ON p.id = d.parent_department_id
LEFT JOIN box00_adn.staff AS s ON s.id = d.head_staff_id
WHERE d.is_active = 1;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[master].[v_expert_conformity]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW master.v_expert_conformity AS
WITH counts AS (
    SELECT
        (SELECT COUNT(*) FROM sys.objects WHERE schema_id=SCHEMA_ID(''dome_legal'')) AS dome_legal_n,
        (SELECT COUNT(*) FROM sys.objects WHERE schema_id=SCHEMA_ID(''compliance'')) AS compliance_n,
        (SELECT COUNT(*) FROM sys.objects WHERE schema_id=SCHEMA_ID(''dome_iam'')) AS dome_iam_n,
        (SELECT COUNT(*) FROM sys.objects WHERE schema_id=SCHEMA_ID(''dome_sec'')) AS dome_sec_n,
        (SELECT COUNT(*) FROM sys.objects WHERE schema_id=SCHEMA_ID(''auth'')) AS auth_n,
        (SELECT COUNT(*) FROM sys.objects WHERE schema_id=SCHEMA_ID(''rrhh'')) AS rrhh_n,
        (SELECT COUNT(*) FROM sys.objects WHERE schema_id=SCHEMA_ID(''quality'')) AS quality_n,
        (SELECT COUNT(*) FROM sys.objects WHERE schema_id=SCHEMA_ID(''production'')) AS production_n,
        (SELECT COUNT(*) FROM sys.objects WHERE schema_id=SCHEMA_ID(''engineering'')) AS engineering_n,
        (SELECT COUNT(*) FROM sys.objects WHERE schema_id=SCHEMA_ID(''maintenance'')) AS maintenance_n,
        (SELECT COUNT(*) FROM sys.objects WHERE schema_id=SCHEMA_ID(''logistics'')) AS logistics_n,
        (SELECT COUNT(*) FROM sys.objects WHERE schema_id=SCHEMA_ID(''sustainability'')) AS sustainability_n,
        (SELECT COUNT(*) FROM sys.objects WHERE schema_id=SCHEMA_ID(''knowledge'')) AS knowledge_n,
        (SELECT COUNT(*) FROM sys.objects WHERE schema_id=SCHEMA_ID(''rdi'')) AS rdi_n,
        (SELECT COUNT(*) FROM sys.objects WHERE schema_id=SCHEMA_ID(''digital_thread'')) AS digital_thread_n,
        (SELECT COUNT(*) FROM sys.objects WHERE schema_id=SCHEMA_ID(''ai'')) AS ai_n,
        (SELECT COUNT(*) FROM sys.objects WHERE schema_id=SCHEMA_ID(''mdm'')) AS mdm_n,
        (SELECT COUNT(*) FROM sys.objects WHERE schema_id=SCHEMA_ID(''isa95'')) AS isa95_n,
        (SELECT COUNT(*) FROM sys.objects WHERE schema_id=SCHEMA_ID(''analytics'')) AS analytics_n,
        (SELECT COUNT(*) FROM dbo.business_invariants WHERE is_active=1) AS invariants_n,
        (SELECT COUNT(*) FROM dbo.business_invariants WHERE is_active=1 AND verification_query IS NOT NULL) AS invariants_auto_n,
        (SELECT COUNT(*) FROM sys.foreign_keys WHERE is_not_trusted=0) AS fks_trusted_n,
        (SELECT COUNT(*) FROM sys.check_constraints WHERE is_not_trusted=0) AS checks_trusted_n,
        (SELECT COUNT(*) FROM sys.check_constraints WHERE is_not_trusted=1) AS checks_untrusted_n,
        (SELECT COUNT(*) FROM sys.indexes i JOIN sys.partition_schemes ps ON i.data_space_id=ps.data_space_id WHERE ps.name LIKE ''PS_monthly%'') AS partitioned_n,
        -- Cobertura documentaciÃ³n (cierra #1 #14)
        (SELECT SUM(CASE WHEN description IS NOT NULL THEN 1 ELSE 0 END) FROM dbo.v_data_dictionary) AS cols_doc,
        (SELECT COUNT(*) FROM dbo.v_data_dictionary) AS cols_total,
        -- Schema_catalog refresh (cierra #41 IA Gemelos)
        (SELECT COUNT(*) FROM ai.schema_catalog WHERE is_active=1) AS schema_catalog_rows,
        -- Indicadores presencia (1/0)
        CASE WHEN OBJECT_ID(''dbo.business_invariants'') IS NOT NULL THEN 1 ELSE 0 END AS has_invariants,
        CASE WHEN OBJECT_ID(''analytics.feature_usage'') IS NOT NULL THEN 1 ELSE 0 END AS has_feature_tracking,
        CASE WHEN OBJECT_ID(''isa95.l0_physical_devices'') IS NOT NULL THEN 1 ELSE 0 END AS has_isa95,
        CASE WHEN OBJECT_ID(''dbo.v_data_dictionary'') IS NOT NULL THEN 1 ELSE 0 END AS has_data_dict,
        CASE WHEN OBJECT_ID(''auth.webauthn_challenges'') IS NOT NULL THEN 1 ELSE 0 END AS has_webauthn,
        CASE WHEN OBJECT_ID(''mdm.v_companies'') IS NOT NULL THEN 1 ELSE 0 END AS has_mdm,
        CASE WHEN OBJECT_ID(''dome_legal.audit_trail'') IS NOT NULL THEN 1 ELSE 0 END AS has_audit_trail
)
SELECT
    e.expert_id, e.expert_role, e.tribunal, e.obsession, e.pillar_id, e.beneficiary,
    -- Doc cobertura porcentual (0-100)
    CAST(100.0 * c.cols_doc / NULLIF(c.cols_total,0) AS DECIMAL(5,1)) AS doc_coverage_pct,
    -- Score CONTEXTUAL â€” usa datos reales actuales
    CASE e.expert_id
        -- TRIBUNAL I (diseÃ±o/arquitectura)
        WHEN 1  THEN c.has_invariants*15 + c.has_data_dict*20 + c.has_mdm*10 + c.has_audit_trail*10 + (CASE WHEN c.cols_doc >= 12000 THEN 30 ELSE 0 END) + (CASE WHEN c.invariants_n >= 30 THEN 15 ELSE c.invariants_n/2 END)
        WHEN 2  THEN c.has_invariants*20 + (CASE WHEN c.checks_untrusted_n = 0 THEN 30 ELSE 15 END) + (CASE WHEN c.fks_trusted_n >= 1170 THEN 30 ELSE 15 END) + (CASE WHEN c.invariants_auto_n >= 8 THEN 20 ELSE c.invariants_auto_n*2 END)
        WHEN 3  THEN (CASE WHEN c.dome_iam_n >= 40 THEN 30 ELSE c.dome_iam_n END) + (CASE WHEN c.dome_sec_n >= 50 THEN 25 ELSE c.dome_sec_n/2 END) + c.has_webauthn*15 + 30
        WHEN 4  THEN 50    -- backup OK, falta Always On AG (sin cÃ³digo)
        WHEN 10 THEN 85    -- backend refactor + tests + cache + tracing
        WHEN 11 THEN 90    -- frontend tsc 0/0, vitest 35/35, build OK
        WHEN 12 THEN 35    -- parquet script existe pero no scheduled
        WHEN 14 THEN c.has_data_dict*30 + (CASE WHEN c.cols_doc >= 12000 THEN 40 ELSE c.cols_doc/300 END) + (CASE WHEN c.knowledge_n >= 15 THEN 20 ELSE c.knowledge_n END) + 10
        -- TRIBUNAL II
        WHEN 5  THEN 60   -- visual_management + tsc OK
        WHEN 6  THEN 20   -- PLC mock, sin hardware
        WHEN 7  THEN 25   -- sensores no instalados
        WHEN 8  THEN (c.quality_n/4) + (c.compliance_n/5) + 30
        WHEN 9  THEN c.logistics_n*4 + 20
        WHEN 13 THEN c.production_n/2 + 40
        WHEN 15 THEN c.has_feature_tracking*60 + 30
        WHEN 30 THEN 65
        WHEN 35 THEN 55
        -- TRIBUNAL III
        WHEN 16 THEN 70
        WHEN 17 THEN c.sustainability_n*4 + 5
        WHEN 18 THEN (c.compliance_n/5) + c.dome_legal_n*5 + 25
        WHEN 21 THEN c.has_feature_tracking*60 + 25
        WHEN 22 THEN c.knowledge_n*3 + 10
        WHEN 24 THEN c.quality_n/3 + 25
        WHEN 31 THEN c.rrhh_n/3 + 20
        WHEN 32 THEN 65
        WHEN 36 THEN 50
        -- TRIBUNAL IV
        WHEN 19 THEN 70
        WHEN 20 THEN 70
        WHEN 23 THEN 30
        WHEN 25 THEN c.engineering_n/3 + 30
        WHEN 26 THEN c.engineering_n/5 + 40
        WHEN 27 THEN c.maintenance_n/3 + 15
        WHEN 28 THEN 75
        WHEN 29 THEN 85
        WHEN 33 THEN 65
        WHEN 34 THEN 55
        WHEN 45 THEN 35
        -- TRIBUNAL V
        WHEN 37 THEN c.has_isa95*40 + c.isa95_n*5 + 25
        WHEN 38 THEN 80   -- ai.py/spare_parts.py refactored, ESLint 0/0, tsc 0
        WHEN 39 THEN c.knowledge_n*2 + c.rdi_n*3 + 25
        WHEN 40 THEN 70
        WHEN 41 THEN c.digital_thread_n*5 + c.ai_n/3 + (CASE WHEN c.schema_catalog_rows >= 12000 THEN 30 ELSE 0 END)
        WHEN 42 THEN 85   -- ai_hitl + concilio + filosofia PGO
        WHEN 43 THEN 35
        WHEN 44 THEN c.has_webauthn*40 + 40
        ELSE 0
    END AS bd_score,
    CASE
        WHEN e.expert_id IN (25, 26, 29, 42) THEN ''COMPLIANT''
        WHEN e.expert_id IN (4, 6, 7, 12, 23, 43, 45) THEN ''GAP''
        ELSE ''DYNAMIC''
    END AS status_initial
FROM master.pgo_expert_obsessions e
CROSS JOIN counts c
WHERE e.is_active = 1
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[master].[v_expert_conformity_final]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW master.v_expert_conformity_final AS
SELECT
    expert_id, expert_role, tribunal, obsession, pillar_id, beneficiary,
    doc_coverage_pct,
    CASE WHEN bd_score > 100 THEN 100 ELSE bd_score END AS bd_score_final,
    CASE
        WHEN status_initial = ''COMPLIANT'' THEN ''COMPLIANT''
        WHEN status_initial = ''GAP'' THEN ''GAP''
        WHEN bd_score >= 80 THEN ''COMPLIANT''
        WHEN bd_score >= 50 THEN ''PARTIAL''
        WHEN bd_score >= 30 THEN ''LOW''
        ELSE ''GAP''
    END AS status
FROM master.v_expert_conformity
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[master].[v_machine_amortization]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW master.v_machine_amortization AS
SELECT
    m.id, m.asset_code, m.name, m.machine_category,
    m.purchase_cost_eur, m.amortization_months,
    CASE WHEN m.purchase_cost_eur > 0 AND m.amortization_months > 0
         THEN ROUND(m.purchase_cost_eur / m.amortization_months, 2)
         ELSE NULL END AS monthly_amortization_eur,
    CASE WHEN m.purchase_cost_eur > 0 AND m.amortization_months > 0
         THEN ROUND(m.purchase_cost_eur / m.amortization_months * 12, 2)
         ELSE NULL END AS annual_amortization_eur,
    m.hostname, m.ip_address, m.os_version,
    m.company_id, m.status
FROM master.machines m;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[master].[v_machine_rate_current]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW master.v_machine_rate_current
WITH SCHEMABINDING
AS
-- Vista de tarifa vigente por mÃ¡quina.
-- Usa Ã­ndice filtrado IX_machine_rate_history_vigente para rendimiento Ã³ptimo.
-- WITH SCHEMABINDING impide DROP/ALTER de columnas referenciadas sin DROP previo de la vista.
SELECT
    m.id                                            AS machine_id,
    m.asset_code                                    AS codigo_activo,
    m.name                                          AS nombre_maquina,
    m.company_id                                    AS company_id,
    m.machine_rate_eur_hour                         AS rate_en_tabla_maestra,
    mrh.id                                          AS rate_history_id,
    mrh.rate_eur_hour                               AS rate_eur_hour_vigente,
    mrh.effective_from                              AS vigente_desde,
    mrh.changed_by                                  AS cambiado_por_id,
    mrh.change_reason                               AS motivo_cambio,
    s.first_name + N'' '' + s.last_name               AS nombre_responsable_cambio
FROM master.machines AS m
LEFT JOIN master.machine_rate_history AS mrh
    ON  mrh.machine_id   = m.id
    AND mrh.effective_to IS NULL
LEFT JOIN box00_adn.staff AS s
    ON s.id = mrh.changed_by;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[master].[v_machine_specs]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW master.v_machine_specs AS
SELECT
  m.id, m.asset_code, m.name, m.machine_category, m.manufacturer, m.model,
  m.rated_power_kw, m.max_spindle_rpm, m.status, m.is_active,
  (SELECT COUNT(*) FROM master.machine_field_values fv
   INNER JOIN master.machine_category_fields cf ON fv.field_id = cf.id
   WHERE fv.machine_id = m.id) as specs_count,
  (SELECT COUNT(*) FROM master.machine_category_fields cf
   WHERE cf.machine_category = m.machine_category AND cf.is_active = 1) as total_fields,
  CAST(
    CASE WHEN (SELECT COUNT(*) FROM master.machine_category_fields cf WHERE cf.machine_category = m.machine_category AND cf.is_active = 1) = 0 THEN 0
    ELSE (SELECT COUNT(*) FROM master.machine_field_values fv INNER JOIN master.machine_category_fields cf ON fv.field_id = cf.id WHERE fv.machine_id = m.id) * 100.0 /
         (SELECT COUNT(*) FROM master.machine_category_fields cf WHERE cf.machine_category = m.machine_category AND cf.is_active = 1)
    END AS DECIMAL(5,1)) as spec_completeness_pct
FROM master.machines m;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[master].[v_machine_status]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW master.v_machine_status AS
SELECT
    m.id, m.company_id,
    c.name AS company_name, m.department_id, dep.name AS department_name,
    m.asset_code, m.name, m.machine_category, m.manufacturer, m.model, m.serial_number,
    m.status, m.is_iot_connected,
    loc.name AS location_name, loc.location_type,
    wc.cell_name AS work_cell_name, wc.cell_code AS work_cell_code,
    m.num_axes, m.max_dim_x_mm, m.max_dim_y_mm, m.max_dim_z_mm,
    m.max_spindle_rpm, m.positioning_accuracy_mm, m.repeatability_mm,
    m.machine_rate_eur_hour, m.purchase_cost_eur, m.depreciation_years,
    m.residual_value_eur, m.insurance_value_eur, m.maintenance_budget_eur_year,
    CASE WHEN m.depreciation_years > 0
         THEN CAST((m.purchase_cost_eur - ISNULL(m.residual_value_eur, 0)) / m.depreciation_years AS DECIMAL(18,2))
         ELSE NULL END AS annual_depreciation_eur,
    m.total_hours_operated, m.maintenance_interval_hours,
    m.last_maintenance_date, m.next_maintenance_date,
    DATEDIFF(DAY, CAST(SYSDATETIME() AS DATE), m.next_maintenance_date) AS days_to_maintenance,
    CASE
        WHEN m.next_maintenance_date IS NULL THEN ''no_schedule''
        WHEN m.next_maintenance_date < CAST(SYSDATETIME() AS DATE) THEN ''overdue''
        WHEN DATEDIFF(DAY, CAST(SYSDATETIME() AS DATE), m.next_maintenance_date) <= 7 THEN ''due_soon''
        ELSE ''ok'' END AS maintenance_alert,
    m.mtbf_hours, m.mttr_hours,
    m.calibration_required, m.next_calibration_date, m.calibration_certificate_ref,
    DATEDIFF(DAY, CAST(SYSDATETIME() AS DATE), m.next_calibration_date) AS days_to_calibration,
    CASE
        WHEN m.calibration_required = 0 THEN ''not_required''
        WHEN m.next_calibration_date IS NULL THEN ''no_schedule''
        WHEN m.next_calibration_date < CAST(SYSDATETIME() AS DATE) THEN ''expired''
        WHEN DATEDIFF(DAY, CAST(SYSDATETIME() AS DATE), m.next_calibration_date) <= 30 THEN ''expiring_soon''
        ELSE ''ok'' END AS calibration_alert,
    m.target_oee_pct, m.target_availability_pct, m.target_performance_pct, m.target_quality_pct,
    m.rated_power_kw, m.avg_power_kw, m.energy_class,
    STUFF((SELECT N'', '' + pt.code FROM master.machine_phase_assignments mpa
           JOIN master.manufacturing_phase_types pt ON pt.id = mpa.phase_type_id
           WHERE mpa.machine_id = m.id AND mpa.is_active = 1
           ORDER BY pt.default_sequence FOR XML PATH(N''''), TYPE).value(N''.'', N''NVARCHAR(MAX)''), 1, 2, N'''') AS assigned_phases,
    ISNULL((SELECT SUM(ocp.total_cost_eur) FROM maintenance.of_component_phases ocp
            WHERE ocp.machine_id = m.id AND ocp.status = ''completed'' AND ocp.is_active = 1), 0) AS historical_cost_eur,
    (SELECT TOP 1 mml.maintenance_type + N'' - '' + mml.description
     FROM maintenance.machine_maintenance_log mml WHERE mml.machine_id = m.id AND mml.is_active = 1
     ORDER BY mml.intervention_date DESC) AS last_maintenance_desc,
    (SELECT TOP 1 mc.certificate_number + N'' ('' + ISNULL(mc.calibration_body, N'''') + N'')''
     FROM maintenance.machine_calibrations mc WHERE mc.machine_id = m.id AND mc.result = ''passed'' AND mc.is_active = 1
     ORDER BY mc.calibration_date DESC) AS last_calibration_cert,
    m.is_active, m.notes
FROM master.machines m
LEFT JOIN box00_adn.companies c ON c.id = m.company_id
LEFT JOIN box00_adn.departments dep ON dep.id = m.department_id
LEFT JOIN master.locations loc ON loc.id = m.location_id
LEFT JOIN maintenance.work_cells wc ON wc.id = m.work_cell_id
WHERE m.is_active = 1;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[master].[v_pending_master_requests]'))
EXEC dbo.sp_executesql @statement = N'
CREATE   VIEW master.v_pending_master_requests
AS
/*
  Vista operativa Zero-Typing: solicitudes de dato maestro pendientes.
  Incluye cÃ¡lculo de tiempo pendiente y brecha de SLA en tiempo real.
  Usa LEFT JOIN con notification_routes para incluir solicitudes sin ruta
  (caso WARN del sp_request_master_data).

  Usada por:
    - Dashboard del responsable de maestros
    - Job de escalado (sp_escalate_overdue_requests)
    - Alertas del backend Python

  ADR-004 DecisiÃ³n 21 â€” SLA < 15 min para bloqueos de operario
*/
SELECT
    mdr.request_id,
    mdr.master_table_name,
    mdr.requested_value,
    mdr.requested_context,
    mdr.requested_by,
    mdr.requested_at,
    mdr.status,
    mdr.blocked_operation_id,
    nr.responsible_role_code,
    nr.sla_minutes,
    nr.escalation_role_code,
    -- Minutos transcurridos desde la solicitud (calculado en tiempo real)
    DATEDIFF(MINUTE, mdr.requested_at, SYSUTCDATETIME()) AS minutes_pending,
    -- 1 si ha superado el SLA, 0 si aÃºn dentro del plazo
    -- NULL si no hay ruta configurada (no hay SLA de referencia)
    CASE
        WHEN nr.sla_minutes IS NULL THEN NULL
        WHEN DATEDIFF(MINUTE, mdr.requested_at, SYSUTCDATETIME()) > nr.sla_minutes THEN 1
        ELSE 0
    END AS sla_breached
FROM master.master_data_requests mdr
LEFT JOIN master.notification_routes nr
    ON  mdr.master_table_name = nr.master_table_name
    AND nr.is_active = 1
WHERE mdr.status IN (''pending'', ''escalated'');
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[master].[v_pgo_obsessions_by_pillar]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW master.v_pgo_obsessions_by_pillar AS
SELECT
  p.pillar_code, p.pillar_name, p.color_hex,
  o.expert_id, o.expert_role, o.tribunal, o.obsession, o.beneficiary
FROM master.pgo_expert_obsessions o
JOIN master.pgo_pillars p ON p.id = o.pillar_id
WHERE o.is_active = 1;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[master].[v_pgo_pulse]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW master.v_pgo_pulse AS
SELECT
  ''FINANCIAL_CONTROL'' as pillar,
  (SELECT COUNT(*) FROM maintenance.of_component_phases p
   WHERE p.estimated_cost_eur > 0 AND p.status = ''completed'' AND p.is_active = 1
   AND EXISTS (SELECT 1 FROM maintenance.v_phase_cost_summary v WHERE v.phase_id = p.id AND v.total_cost_eur > p.estimated_cost_eur * 1.15)
  ) as metric_count,
  CAST(NULL AS INT) as client_nps,
  CAST(NULL AS DECIMAL(3,1)) as client_avg_score,
  CAST(NULL AS DECIMAL(5,1)) as worker_pgo_avg,
  CAST(NULL AS INT) as worker_recognitions_30d
UNION ALL SELECT
  ''CLIENT_HAPPINESS'', NULL,
  (SELECT AVG(nps_score) FROM quality.customer_satisfaction WHERE survey_date >= DATEADD(YEAR, -1, GETDATE())),
  (SELECT AVG(overall_score) FROM quality.customer_satisfaction WHERE survey_date >= DATEADD(YEAR, -1, GETDATE())),
  NULL, NULL
UNION ALL SELECT
  ''WORKER_HAPPINESS'', NULL, NULL, NULL,
  CAST((SELECT ISNULL(AVG(CAST(pr.points AS DECIMAL)), 0) FROM rrhh.pgo_recognitions pr) AS DECIMAL(5,1)),
  (SELECT COUNT(*) FROM rrhh.pgo_recognitions WHERE created_at >= DATEADD(DAY, -30, SYSDATETIME()));
' 
GO

-- ##### FUNCIONES (3) — IF NOT EXISTS #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[fn_mdct_to_smart]') AND type in (N'FN', N'IF', N'TF', N'FS', N'FT'))
BEGIN
execute dbo.sp_executesql @statement = N'
CREATE FUNCTION master.fn_mdct_to_smart (
    @mdct_code NVARCHAR(50)
)
RETURNS NVARCHAR(20)
AS
/*
  Convierte un cÃ³digo MDCT contractual al Smart-Code interno correspondiente.
  Uso: SELECT master.fn_mdct_to_smart(''1100-0042-01-LOT001'')
  Devuelve NULL si el cÃ³digo MDCT no tiene traducciÃ³n registrada.
  Parte de reconciliaciÃ³n Smart-Code â†” MDCT (ADR-004 decisiÃ³n 15).
*/
BEGIN
    DECLARE @smart_code NVARCHAR(20);

    SELECT TOP 1 @smart_code = ct.smart_code
    FROM master.code_translations ct
    WHERE ct.mdct_code = @mdct_code;

    RETURN @smart_code;  -- NULL si no encuentra traducciÃ³n
END;
' 
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[fn_should_apply_quality_hold]') AND type in (N'FN', N'IF', N'TF', N'FS', N'FT'))
BEGIN
execute dbo.sp_executesql @statement = N'
CREATE FUNCTION master.fn_should_apply_quality_hold (
    @category_id UNIQUEIDENTIFIER,
    @sub_type     NVARCHAR(20)
)
RETURNS BIT
AS
/*
  Devuelve 1 (TRUE) si el Ã­tem debe iniciar en estado Quality_Hold.
  Decisiones 10 y 11 del ADR-004 formalizadas en lÃ³gica reutilizable.

  ParÃ¡metros:
    @category_id â€” item_category_id de master.item_categories
    @sub_type    â€” sub-tipo del Ã­tem (''directo'',''indirecto'',''calibre'',''medicion'',
                   o NULL para categorÃ­as sin sub-tipo)

  Uso en triggers y stored procedures de Sprint 1.2+
*/
BEGIN
    DECLARE @category_code NVARCHAR(20);

    -- Obtener cÃ³digo de categorÃ­a a partir del ID
    SELECT @category_code = code
    FROM master.item_categories
    WHERE item_category_id = @category_id;

    -- Si la categorÃ­a no existe, devolvemos 0 (no bloquear por error de parÃ¡metro)
    IF @category_code IS NULL
        RETURN 0;

    -- LÃ³gica de quality hold por categorÃ­a y sub-tipo
    RETURN CASE
        -- RECAMBIO: siempre Quality_Hold (decisiÃ³n 10)
        WHEN @category_code = ''RECAMBIO''
            THEN 1
        -- CONSUMIBLE DIRECTO: Quality_Hold (decisiÃ³n 11)
        WHEN @category_code = ''CONSUMIBLE'' AND @sub_type = ''directo''
            THEN 1
        -- HERRAMIENTA de mediciÃ³n: Quality_Hold (decisiÃ³n 11)
        WHEN @category_code = ''HERRAMIENTA''
            AND @sub_type IN (''calibre'', ''medicion'')
            THEN 1
        -- UTILLAJE_CONTROL: siempre Quality_Hold (decisiones 11 + MSA obligatorio)
        WHEN @category_code = ''UTILLAJE_CONTROL''
            THEN 1
        -- Resto de combinaciones: sin Quality_Hold
        ELSE 0
    END;
END;
' 
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[master].[fn_smart_to_mdct]') AND type in (N'FN', N'IF', N'TF', N'FS', N'FT'))
BEGIN
execute dbo.sp_executesql @statement = N'
CREATE FUNCTION master.fn_smart_to_mdct (
    @instance_id UNIQUEIDENTIFIER
)
RETURNS NVARCHAR(50)
AS
/*
  Convierte un instance_id al cÃ³digo MDCT contractual completo.
  Uso: SELECT master.fn_smart_to_mdct(''GUID-instancia'')
  Devuelve NULL si la instancia no tiene traducciÃ³n registrada.
  Parte de reconciliaciÃ³n Smart-Code â†” MDCT (ADR-004 decisiÃ³n 15).
*/
BEGIN
    DECLARE @mdct_code NVARCHAR(50);

    SELECT TOP 1 @mdct_code = ct.mdct_code
    FROM master.code_translations ct
    WHERE ct.instance_id = @instance_id;

    RETURN @mdct_code;  -- NULL si no encuentra traducciÃ³n
END;
' 
END

GO

-- ##### PROCEDIMIENTOS (6) — CREATE OR ALTER #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE OR ALTER PROCEDURE master.sp_check_master_exists
    @master_table_name  NVARCHAR(100),
    @lookup_column      NVARCHAR(100),
    @lookup_value       NVARCHAR(500),
    @exists             BIT OUTPUT
AS
/*
  Verifica si un valor existe en una columna de una tabla maestra.
  Usa SQL dinÃ¡mico seguro (sp_executesql con SELECT, parametrizado).
  NO usa sp_executesql con DDL (CREATE/ALTER/DROP) â€” lecciÃ³n V006 BLOQUE 9c.

  ParÃ¡metros:
    @master_table_name  Nombre cualificado de la tabla (ej: 'master.manufacturers')
    @lookup_column      Columna a verificar (ej: 'manufacturer_code')
    @lookup_value       Valor a buscar (ej: 'PAVER-MECAN-01')
    @exists             OUTPUT: 1 si existe, 0 si no existe

  Uso tÃ­pico en trigger:
    DECLARE @ok BIT;
    EXEC master.sp_check_master_exists
        'master.manufacturers', 'manufacturer_id', @manuf_id_text, @ok OUTPUT;
    IF @ok = 0 EXEC master.sp_request_master_data ...;

  ADR-004 DecisiÃ³n 20 â€” Zero-Typing: solo se admiten valores de tablas maestras
*/
BEGIN
    SET NOCOUNT ON;

    DECLARE @sql   NVARCHAR(MAX);
    DECLARE @count INT = 0;

    -- Construir SQL dinÃ¡mico parametrizado (seguro contra inyecciÃ³n)
    -- Solo SELECT â€” nunca DDL (norma post-V006)
    SET @sql = CONCAT(
        N'SELECT @cnt = COUNT(*) FROM ',
        @master_table_name,
        N' WHERE ',
        @lookup_column,
        N' = @val'
    );

    EXEC sp_executesql
        @sql,
        N'@val NVARCHAR(500), @cnt INT OUTPUT',
        @val = @lookup_value,
        @cnt = @count OUTPUT;

    SET @exists = CASE WHEN @count > 0 THEN 1 ELSE 0 END;
END;

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE OR ALTER PROCEDURE master.sp_escalate_overdue_requests
AS
/*
  Job nocturno Zero-Typing: escala solicitudes pendientes con SLA superado.
  Solo actÃºa sobre solicitudes en status='pending'.
  Las solicitudes 'escalated' ya han sido escaladas â€” no se re-escalan.

  Retorna:
    ResultSet con columna solicitudes_escaladas (INT)

  DiseÃ±ado para ejecutarse desde SQL Server Agent (job diario o cada N horas).
  El backend Python tambiÃ©n puede invocarlo directamente.

  ADR-004 DecisiÃ³n 21 â€” escalado automÃ¡tico al superior si responsable no actÃºa
*/
BEGIN
    SET NOCOUNT ON;

    DECLARE @escaladas INT;

    -- Marcar como 'escalated' todas las pendientes con SLA superado
    UPDATE mdr
    SET mdr.status = 'escalated'
    FROM master.master_data_requests mdr
    JOIN master.notification_routes nr
        ON  mdr.master_table_name = nr.master_table_name
        AND nr.is_active = 1
    WHERE mdr.status = 'pending'
      AND DATEDIFF(MINUTE, mdr.requested_at, SYSUTCDATETIME()) > nr.sla_minutes;

    SET @escaladas = @@ROWCOUNT;

    PRINT CONCAT(
        '[ZeroTyping] sp_escalate_overdue_requests completado | ',
        CAST(@escaladas AS NVARCHAR(10)),
        ' solicitudes marcadas como escalated.'
    );

    -- Retornar conteo para monitorizaciÃ³n del job
    SELECT @escaladas AS solicitudes_escaladas;
END;

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE OR ALTER PROCEDURE master.sp_mark_expired_consumables
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @ahora         DATETIME2 = SYSUTCDATETIME();
    DECLARE @hoy           DATE      = CAST(@ahora AS DATE);
    DECLARE @por_fecha     INT       = 0;
    DECLARE @por_apertura  INT       = 0;

    -- Caso 1: caducados por fecha de caducidad del fabricante
    UPDATE master.consumable_batches
    SET
        lifecycle_status = 'caducado',
        exhausted_at     = @ahora
    WHERE expires_at IS NOT NULL
      AND CAST(expires_at AS DATE) <= @hoy
      AND lifecycle_status NOT IN ('agotado', 'caducado');

    SET @por_fecha = @@ROWCOUNT;

    -- Caso 2: caducados por shelf_life tras apertura (opened_at + shelf_life_after_open_days)
    UPDATE master.consumable_batches
    SET
        lifecycle_status = 'caducado',
        exhausted_at     = @ahora
    WHERE opened_at IS NOT NULL
      AND shelf_life_after_open_days IS NOT NULL
      AND DATEDIFF(DAY, opened_at, @ahora) > shelf_life_after_open_days
      AND lifecycle_status NOT IN ('agotado', 'caducado');

    SET @por_apertura = @@ROWCOUNT;

    PRINT CONCAT('[sp_mark_expired_consumables] Caducados por fecha fabricante: ', @por_fecha);
    PRINT CONCAT('[sp_mark_expired_consumables] Caducados por shelf_life apertura: ', @por_apertura);

    -- Devolver totales para monitorizaciÃ³n SQL Agent
    SELECT
        @por_fecha    AS caducados_por_fecha_fabricante,
        @por_apertura AS caducados_por_shelf_life_apertura,
        (@por_fecha + @por_apertura) AS total_caducados;
END;

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

-- =============================================================================
-- BLOQUE 3: SP master.sp_mark_overdue_loans (job nocturno)
-- ADR-004 (listado SPs comprometidos): sp_mark_overdue_loans
-- DecisiÃ³n 18: marca automÃ¡ticamente 'overdue' los prÃ©stamos cuya fecha
-- lÃ­mite de devoluciÃ³n ha vencido y aÃºn no han sido devueltos/consumidos.
-- Ejecutar vÃ­a SQL Server Agent, job nocturno (ej: 00:05 UTC).
-- =============================================================================
CREATE OR ALTER PROCEDURE master.sp_mark_overdue_loans
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @filas_afectadas INT;

    -- Marcar como 'overdue' todos los prÃ©stamos cuya fecha lÃ­mite ha pasado
    -- y que aÃºn estÃ¡n en estado activo (approved / in_transit / received)
    -- y que no tienen devoluciÃ³n ni consumo registrado
    UPDATE master.inter_company_loans
    SET loan_status = 'overdue'
    WHERE expected_return_date < CAST(SYSUTCDATETIME() AS DATE)
      AND loan_status IN ('approved', 'in_transit', 'received')
      AND returned_at IS NULL
      AND consumed_at IS NULL;

    SET @filas_afectadas = @@ROWCOUNT;

    PRINT CONCAT('[sp_mark_overdue_loans] ', @filas_afectadas, ' prÃ©stamos marcados overdue.');

    -- Devolver el conteo para monitorizaciÃ³n (SQL Agent puede leerlo en output)
    SELECT @filas_afectadas AS prestamos_marcados_overdue;
END;

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE OR ALTER PROCEDURE master.sp_request_master_data
    @master_table_name   NVARCHAR(100),
    @requested_value     NVARCHAR(500),
    @requested_context   NVARCHAR(MAX),
    @requested_by        UNIQUEIDENTIFIER,
    @blocked_operation_id UNIQUEIDENTIFIER = NULL
AS
/*
  SP canÃ³nico Zero-Typing: crea solicitud de dato maestro faltante.
  Invocado por triggers (tr_block_if_master_missing) o por el backend Python
  cuando detecta que un valor no existe en la tabla maestra correspondiente.

  ParÃ¡metros:
    @master_table_name    Nombre cualificado de la tabla maestra (ej: 'master.manufacturers')
    @requested_value      Valor que el operario intentÃ³ usar (texto libre bloqueado)
    @requested_context    JSON con contexto completo de la operaciÃ³n bloqueada
    @requested_by         GUID del operario o proceso que disparÃ³ la solicitud
    @blocked_operation_id GUID de la operaciÃ³n bloqueada (NULL si no aplica)

  Retorna:
    ResultSet con columna request_id (UNIQUEIDENTIFIER)

  ADR-004 DecisiÃ³n 20+21 â€” Zero-Typing constitucional + bloqueo + escalado
*/
BEGIN
    SET NOCOUNT ON;

    DECLARE @request_id      UNIQUEIDENTIFIER = NEWID();
    DECLARE @assigned_role   NVARCHAR(50);
    DECLARE @sla_minutes     INT;

    -- ------------------------------------------------------------------
    -- PASO 1: Crear registro de solicitud en estado 'pending'
    -- ------------------------------------------------------------------
    INSERT INTO master.master_data_requests (
        request_id,
        master_table_name,
        requested_value,
        requested_context,
        requested_by,
        requested_at,
        status,
        blocked_operation_id
    )
    VALUES (
        @request_id,
        @master_table_name,
        @requested_value,
        @requested_context,
        @requested_by,
        SYSUTCDATETIME(),
        'pending',
        @blocked_operation_id
    );

    -- ------------------------------------------------------------------
    -- PASO 2: Buscar ruta de notificaciÃ³n activa para la tabla maestra
    -- Coge la primera ruta activa (TOP 1) configurada en V001 SEED o V007 SEED
    -- ------------------------------------------------------------------
    SELECT TOP 1
        @assigned_role = nr.responsible_role_code,
        @sla_minutes   = nr.sla_minutes
    FROM master.notification_routes nr
    WHERE nr.master_table_name = @master_table_name
      AND nr.is_active = 1
    ORDER BY nr.sla_minutes ASC;   -- priorizar ruta con SLA mÃ¡s corto si hay varias

    -- ------------------------------------------------------------------
    -- PASO 3: Log de notificaciÃ³n
    -- El backend Python leerÃ¡ master_data_requests con status='pending'
    -- y enviarÃ¡ la notificaciÃ³n real por los canales configurados.
    -- Este PRINT sirve de traza en SSMS y en logs de migraciÃ³n.
    -- ------------------------------------------------------------------
    IF @assigned_role IS NOT NULL
    BEGIN
        PRINT CONCAT(
            '[ZeroTyping] Solicitud ', CAST(@request_id AS NVARCHAR(36)),
            ' | tabla: ', @master_table_name,
            ' | valor: ', ISNULL(@requested_value, 'N/A'),
            ' | notificada a rol: ', @assigned_role,
            ' | SLA: ', CAST(@sla_minutes AS NVARCHAR(10)), ' min'
        );
    END
    ELSE
    BEGIN
        PRINT CONCAT(
            '[ZeroTyping WARN] Solicitud ', CAST(@request_id AS NVARCHAR(36)),
            ' creada sin asignar â€” no hay ruta activa para tabla: ', @master_table_name,
            '. Configurar en master.notification_routes.'
        );
    END

    -- ------------------------------------------------------------------
    -- PASO 4: Devolver request_id para que el caller pueda referenciarlo
    -- (triggers, backend Python, workflows de escalado)
    -- ------------------------------------------------------------------
    SELECT @request_id AS request_id;
END;

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE OR ALTER PROCEDURE master.sp_resolve_master_data_request
    @request_id                   UNIQUEIDENTIFIER,
    @resolved_by                  UNIQUEIDENTIFIER,
    @resolution_master_record_id  UNIQUEIDENTIFIER = NULL,
    @status                       NVARCHAR(20)      = 'resolved'
AS
/*
  Resuelve o rechaza una solicitud de dato maestro pendiente.
  Solo actÃºa sobre solicitudes en estado 'pending' o 'escalated'.

  ParÃ¡metros:
    @request_id                   GUID de la solicitud a resolver
    @resolved_by                  GUID del responsable que resuelve
    @resolution_master_record_id  GUID del nuevo registro maestro creado (NULL si rejected)
    @status                       'resolved' | 'rejected' (default 'resolved')

  ADR-004 DecisiÃ³n 21 â€” flujo completo bloqueo â†’ resoluciÃ³n â†’ reanudaciÃ³n
*/
BEGIN
    SET NOCOUNT ON;

    -- Validar que el status de resoluciÃ³n es vÃ¡lido
    IF @status NOT IN ('resolved', 'rejected')
    BEGIN
        RAISERROR(N'[ZeroTyping] Status invalido. Los valores permitidos son: resolved, rejected', 16, 1);
        RETURN;
    END

    UPDATE master.master_data_requests
    SET
        status                      = @status,
        resolved_at                 = SYSUTCDATETIME(),
        resolved_by                 = @resolved_by,
        resolution_master_record_id = @resolution_master_record_id,
        -- Solo registrar reanudaciÃ³n si se resuelve (no si se rechaza)
        blocked_operation_resumed_at = CASE
                                           WHEN @status = 'resolved'
                                           THEN SYSUTCDATETIME()
                                           ELSE NULL
                                       END
    WHERE request_id = @request_id
      AND status IN ('pending', 'escalated');    -- solo si aÃºn estÃ¡ activa

    IF @@ROWCOUNT = 0
    BEGIN
        RAISERROR(N'[ZeroTyping] Request no encontrada o ya resuelta. Verificar request_id y status actual.', 16, 1);
        RETURN;
    END

    PRINT CONCAT(
        '[ZeroTyping] Solicitud ', CAST(@request_id AS NVARCHAR(36)),
        ' resuelta como: ', @status,
        ' | por: ', CAST(@resolved_by AS NVARCHAR(36)),
        ' | registro maestro creado: ',
            ISNULL(CAST(@resolution_master_record_id AS NVARCHAR(36)), 'N/A (rechazada)')
    );
END;

GO

-- ##### POLITICAS RLS (IF NOT EXISTS + EXEC) #####
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_csr_requirements')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_csr_requirements] 
ADD FILTER PREDICATE [dbo].[fn_rls_company_and_demo]([company_id],[is_demo_data]) ON [master].[csr_requirements],
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [master].[csr_requirements]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_master_asset_lifecycle')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_master_asset_lifecycle] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [master].[asset_lifecycle]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_master_consumable_batches')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_master_consumable_batches] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [master].[consumable_batches],
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [master].[consumable_batches] AFTER INSERT,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [master].[consumable_batches] AFTER UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [master].[consumable_batches] BEFORE UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [master].[consumable_batches] BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_master_departments')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_master_departments] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [master].[departments]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_master_locations')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_master_locations] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [master].[locations]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_master_machine_energy_meters')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_master_machine_energy_meters] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [master].[machine_energy_meters]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_master_machines')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_master_machines] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [master].[machines]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_master_manufacturers')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_master_manufacturers] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [master].[manufacturers],
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [master].[manufacturers] AFTER INSERT,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [master].[manufacturers] AFTER UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [master].[manufacturers] BEFORE UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [master].[manufacturers] BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_master_minimum_stock_levels')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_master_minimum_stock_levels] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [master].[minimum_stock_levels],
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [master].[minimum_stock_levels] AFTER INSERT,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [master].[minimum_stock_levels] AFTER UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [master].[minimum_stock_levels] BEFORE UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [master].[minimum_stock_levels] BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_master_mtm_standard_times')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_master_mtm_standard_times] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [master].[mtm_standard_times]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_master_press_adjustments')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_master_press_adjustments] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [master].[press_adjustments]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_master_press_setup_profiles')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_master_press_setup_profiles] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [master].[press_setup_profiles]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_master_tools_inventory')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_master_tools_inventory] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [master].[tools_inventory],
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [master].[tools_inventory] AFTER INSERT,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [master].[tools_inventory] AFTER UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [master].[tools_inventory] BEFORE UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [master].[tools_inventory] BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_demo_master_zt_ai_action_proposals_proposal_type')
EXEC('CREATE SECURITY POLICY [master].[sp_demo_master_zt_ai_action_proposals_proposal_type] 
ADD FILTER PREDICATE [dbo].[fn_demo_filter]([is_demo_data]) ON [master].[zt_ai_action_proposals_proposal_type]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_demo_master_zt_ai_decision_rationales_decision_type')
EXEC('CREATE SECURITY POLICY [master].[sp_demo_master_zt_ai_decision_rationales_decision_type] 
ADD FILTER PREDICATE [dbo].[fn_demo_filter]([is_demo_data]) ON [master].[zt_ai_decision_rationales_decision_type]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_demo_master_zt_ai_predictive_models_model_type')
EXEC('CREATE SECURITY POLICY [master].[sp_demo_master_zt_ai_predictive_models_model_type] 
ADD FILTER PREDICATE [dbo].[fn_demo_filter]([is_demo_data]) ON [master].[zt_ai_predictive_models_model_type]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_demo_master_zt_commercial_client_claims_defect_type')
EXEC('CREATE SECURITY POLICY [master].[sp_demo_master_zt_commercial_client_claims_defect_type] 
ADD FILTER PREDICATE [dbo].[fn_demo_filter]([is_demo_data]) ON [master].[zt_commercial_client_claims_defect_type]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_demo_master_zt_compliance_material_batches_material_type')
EXEC('CREATE SECURITY POLICY [master].[sp_demo_master_zt_compliance_material_batches_material_type] 
ADD FILTER PREDICATE [dbo].[fn_demo_filter]([is_demo_data]) ON [master].[zt_compliance_material_batches_material_type]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_demo_master_zt_compliance_rls_policies_enforcement_type')
EXEC('CREATE SECURITY POLICY [master].[sp_demo_master_zt_compliance_rls_policies_enforcement_type] 
ADD FILTER PREDICATE [dbo].[fn_demo_filter]([is_demo_data]) ON [master].[zt_compliance_rls_policies_enforcement_type]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_demo_master_zt_compliance_supplier_certs_3_1_cert_type')
EXEC('CREATE SECURITY POLICY [master].[sp_demo_master_zt_compliance_supplier_certs_3_1_cert_type] 
ADD FILTER PREDICATE [dbo].[fn_demo_filter]([is_demo_data]) ON [master].[zt_compliance_supplier_certs_3_1_cert_type]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_demo_master_zt_dms_format_registry_mime_type')
EXEC('CREATE SECURITY POLICY [master].[sp_demo_master_zt_dms_format_registry_mime_type] 
ADD FILTER PREDICATE [dbo].[fn_demo_filter]([is_demo_data]) ON [master].[zt_dms_format_registry_mime_type]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_demo_master_zt_dome_core_quorum_requests_operation_type')
EXEC('CREATE SECURITY POLICY [master].[sp_demo_master_zt_dome_core_quorum_requests_operation_type] 
ADD FILTER PREDICATE [dbo].[fn_demo_filter]([is_demo_data]) ON [master].[zt_dome_core_quorum_requests_operation_type]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_demo_master_zt_dome_core_survival_journal_operation_type')
EXEC('CREATE SECURITY POLICY [master].[sp_demo_master_zt_dome_core_survival_journal_operation_type] 
ADD FILTER PREDICATE [dbo].[fn_demo_filter]([is_demo_data]) ON [master].[zt_dome_core_survival_journal_operation_type]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_demo_master_zt_dome_iam_cache_strategy_metadata_data_type')
EXEC('CREATE SECURITY POLICY [master].[sp_demo_master_zt_dome_iam_cache_strategy_metadata_data_type] 
ADD FILTER PREDICATE [dbo].[fn_demo_filter]([is_demo_data]) ON [master].[zt_dome_iam_cache_strategy_metadata_data_type]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_demo_master_zt_dome_iam_permissions_resource_type')
EXEC('CREATE SECURITY POLICY [master].[sp_demo_master_zt_dome_iam_permissions_resource_type] 
ADD FILTER PREDICATE [dbo].[fn_demo_filter]([is_demo_data]) ON [master].[zt_dome_iam_permissions_resource_type]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_demo_master_zt_dome_monitoring_monitoring_alerts_alert_type')
EXEC('CREATE SECURITY POLICY [master].[sp_demo_master_zt_dome_monitoring_monitoring_alerts_alert_type] 
ADD FILTER PREDICATE [dbo].[fn_demo_filter]([is_demo_data]) ON [master].[zt_dome_monitoring_monitoring_alerts_alert_type]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_demo_master_zt_dome_sec_aegis_alerts_alert_type')
EXEC('CREATE SECURITY POLICY [master].[sp_demo_master_zt_dome_sec_aegis_alerts_alert_type] 
ADD FILTER PREDICATE [dbo].[fn_demo_filter]([is_demo_data]) ON [master].[zt_dome_sec_aegis_alerts_alert_type]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_demo_master_zt_dome_sec_permission_changes_change_type')
EXEC('CREATE SECURITY POLICY [master].[sp_demo_master_zt_dome_sec_permission_changes_change_type] 
ADD FILTER PREDICATE [dbo].[fn_demo_filter]([is_demo_data]) ON [master].[zt_dome_sec_permission_changes_change_type]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_demo_master_zt_dome_sec_vulnerability_scans_scan_type')
EXEC('CREATE SECURITY POLICY [master].[sp_demo_master_zt_dome_sec_vulnerability_scans_scan_type] 
ADD FILTER PREDICATE [dbo].[fn_demo_filter]([is_demo_data]) ON [master].[zt_dome_sec_vulnerability_scans_scan_type]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_demo_master_zt_engineering_feasibility_studies_required_press_type')
EXEC('CREATE SECURITY POLICY [master].[sp_demo_master_zt_engineering_feasibility_studies_required_press_type] 
ADD FILTER PREDICATE [dbo].[fn_demo_filter]([is_demo_data]) ON [master].[zt_engineering_feasibility_studies_required_press_type]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_demo_master_zt_engineering_press_setup_recipes_lubrication_type')
EXEC('CREATE SECURITY POLICY [master].[sp_demo_master_zt_engineering_press_setup_recipes_lubrication_type] 
ADD FILTER PREDICATE [dbo].[fn_demo_filter]([is_demo_data]) ON [master].[zt_engineering_press_setup_recipes_lubrication_type]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_demo_master_zt_engineering_wear_model_params_material_type')
EXEC('CREATE SECURITY POLICY [master].[sp_demo_master_zt_engineering_wear_model_params_material_type] 
ADD FILTER PREDICATE [dbo].[fn_demo_filter]([is_demo_data]) ON [master].[zt_engineering_wear_model_params_material_type]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_demo_master_zt_maintenance_calibration_instruments_instrument_type')
EXEC('CREATE SECURITY POLICY [master].[sp_demo_master_zt_maintenance_calibration_instruments_instrument_type] 
ADD FILTER PREDICATE [dbo].[fn_demo_filter]([is_demo_data]) ON [master].[zt_maintenance_calibration_instruments_instrument_type]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_demo_master_zt_maintenance_wo_escalation_rules_event_type')
EXEC('CREATE SECURITY POLICY [master].[sp_demo_master_zt_maintenance_wo_escalation_rules_event_type] 
ADD FILTER PREDICATE [dbo].[fn_demo_filter]([is_demo_data]) ON [master].[zt_maintenance_wo_escalation_rules_event_type]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_demo_master_zt_maintenance_work_order_operations_operation_name')
EXEC('CREATE SECURITY POLICY [master].[sp_demo_master_zt_maintenance_work_order_operations_operation_name] 
ADD FILTER PREDICATE [dbo].[fn_demo_filter]([is_demo_data]) ON [master].[zt_maintenance_work_order_operations_operation_name]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_demo_master_zt_master_coatings_coating_type')
EXEC('CREATE SECURITY POLICY [master].[sp_demo_master_zt_master_coatings_coating_type] 
ADD FILTER PREDICATE [dbo].[fn_demo_filter]([is_demo_data]) ON [master].[zt_master_coatings_coating_type]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_demo_master_zt_master_departments_department_type')
EXEC('CREATE SECURITY POLICY [master].[sp_demo_master_zt_master_departments_department_type] 
ADD FILTER PREDICATE [dbo].[fn_demo_filter]([is_demo_data]) ON [master].[zt_master_departments_department_type]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_demo_master_zt_nexus_digital_thread_links_link_type')
EXEC('CREATE SECURITY POLICY [master].[sp_demo_master_zt_nexus_digital_thread_links_link_type] 
ADD FILTER PREDICATE [dbo].[fn_demo_filter]([is_demo_data]) ON [master].[zt_nexus_digital_thread_links_link_type]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_demo_master_zt_nexus_event_bus_event_type')
EXEC('CREATE SECURITY POLICY [master].[sp_demo_master_zt_nexus_event_bus_event_type] 
ADD FILTER PREDICATE [dbo].[fn_demo_filter]([is_demo_data]) ON [master].[zt_nexus_event_bus_event_type]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_demo_master_zt_nexus_i18n_overrides_entity_type')
EXEC('CREATE SECURITY POLICY [master].[sp_demo_master_zt_nexus_i18n_overrides_entity_type] 
ADD FILTER PREDICATE [dbo].[fn_demo_filter]([is_demo_data]) ON [master].[zt_nexus_i18n_overrides_entity_type]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_demo_master_zt_nexus_inbox_entity_type')
EXEC('CREATE SECURITY POLICY [master].[sp_demo_master_zt_nexus_inbox_entity_type] 
ADD FILTER PREDICATE [dbo].[fn_demo_filter]([is_demo_data]) ON [master].[zt_nexus_inbox_entity_type]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_demo_master_zt_nexus_workflow_templates_entity_type')
EXEC('CREATE SECURITY POLICY [master].[sp_demo_master_zt_nexus_workflow_templates_entity_type] 
ADD FILTER PREDICATE [dbo].[fn_demo_filter]([is_demo_data]) ON [master].[zt_nexus_workflow_templates_entity_type]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_demo_master_zt_quality_amfe_lines_potential_failure_mode')
EXEC('CREATE SECURITY POLICY [master].[sp_demo_master_zt_quality_amfe_lines_potential_failure_mode] 
ADD FILTER PREDICATE [dbo].[fn_demo_filter]([is_demo_data]) ON [master].[zt_quality_amfe_lines_potential_failure_mode]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_demo_master_zt_quality_control_plan_characteristics_gauge_type')
EXEC('CREATE SECURITY POLICY [master].[sp_demo_master_zt_quality_control_plan_characteristics_gauge_type] 
ADD FILTER PREDICATE [dbo].[fn_demo_filter]([is_demo_data]) ON [master].[zt_quality_control_plan_characteristics_gauge_type]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_demo_master_zt_quality_fmea_items_failure_mode')
EXEC('CREATE SECURITY POLICY [master].[sp_demo_master_zt_quality_fmea_items_failure_mode] 
ADD FILTER PREDICATE [dbo].[fn_demo_filter]([is_demo_data]) ON [master].[zt_quality_fmea_items_failure_mode]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_demo_master_zt_quality_homologation_checklists_checklist_type')
EXEC('CREATE SECURITY POLICY [master].[sp_demo_master_zt_quality_homologation_checklists_checklist_type] 
ADD FILTER PREDICATE [dbo].[fn_demo_filter]([is_demo_data]) ON [master].[zt_quality_homologation_checklists_checklist_type]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_demo_master_zt_quality_incoming_inspections_material_type')
EXEC('CREATE SECURITY POLICY [master].[sp_demo_master_zt_quality_incoming_inspections_material_type] 
ADD FILTER PREDICATE [dbo].[fn_demo_filter]([is_demo_data]) ON [master].[zt_quality_incoming_inspections_material_type]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_demo_master_zt_rdi_stamping_trials_lubricant_type')
EXEC('CREATE SECURITY POLICY [master].[sp_demo_master_zt_rdi_stamping_trials_lubricant_type] 
ADD FILTER PREDICATE [dbo].[fn_demo_filter]([is_demo_data]) ON [master].[zt_rdi_stamping_trials_lubricant_type]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_demo_master_zt_sustainability_energy_readings_energy_source')
EXEC('CREATE SECURITY POLICY [master].[sp_demo_master_zt_sustainability_energy_readings_energy_source] 
ADD FILTER PREDICATE [dbo].[fn_demo_filter]([is_demo_data]) ON [master].[zt_sustainability_energy_readings_energy_source]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_demo_master_zt_ui_ai_widget_contexts_data_source')
EXEC('CREATE SECURITY POLICY [master].[sp_demo_master_zt_ui_ai_widget_contexts_data_source] 
ADD FILTER PREDICATE [dbo].[fn_demo_filter]([is_demo_data]) ON [master].[zt_ui_ai_widget_contexts_data_source]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
