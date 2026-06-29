/* ============================================================================
   MODULO: production  —  archivo canonico (enjambre mitocondrial: 1 .sql por modulo)
   Generado FIELMENTE desde [PaverBD_STAGING] (la BD es la fuente de verdad) via SMO + RLS.
   Idempotente: tablas/vistas/funcs/triggers IF NOT EXISTS; procs CREATE OR ALTER;
   RLS IF NOT EXISTS + EXEC. APLICAR: sqlcmd -S localhost -E -d [PaverBD_STAGING] -I -f 65001 -b -i <archivo>
   Tras re-aplicar: re-baselinear dome_sentry de los procs cambiados.
   Inventario: 27 tablas, 16 vistas, 0 funcs, 15 procs, 22 RLS.
   Dependencias cruzadas (otros modulos) NO se crean aqui. Histórico = migration_history.
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO
-- ##### TABLAS (27) — IF NOT EXISTS + DRI/indices/triggers #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[auto_header_config]') AND type in (N'U'))
BEGIN
CREATE TABLE [production].[auto_header_config](
	[id] [uniqueidentifier] NOT NULL,
	[department_id] [uniqueidentifier] NOT NULL,
	[entity_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[field_name] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[source_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[source_entity] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[source_field] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[default_value] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[is_readonly] [bit] NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_auto_header] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[auto_header_config]') AND name = N'idx_FK_ah_dept')
CREATE NONCLUSTERED INDEX [idx_FK_ah_dept] ON [production].[auto_header_config]
(
	[department_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[auto_header_config]') AND name = N'IX_auto_header_config_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_auto_header_config_company_id_fk] ON [production].[auto_header_config]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__auto_header___id__6A07746E]') AND type = 'D')
BEGIN
ALTER TABLE [production].[auto_header_config] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__auto_head__is_re__6AFB98A7]') AND type = 'D')
BEGIN
ALTER TABLE [production].[auto_header_config] ADD  DEFAULT ((1)) FOR [is_readonly]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__auto_head__is_ac__6BEFBCE0]') AND type = 'D')
BEGIN
ALTER TABLE [production].[auto_header_config] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__auto_head__creat__6F4C17CF]') AND type = 'D')
BEGIN
ALTER TABLE [production].[auto_header_config] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__auto_head__modif__38FC8AC4]') AND type = 'D')
BEGIN
ALTER TABLE [production].[auto_header_config] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__auto_head__is_de__47CB63B6]') AND type = 'D')
BEGIN
ALTER TABLE [production].[auto_header_config] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_ah_dept]') AND parent_object_id = OBJECT_ID(N'[production].[auto_header_config]'))
ALTER TABLE [production].[auto_header_config]  WITH CHECK ADD  CONSTRAINT [fk_ah_dept] FOREIGN KEY([department_id])
REFERENCES [box00_adn].[departments] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_ah_dept]') AND parent_object_id = OBJECT_ID(N'[production].[auto_header_config]'))
ALTER TABLE [production].[auto_header_config] CHECK CONSTRAINT [fk_ah_dept]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_auto_header_config_company_id]') AND parent_object_id = OBJECT_ID(N'[production].[auto_header_config]'))
ALTER TABLE [production].[auto_header_config]  WITH CHECK ADD  CONSTRAINT [FK_auto_header_config_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_auto_header_config_company_id]') AND parent_object_id = OBJECT_ID(N'[production].[auto_header_config]'))
ALTER TABLE [production].[auto_header_config] CHECK CONSTRAINT [FK_auto_header_config_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[ck_ah_source]') AND parent_object_id = OBJECT_ID(N'[production].[auto_header_config]'))
ALTER TABLE [production].[auto_header_config]  WITH CHECK ADD  CONSTRAINT [ck_ah_source] CHECK  (([source_type]='planning' OR [source_type]='bom' OR [source_type]='previous_session' OR [source_type]='default' OR [source_type]='calculation' OR [source_type]='template' OR [source_type]='context'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[ck_ah_source]') AND parent_object_id = OBJECT_ID(N'[production].[auto_header_config]'))
ALTER TABLE [production].[auto_header_config] CHECK CONSTRAINT [ck_ah_source]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[tr_auto_header_config_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [production].[tr_auto_header_config_audit] ON [production].[auto_header_config]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''auto_header_config'', @id, @op, SYSTEM_USER, N''production'')
        END' 
GO
ALTER TABLE [production].[auto_header_config] ENABLE TRIGGER [tr_auto_header_config_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[TR_auto_header_config_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [production].[TR_auto_header_config_modified_at] ON [production].[auto_header_config] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [production].[auto_header_config] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [production].[auto_header_config] ENABLE TRIGGER [TR_auto_header_config_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[trg_audit_production_auto_header_config]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_production_auto_header_config] ON [production].[auto_header_config]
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
                    ''production.auto_header_config'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [production].[auto_header_config] ENABLE TRIGGER [trg_audit_production_auto_header_config]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[checkout_reason_codes]') AND type in (N'U'))
BEGIN
CREATE TABLE [production].[checkout_reason_codes](
	[id] [uniqueidentifier] NOT NULL,
	[code] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[label] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[category] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_anomaly] [bit] NOT NULL,
	[requires_root_cause] [bit] NOT NULL,
	[generates_predictive_signal] [bit] NOT NULL,
	[severity] [int] NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[updated_at] [datetime2](7) NOT NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [PK_checkout_reason_codes] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_crc_code] UNIQUE NONCLUSTERED 
(
	[code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[checkout_reason_codes]') AND name = N'IX_crc_category_active')
CREATE NONCLUSTERED INDEX [IX_crc_category_active] ON [production].[checkout_reason_codes]
(
	[category] ASC,
	[is_active] ASC
)
INCLUDE([code],[label],[severity],[is_anomaly]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__checkout_rea__id__366A36DC]') AND type = 'D')
BEGIN
ALTER TABLE [production].[checkout_reason_codes] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF_crc_is_anomaly]') AND type = 'D')
BEGIN
ALTER TABLE [production].[checkout_reason_codes] ADD  CONSTRAINT [DF_crc_is_anomaly]  DEFAULT ((0)) FOR [is_anomaly]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF_crc_requires_root_cause]') AND type = 'D')
BEGIN
ALTER TABLE [production].[checkout_reason_codes] ADD  CONSTRAINT [DF_crc_requires_root_cause]  DEFAULT ((0)) FOR [requires_root_cause]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF_crc_gen_predictive]') AND type = 'D')
BEGIN
ALTER TABLE [production].[checkout_reason_codes] ADD  CONSTRAINT [DF_crc_gen_predictive]  DEFAULT ((0)) FOR [generates_predictive_signal]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF_crc_severity]') AND type = 'D')
BEGIN
ALTER TABLE [production].[checkout_reason_codes] ADD  CONSTRAINT [DF_crc_severity]  DEFAULT ((1)) FOR [severity]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF_crc_is_active]') AND type = 'D')
BEGIN
ALTER TABLE [production].[checkout_reason_codes] ADD  CONSTRAINT [DF_crc_is_active]  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF_crc_created_at]') AND type = 'D')
BEGIN
ALTER TABLE [production].[checkout_reason_codes] ADD  CONSTRAINT [DF_crc_created_at]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF_crc_updated_at]') AND type = 'D')
BEGIN
ALTER TABLE [production].[checkout_reason_codes] ADD  CONSTRAINT [DF_crc_updated_at]  DEFAULT (sysutcdatetime()) FOR [updated_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__checkout___is_de__48BF87EF]') AND type = 'D')
BEGIN
ALTER TABLE [production].[checkout_reason_codes] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_crc_category]') AND parent_object_id = OBJECT_ID(N'[production].[checkout_reason_codes]'))
ALTER TABLE [production].[checkout_reason_codes]  WITH CHECK ADD  CONSTRAINT [CK_crc_category] CHECK  (([category]=N'other' OR [category]=N'it' OR [category]=N'safety' OR [category]=N'quality' OR [category]=N'material' OR [category]=N'tooling' OR [category]=N'machine' OR [category]=N'planned' OR [category]=N'normal'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_crc_category]') AND parent_object_id = OBJECT_ID(N'[production].[checkout_reason_codes]'))
ALTER TABLE [production].[checkout_reason_codes] CHECK CONSTRAINT [CK_crc_category]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_crc_severity]') AND parent_object_id = OBJECT_ID(N'[production].[checkout_reason_codes]'))
ALTER TABLE [production].[checkout_reason_codes]  WITH CHECK ADD  CONSTRAINT [CK_crc_severity] CHECK  (([severity]>=(1) AND [severity]<=(5)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_crc_severity]') AND parent_object_id = OBJECT_ID(N'[production].[checkout_reason_codes]'))
ALTER TABLE [production].[checkout_reason_codes] CHECK CONSTRAINT [CK_crc_severity]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[demand_forecasts]') AND type in (N'U'))
BEGIN
CREATE TABLE [production].[demand_forecasts](
	[id] [uniqueidentifier] NOT NULL,
	[product_id] [uniqueidentifier] NOT NULL,
	[customer_id] [uniqueidentifier] NULL,
	[forecast_period_start] [date] NOT NULL,
	[forecast_period_end] [date] NOT NULL,
	[quantity_forecast] [decimal](12, 0) NOT NULL,
	[quantity_confirmed] [decimal](12, 0) NOT NULL,
	[confidence_pct] [decimal](5, 2) NULL,
	[source] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[forecast_version] [int] NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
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
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[demand_forecasts]') AND name = N'idx_FK_demand_forecasts_created_by')
CREATE NONCLUSTERED INDEX [idx_FK_demand_forecasts_created_by] ON [production].[demand_forecasts]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[demand_forecasts]') AND name = N'idx_FK_production_demand_forecasts_company')
CREATE NONCLUSTERED INDEX [idx_FK_production_demand_forecasts_company] ON [production].[demand_forecasts]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[demand_forecasts]') AND name = N'IX_demand_forecasts_customer_id_fk')
CREATE NONCLUSTERED INDEX [IX_demand_forecasts_customer_id_fk] ON [production].[demand_forecasts]
(
	[customer_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[demand_forecasts]') AND name = N'IX_demand_forecasts_product_id_fk')
CREATE NONCLUSTERED INDEX [IX_demand_forecasts_product_id_fk] ON [production].[demand_forecasts]
(
	[product_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__demand_forec__id__2E3CA32A]') AND type = 'D')
BEGIN
ALTER TABLE [production].[demand_forecasts] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__demand_fo__quant__3024EB9C]') AND type = 'D')
BEGIN
ALTER TABLE [production].[demand_forecasts] ADD  DEFAULT ((0)) FOR [quantity_confirmed]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__demand_fo__sourc__320D340E]') AND type = 'D')
BEGIN
ALTER TABLE [production].[demand_forecasts] ADD  DEFAULT ('manual') FOR [source]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__demand_fo__forec__33F57C80]') AND type = 'D')
BEGIN
ALTER TABLE [production].[demand_forecasts] ADD  DEFAULT ((1)) FOR [forecast_version]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__demand_fo__is_ac__35DDC4F2]') AND type = 'D')
BEGIN
ALTER TABLE [production].[demand_forecasts] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__demand_fo__creat__36D1E92B]') AND type = 'D')
BEGIN
ALTER TABLE [production].[demand_forecasts] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__demand_fo__modif__37C60D64]') AND type = 'D')
BEGIN
ALTER TABLE [production].[demand_forecasts] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__demand_fo__modif__100EB873]') AND type = 'D')
BEGIN
ALTER TABLE [production].[demand_forecasts] ADD  DEFAULT (suser_sname()) FOR [modified_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__demand_fo__is_de__49B3AC28]') AND type = 'D')
BEGIN
ALTER TABLE [production].[demand_forecasts] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_demand_forecasts_created_by]') AND parent_object_id = OBJECT_ID(N'[production].[demand_forecasts]'))
ALTER TABLE [production].[demand_forecasts]  WITH CHECK ADD  CONSTRAINT [FK_demand_forecasts_created_by] FOREIGN KEY([created_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_demand_forecasts_created_by]') AND parent_object_id = OBJECT_ID(N'[production].[demand_forecasts]'))
ALTER TABLE [production].[demand_forecasts] CHECK CONSTRAINT [FK_demand_forecasts_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_demand_forecasts_customer_id]') AND parent_object_id = OBJECT_ID(N'[production].[demand_forecasts]'))
ALTER TABLE [production].[demand_forecasts]  WITH CHECK ADD  CONSTRAINT [FK_demand_forecasts_customer_id] FOREIGN KEY([customer_id])
REFERENCES [engineering].[customers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_demand_forecasts_customer_id]') AND parent_object_id = OBJECT_ID(N'[production].[demand_forecasts]'))
ALTER TABLE [production].[demand_forecasts] CHECK CONSTRAINT [FK_demand_forecasts_customer_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_demand_forecasts_product_id]') AND parent_object_id = OBJECT_ID(N'[production].[demand_forecasts]'))
ALTER TABLE [production].[demand_forecasts]  WITH CHECK ADD  CONSTRAINT [FK_demand_forecasts_product_id] FOREIGN KEY([product_id])
REFERENCES [engineering].[products] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_demand_forecasts_product_id]') AND parent_object_id = OBJECT_ID(N'[production].[demand_forecasts]'))
ALTER TABLE [production].[demand_forecasts] CHECK CONSTRAINT [FK_demand_forecasts_product_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_production_demand_forecasts_company]') AND parent_object_id = OBJECT_ID(N'[production].[demand_forecasts]'))
ALTER TABLE [production].[demand_forecasts]  WITH CHECK ADD  CONSTRAINT [FK_production_demand_forecasts_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_production_demand_forecasts_company]') AND parent_object_id = OBJECT_ID(N'[production].[demand_forecasts]'))
ALTER TABLE [production].[demand_forecasts] CHECK CONSTRAINT [FK_production_demand_forecasts_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CHK_production_demand_forecasts_quantity_confirmed_nn]') AND parent_object_id = OBJECT_ID(N'[production].[demand_forecasts]'))
ALTER TABLE [production].[demand_forecasts]  WITH CHECK ADD  CONSTRAINT [CHK_production_demand_forecasts_quantity_confirmed_nn] CHECK  (([quantity_confirmed]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CHK_production_demand_forecasts_quantity_confirmed_nn]') AND parent_object_id = OBJECT_ID(N'[production].[demand_forecasts]'))
ALTER TABLE [production].[demand_forecasts] CHECK CONSTRAINT [CHK_production_demand_forecasts_quantity_confirmed_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK__demand_fo__confi__31190FD5]') AND parent_object_id = OBJECT_ID(N'[production].[demand_forecasts]'))
ALTER TABLE [production].[demand_forecasts]  WITH CHECK ADD CHECK  (([confidence_pct]>=(0) AND [confidence_pct]<=(100)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK__demand_fo__quant__2F30C763]') AND parent_object_id = OBJECT_ID(N'[production].[demand_forecasts]'))
ALTER TABLE [production].[demand_forecasts]  WITH CHECK ADD CHECK  (([quantity_forecast]>=(0)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK__demand_fo__sourc__33015847]') AND parent_object_id = OBJECT_ID(N'[production].[demand_forecasts]'))
ALTER TABLE [production].[demand_forecasts]  WITH CHECK ADD CHECK  (([source]='manual' OR [source]='ai_prediction' OR [source]='historical' OR [source]='customer_edi'))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[tr_demand_forecasts_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [production].[tr_demand_forecasts_audit] ON [production].[demand_forecasts] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''demand_forecasts'', @op, SYSTEM_USER, ''production'';
END' 
GO
ALTER TABLE [production].[demand_forecasts] ENABLE TRIGGER [tr_demand_forecasts_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[TR_demand_forecasts_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [production].[TR_demand_forecasts_modified_at] ON [production].[demand_forecasts] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [production].[demand_forecasts] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [production].[demand_forecasts] ENABLE TRIGGER [TR_demand_forecasts_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[trg_audit_production_demand_forecasts]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_production_demand_forecasts] ON [production].[demand_forecasts]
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
                    ''production.demand_forecasts'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [production].[demand_forecasts] ENABLE TRIGGER [trg_audit_production_demand_forecasts]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[downtime_events]') AND type in (N'U'))
BEGIN
CREATE TABLE [production].[downtime_events](
	[id] [uniqueidentifier] NOT NULL,
	[production_order_id] [uniqueidentifier] NULL,
	[workcenter_id] [uniqueidentifier] NULL,
	[machine_id] [uniqueidentifier] NULL,
	[downtime_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[downtime_category] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NULL,
	[start_at] [datetime2](3) NOT NULL,
	[end_at] [datetime2](3) NULL,
	[duration_minutes]  AS (datediff(minute,[start_at],isnull([end_at],getdate()))),
	[reported_by] [uniqueidentifier] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[is_active] [bit] NOT NULL,
	[spare_part_id] [uniqueidentifier] NULL,
	[component_def_id] [uniqueidentifier] NULL,
	[die_id] [uniqueidentifier] NULL,
	[estimated_cost_eur] [decimal](12, 2) NULL,
	[is_spare_related] [bit] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_downtime] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[downtime_events]') AND name = N'IX_downtime_component')
CREATE NONCLUSTERED INDEX [IX_downtime_component] ON [production].[downtime_events]
(
	[component_def_id] ASC
)
WHERE ([component_def_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[downtime_events]') AND name = N'IX_downtime_events_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_downtime_events_company_id_fk] ON [production].[downtime_events]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[downtime_events]') AND name = N'IX_downtime_events_die_id_fk')
CREATE NONCLUSTERED INDEX [IX_downtime_events_die_id_fk] ON [production].[downtime_events]
(
	[die_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[downtime_events]') AND name = N'IX_downtime_events_reported_by')
CREATE NONCLUSTERED INDEX [IX_downtime_events_reported_by] ON [production].[downtime_events]
(
	[reported_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[downtime_events]') AND name = N'IX_downtime_events_workcenter_id')
CREATE NONCLUSTERED INDEX [IX_downtime_events_workcenter_id] ON [production].[downtime_events]
(
	[workcenter_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[downtime_events]') AND name = N'IX_downtime_spare')
CREATE NONCLUSTERED INDEX [IX_downtime_spare] ON [production].[downtime_events]
(
	[spare_part_id] ASC
)
WHERE ([spare_part_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[downtime_events]') AND name = N'ix_dt_date')
CREATE NONCLUSTERED INDEX [ix_dt_date] ON [production].[downtime_events]
(
	[start_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[downtime_events]') AND name = N'ix_dt_machine')
CREATE NONCLUSTERED INDEX [ix_dt_machine] ON [production].[downtime_events]
(
	[machine_id] ASC
)
WHERE ([machine_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[downtime_events]') AND name = N'ix_dt_po')
CREATE NONCLUSTERED INDEX [ix_dt_po] ON [production].[downtime_events]
(
	[production_order_id] ASC
)
WHERE ([production_order_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__downtime_eve__id__5B045CA9]') AND type = 'D')
BEGIN
ALTER TABLE [production].[downtime_events] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__downtime___creat__5BF880E2]') AND type = 'D')
BEGIN
ALTER TABLE [production].[downtime_events] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__downtime___is_ac__5CECA51B]') AND type = 'D')
BEGIN
ALTER TABLE [production].[downtime_events] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__downtime___is_sp__59FCC085]') AND type = 'D')
BEGIN
ALTER TABLE [production].[downtime_events] ADD  DEFAULT ((0)) FOR [is_spare_related]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__downtime___modif__06710AF7]') AND type = 'D')
BEGIN
ALTER TABLE [production].[downtime_events] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__downtime___is_de__4AA7D061]') AND type = 'D')
BEGIN
ALTER TABLE [production].[downtime_events] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_downtime_events_company_id]') AND parent_object_id = OBJECT_ID(N'[production].[downtime_events]'))
ALTER TABLE [production].[downtime_events]  WITH CHECK ADD  CONSTRAINT [FK_downtime_events_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_downtime_events_company_id]') AND parent_object_id = OBJECT_ID(N'[production].[downtime_events]'))
ALTER TABLE [production].[downtime_events] CHECK CONSTRAINT [FK_downtime_events_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_downtime_events_component_def_id_to_die_components]') AND parent_object_id = OBJECT_ID(N'[production].[downtime_events]'))
ALTER TABLE [production].[downtime_events]  WITH CHECK ADD  CONSTRAINT [FK_downtime_events_component_def_id_to_die_components] FOREIGN KEY([component_def_id])
REFERENCES [engineering].[die_components] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_downtime_events_component_def_id_to_die_components]') AND parent_object_id = OBJECT_ID(N'[production].[downtime_events]'))
ALTER TABLE [production].[downtime_events] CHECK CONSTRAINT [FK_downtime_events_component_def_id_to_die_components]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_downtime_events_die_id_to_dies]') AND parent_object_id = OBJECT_ID(N'[production].[downtime_events]'))
ALTER TABLE [production].[downtime_events]  WITH CHECK ADD  CONSTRAINT [FK_downtime_events_die_id_to_dies] FOREIGN KEY([die_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_downtime_events_die_id_to_dies]') AND parent_object_id = OBJECT_ID(N'[production].[downtime_events]'))
ALTER TABLE [production].[downtime_events] CHECK CONSTRAINT [FK_downtime_events_die_id_to_dies]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_downtime_events_spare_part_id]') AND parent_object_id = OBJECT_ID(N'[production].[downtime_events]'))
ALTER TABLE [production].[downtime_events]  WITH CHECK ADD  CONSTRAINT [FK_downtime_events_spare_part_id] FOREIGN KEY([spare_part_id])
REFERENCES [maintenance].[spare_part_inventory] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_downtime_events_spare_part_id]') AND parent_object_id = OBJECT_ID(N'[production].[downtime_events]'))
ALTER TABLE [production].[downtime_events] CHECK CONSTRAINT [FK_downtime_events_spare_part_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_dt_machine]') AND parent_object_id = OBJECT_ID(N'[production].[downtime_events]'))
ALTER TABLE [production].[downtime_events]  WITH CHECK ADD  CONSTRAINT [fk_dt_machine] FOREIGN KEY([machine_id])
REFERENCES [master].[machines] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_dt_machine]') AND parent_object_id = OBJECT_ID(N'[production].[downtime_events]'))
ALTER TABLE [production].[downtime_events] CHECK CONSTRAINT [fk_dt_machine]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_dt_po]') AND parent_object_id = OBJECT_ID(N'[production].[downtime_events]'))
ALTER TABLE [production].[downtime_events]  WITH CHECK ADD  CONSTRAINT [fk_dt_po] FOREIGN KEY([production_order_id])
REFERENCES [production].[production_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_dt_po]') AND parent_object_id = OBJECT_ID(N'[production].[downtime_events]'))
ALTER TABLE [production].[downtime_events] CHECK CONSTRAINT [fk_dt_po]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_dt_reported]') AND parent_object_id = OBJECT_ID(N'[production].[downtime_events]'))
ALTER TABLE [production].[downtime_events]  WITH CHECK ADD  CONSTRAINT [fk_dt_reported] FOREIGN KEY([reported_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_dt_reported]') AND parent_object_id = OBJECT_ID(N'[production].[downtime_events]'))
ALTER TABLE [production].[downtime_events] CHECK CONSTRAINT [fk_dt_reported]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_dt_wc]') AND parent_object_id = OBJECT_ID(N'[production].[downtime_events]'))
ALTER TABLE [production].[downtime_events]  WITH CHECK ADD  CONSTRAINT [fk_dt_wc] FOREIGN KEY([workcenter_id])
REFERENCES [production].[workcenters] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_dt_wc]') AND parent_object_id = OBJECT_ID(N'[production].[downtime_events]'))
ALTER TABLE [production].[downtime_events] CHECK CONSTRAINT [fk_dt_wc]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_downtime_events_estimated_cost_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[production].[downtime_events]'))
ALTER TABLE [production].[downtime_events]  WITH CHECK ADD  CONSTRAINT [CK_downtime_events_estimated_cost_eur_nonneg] CHECK  (([estimated_cost_eur] IS NULL OR [estimated_cost_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_downtime_events_estimated_cost_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[production].[downtime_events]'))
ALTER TABLE [production].[downtime_events] CHECK CONSTRAINT [CK_downtime_events_estimated_cost_eur_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[ck_dt_category]') AND parent_object_id = OBJECT_ID(N'[production].[downtime_events]'))
ALTER TABLE [production].[downtime_events]  WITH CHECK ADD  CONSTRAINT [ck_dt_category] CHECK  (([downtime_category]='otro' OR [downtime_category]='formacion' OR [downtime_category]='reunion' OR [downtime_category]='falta_material' OR [downtime_category]='falta_operario' OR [downtime_category]='mantenimiento' OR [downtime_category]='limpieza' OR [downtime_category]='calidad' OR [downtime_category]='material' OR [downtime_category]='ajuste' OR [downtime_category]='cambio_troquel' OR [downtime_category]='averia'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[ck_dt_category]') AND parent_object_id = OBJECT_ID(N'[production].[downtime_events]'))
ALTER TABLE [production].[downtime_events] CHECK CONSTRAINT [ck_dt_category]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[ck_dt_type]') AND parent_object_id = OBJECT_ID(N'[production].[downtime_events]'))
ALTER TABLE [production].[downtime_events]  WITH CHECK ADD  CONSTRAINT [ck_dt_type] CHECK  (([downtime_type]='microparada' OR [downtime_type]='no_planificada' OR [downtime_type]='planificada'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[ck_dt_type]') AND parent_object_id = OBJECT_ID(N'[production].[downtime_events]'))
ALTER TABLE [production].[downtime_events] CHECK CONSTRAINT [ck_dt_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[tr_downtime_events_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [production].[tr_downtime_events_audit] ON [production].[downtime_events]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''downtime_events'', @id, @op, SYSTEM_USER, N''production'')
        END' 
GO
ALTER TABLE [production].[downtime_events] ENABLE TRIGGER [tr_downtime_events_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[TR_downtime_events_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [production].[TR_downtime_events_modified_at] ON [production].[downtime_events] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [production].[downtime_events] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [production].[downtime_events] ENABLE TRIGGER [TR_downtime_events_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[trg_audit_production_downtime_events]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_production_downtime_events] ON [production].[downtime_events]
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
                    ''production.downtime_events'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [production].[downtime_events] ENABLE TRIGGER [trg_audit_production_downtime_events]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[incident_quick_report]') AND type in (N'U'))
BEGIN
CREATE TABLE [production].[incident_quick_report](
	[id] [uniqueidentifier] NOT NULL,
	[report_code]  AS ('INC-'+right('000000'+CONVERT([varchar](6),[report_seq]),(6))) PERSISTED,
	[report_seq] [int] IDENTITY(1,1) NOT NULL,
	[machine_id] [uniqueidentifier] NULL,
	[die_id] [uniqueidentifier] NULL,
	[manufacturing_order_id] [uniqueidentifier] NULL,
	[operator_id] [uniqueidentifier] NOT NULL,
	[shift_id] [uniqueidentifier] NULL,
	[incident_category] [varchar](25) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[severity] [varchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[machine_stopped] [bit] NOT NULL,
	[stop_start_at] [datetime2](7) NULL,
	[stop_end_at] [datetime2](7) NULL,
	[stop_duration_min]  AS (datediff(minute,[stop_start_at],[stop_end_at])),
	[status] [varchar](15) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[resolved_by] [uniqueidentifier] NULL,
	[resolution] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[resolved_at] [datetime2](7) NULL,
	[escalated] [bit] NOT NULL,
	[escalated_to] [uniqueidentifier] NULL,
	[created_at] [datetime2](7) NOT NULL,
	[company_id] [uniqueidentifier] NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_incident_quick] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[incident_quick_report]') AND name = N'idx_FK_iqr_operator')
CREATE NONCLUSTERED INDEX [idx_FK_iqr_operator] ON [production].[incident_quick_report]
(
	[operator_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[incident_quick_report]') AND name = N'idx_FK_production_incident_quick_report_company')
CREATE NONCLUSTERED INDEX [idx_FK_production_incident_quick_report_company] ON [production].[incident_quick_report]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[incident_quick_report]') AND name = N'IX_incident_quick_report_die_id_fk')
CREATE NONCLUSTERED INDEX [IX_incident_quick_report_die_id_fk] ON [production].[incident_quick_report]
(
	[die_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[incident_quick_report]') AND name = N'IX_incident_quick_report_manufacturing_order_id_fk')
CREATE NONCLUSTERED INDEX [IX_incident_quick_report_manufacturing_order_id_fk] ON [production].[incident_quick_report]
(
	[manufacturing_order_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[incident_quick_report]') AND name = N'IX_incident_quick_report_shift_id_fk')
CREATE NONCLUSTERED INDEX [IX_incident_quick_report_shift_id_fk] ON [production].[incident_quick_report]
(
	[shift_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[incident_quick_report]') AND name = N'ix_iqr_machine')
CREATE NONCLUSTERED INDEX [ix_iqr_machine] ON [production].[incident_quick_report]
(
	[machine_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[incident_quick_report]') AND name = N'ix_iqr_status')
CREATE NONCLUSTERED INDEX [ix_iqr_status] ON [production].[incident_quick_report]
(
	[status] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__incident_qui__id__5418334F]') AND type = 'D')
BEGIN
ALTER TABLE [production].[incident_quick_report] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__incident___sever__550C5788]') AND type = 'D')
BEGIN
ALTER TABLE [production].[incident_quick_report] ADD  DEFAULT ('minor') FOR [severity]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__incident___machi__56007BC1]') AND type = 'D')
BEGIN
ALTER TABLE [production].[incident_quick_report] ADD  DEFAULT ((0)) FOR [machine_stopped]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__incident___statu__56F49FFA]') AND type = 'D')
BEGIN
ALTER TABLE [production].[incident_quick_report] ADD  DEFAULT ('open') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__incident___escal__57E8C433]') AND type = 'D')
BEGIN
ALTER TABLE [production].[incident_quick_report] ADD  DEFAULT ((0)) FOR [escalated]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__incident___creat__58DCE86C]') AND type = 'D')
BEGIN
ALTER TABLE [production].[incident_quick_report] ADD  DEFAULT (getutcdate()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__incident___modif__68E0A810]') AND type = 'D')
BEGIN
ALTER TABLE [production].[incident_quick_report] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__incident___is_de__4B9BF49A]') AND type = 'D')
BEGIN
ALTER TABLE [production].[incident_quick_report] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_incident_quick_report_die_id_to_dies]') AND parent_object_id = OBJECT_ID(N'[production].[incident_quick_report]'))
ALTER TABLE [production].[incident_quick_report]  WITH CHECK ADD  CONSTRAINT [FK_incident_quick_report_die_id_to_dies] FOREIGN KEY([die_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_incident_quick_report_die_id_to_dies]') AND parent_object_id = OBJECT_ID(N'[production].[incident_quick_report]'))
ALTER TABLE [production].[incident_quick_report] CHECK CONSTRAINT [FK_incident_quick_report_die_id_to_dies]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_incident_quick_report_machine_id_to_machines]') AND parent_object_id = OBJECT_ID(N'[production].[incident_quick_report]'))
ALTER TABLE [production].[incident_quick_report]  WITH CHECK ADD  CONSTRAINT [FK_incident_quick_report_machine_id_to_machines] FOREIGN KEY([machine_id])
REFERENCES [master].[machines] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_incident_quick_report_machine_id_to_machines]') AND parent_object_id = OBJECT_ID(N'[production].[incident_quick_report]'))
ALTER TABLE [production].[incident_quick_report] CHECK CONSTRAINT [FK_incident_quick_report_machine_id_to_machines]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_incident_quick_report_manufacturing_order_id_to_manufacturing_orders]') AND parent_object_id = OBJECT_ID(N'[production].[incident_quick_report]'))
ALTER TABLE [production].[incident_quick_report]  WITH CHECK ADD  CONSTRAINT [FK_incident_quick_report_manufacturing_order_id_to_manufacturing_orders] FOREIGN KEY([manufacturing_order_id])
REFERENCES [maintenance].[manufacturing_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_incident_quick_report_manufacturing_order_id_to_manufacturing_orders]') AND parent_object_id = OBJECT_ID(N'[production].[incident_quick_report]'))
ALTER TABLE [production].[incident_quick_report] CHECK CONSTRAINT [FK_incident_quick_report_manufacturing_order_id_to_manufacturing_orders]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_incident_quick_report_shift_id]') AND parent_object_id = OBJECT_ID(N'[production].[incident_quick_report]'))
ALTER TABLE [production].[incident_quick_report]  WITH CHECK ADD  CONSTRAINT [FK_incident_quick_report_shift_id] FOREIGN KEY([shift_id])
REFERENCES [production].[shifts] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_incident_quick_report_shift_id]') AND parent_object_id = OBJECT_ID(N'[production].[incident_quick_report]'))
ALTER TABLE [production].[incident_quick_report] CHECK CONSTRAINT [FK_incident_quick_report_shift_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_iqr_operator]') AND parent_object_id = OBJECT_ID(N'[production].[incident_quick_report]'))
ALTER TABLE [production].[incident_quick_report]  WITH CHECK ADD  CONSTRAINT [fk_iqr_operator] FOREIGN KEY([operator_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_iqr_operator]') AND parent_object_id = OBJECT_ID(N'[production].[incident_quick_report]'))
ALTER TABLE [production].[incident_quick_report] CHECK CONSTRAINT [fk_iqr_operator]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_production_incident_quick_report_company]') AND parent_object_id = OBJECT_ID(N'[production].[incident_quick_report]'))
ALTER TABLE [production].[incident_quick_report]  WITH CHECK ADD  CONSTRAINT [FK_production_incident_quick_report_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_production_incident_quick_report_company]') AND parent_object_id = OBJECT_ID(N'[production].[incident_quick_report]'))
ALTER TABLE [production].[incident_quick_report] CHECK CONSTRAINT [FK_production_incident_quick_report_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[ck_iqr_category]') AND parent_object_id = OBJECT_ID(N'[production].[incident_quick_report]'))
ALTER TABLE [production].[incident_quick_report]  WITH CHECK ADD  CONSTRAINT [ck_iqr_category] CHECK  (([incident_category]='other' OR [incident_category]='setup_issue' OR [incident_category]='coil_change' OR [incident_category]='feeder_jam' OR [incident_category]='die_adjustment' OR [incident_category]='safety' OR [incident_category]='material_defect' OR [incident_category]='tool_damage' OR [incident_category]='machine_breakdown' OR [incident_category]='quality_defect'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[ck_iqr_category]') AND parent_object_id = OBJECT_ID(N'[production].[incident_quick_report]'))
ALTER TABLE [production].[incident_quick_report] CHECK CONSTRAINT [ck_iqr_category]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[ck_iqr_severity]') AND parent_object_id = OBJECT_ID(N'[production].[incident_quick_report]'))
ALTER TABLE [production].[incident_quick_report]  WITH CHECK ADD  CONSTRAINT [ck_iqr_severity] CHECK  (([severity]='critical' OR [severity]='major' OR [severity]='minor'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[ck_iqr_severity]') AND parent_object_id = OBJECT_ID(N'[production].[incident_quick_report]'))
ALTER TABLE [production].[incident_quick_report] CHECK CONSTRAINT [ck_iqr_severity]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[ck_iqr_status]') AND parent_object_id = OBJECT_ID(N'[production].[incident_quick_report]'))
ALTER TABLE [production].[incident_quick_report]  WITH CHECK ADD  CONSTRAINT [ck_iqr_status] CHECK  (([status]='closed' OR [status]='escalated' OR [status]='resolved' OR [status]='attending' OR [status]='open'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[ck_iqr_status]') AND parent_object_id = OBJECT_ID(N'[production].[incident_quick_report]'))
ALTER TABLE [production].[incident_quick_report] CHECK CONSTRAINT [ck_iqr_status]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[TR_incident_auto_escalate]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [production].[TR_incident_auto_escalate]
ON [production].[incident_quick_report]
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE production.incident_quick_report
    SET escalated = 1, status = ''escalated''
    WHERE id IN (SELECT id FROM inserted WHERE severity = ''critical'' OR machine_stopped = 1);

    INSERT INTO nexus.event_bus (
        event_type, event_category,
        source_entity_type, source_entity_id,
        payload_json, emitted_at
    )
    SELECT
        ''incident.critical'',
        ''production'',
        ''incident_quick_report'',
        CAST(i.id AS NVARCHAR(100)),
        ''{"category":"'' + i.incident_category + ''","severity":"'' + i.severity + ''","machine_stopped":'' + CAST(i.machine_stopped AS VARCHAR(1)) + ''}'',
        GETUTCDATE()
    FROM inserted i
    WHERE i.severity = ''critical'' OR i.machine_stopped = 1;
END;
' 
GO
ALTER TABLE [production].[incident_quick_report] ENABLE TRIGGER [TR_incident_auto_escalate]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[tr_incident_quick_report_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [production].[tr_incident_quick_report_audit] ON [production].[incident_quick_report]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''incident_quick_report'', @id, @op, SYSTEM_USER, N''production'')
        END' 
GO
ALTER TABLE [production].[incident_quick_report] ENABLE TRIGGER [tr_incident_quick_report_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[TR_incident_quick_report_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [production].[TR_incident_quick_report_modified_at] ON [production].[incident_quick_report] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [production].[incident_quick_report] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [production].[incident_quick_report] ENABLE TRIGGER [TR_incident_quick_report_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[trg_audit_production_incident_quick_report]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_production_incident_quick_report] ON [production].[incident_quick_report]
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
                    ''production.incident_quick_report'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [production].[incident_quick_report] ENABLE TRIGGER [trg_audit_production_incident_quick_report]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[material_allocation]') AND type in (N'U'))
BEGIN
CREATE TABLE [production].[material_allocation](
	[allocation_id] [bigint] IDENTITY(1,1) NOT NULL,
	[batch_id] [bigint] NOT NULL,
	[article_code] [varchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[allocated_quantity_kg] [decimal](12, 2) NOT NULL,
	[allocated_date] [datetime2](7) NULL,
	[allocated_by] [varchar](128) COLLATE Modern_Spanish_CI_AS NULL,
	[consumption_status] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[production_line] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[machine_code] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[actual_consumption_kg] [decimal](12, 2) NULL,
	[consumption_date] [datetime2](7) NULL,
	[scrap_kg] [decimal](12, 2) NULL,
	[scrap_reason] [varchar](255) COLLATE Modern_Spanish_CI_AS NULL,
	[notes] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[production_order_id] [uniqueidentifier] NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[allocation_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[material_allocation]') AND name = N'idx_material_allocation_article')
CREATE NONCLUSTERED INDEX [idx_material_allocation_article] ON [production].[material_allocation]
(
	[article_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[material_allocation]') AND name = N'idx_material_allocation_batch')
CREATE NONCLUSTERED INDEX [idx_material_allocation_batch] ON [production].[material_allocation]
(
	[batch_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[material_allocation]') AND name = N'idx_material_allocation_status')
CREATE NONCLUSTERED INDEX [idx_material_allocation_status] ON [production].[material_allocation]
(
	[consumption_status] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[material_allocation]') AND name = N'IX_material_allocation_production_order_id_fk')
CREATE NONCLUSTERED INDEX [IX_material_allocation_production_order_id_fk] ON [production].[material_allocation]
(
	[production_order_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__material___alloc__138B0EF3]') AND type = 'D')
BEGIN
ALTER TABLE [production].[material_allocation] ADD  DEFAULT (getutcdate()) FOR [allocated_date]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__material___is_de__4C9018D3]') AND type = 'D')
BEGIN
ALTER TABLE [production].[material_allocation] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK__material___batch__147F332C]') AND parent_object_id = OBJECT_ID(N'[production].[material_allocation]'))
ALTER TABLE [production].[material_allocation]  WITH CHECK ADD FOREIGN KEY([batch_id])
REFERENCES [compliance].[material_batches] ([batch_id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_material_allocation_production_order_id]') AND parent_object_id = OBJECT_ID(N'[production].[material_allocation]'))
ALTER TABLE [production].[material_allocation]  WITH CHECK ADD  CONSTRAINT [FK_material_allocation_production_order_id] FOREIGN KEY([production_order_id])
REFERENCES [production].[production_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_material_allocation_production_order_id]') AND parent_object_id = OBJECT_ID(N'[production].[material_allocation]'))
ALTER TABLE [production].[material_allocation] CHECK CONSTRAINT [FK_material_allocation_production_order_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_material_allocation_actual_consumption_kg_nonneg]') AND parent_object_id = OBJECT_ID(N'[production].[material_allocation]'))
ALTER TABLE [production].[material_allocation]  WITH CHECK ADD  CONSTRAINT [CK_material_allocation_actual_consumption_kg_nonneg] CHECK  (([actual_consumption_kg] IS NULL OR [actual_consumption_kg]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_material_allocation_actual_consumption_kg_nonneg]') AND parent_object_id = OBJECT_ID(N'[production].[material_allocation]'))
ALTER TABLE [production].[material_allocation] CHECK CONSTRAINT [CK_material_allocation_actual_consumption_kg_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_material_allocation_allocated_quantity_kg_nonneg]') AND parent_object_id = OBJECT_ID(N'[production].[material_allocation]'))
ALTER TABLE [production].[material_allocation]  WITH CHECK ADD  CONSTRAINT [CK_material_allocation_allocated_quantity_kg_nonneg] CHECK  (([allocated_quantity_kg] IS NULL OR [allocated_quantity_kg]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_material_allocation_allocated_quantity_kg_nonneg]') AND parent_object_id = OBJECT_ID(N'[production].[material_allocation]'))
ALTER TABLE [production].[material_allocation] CHECK CONSTRAINT [CK_material_allocation_allocated_quantity_kg_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_material_allocation_consumption_status_valid]') AND parent_object_id = OBJECT_ID(N'[production].[material_allocation]'))
ALTER TABLE [production].[material_allocation]  WITH CHECK ADD  CONSTRAINT [CK_material_allocation_consumption_status_valid] CHECK  (([consumption_status] IS NULL OR [consumption_status]='PENDING'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_material_allocation_consumption_status_valid]') AND parent_object_id = OBJECT_ID(N'[production].[material_allocation]'))
ALTER TABLE [production].[material_allocation] CHECK CONSTRAINT [CK_material_allocation_consumption_status_valid]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_material_allocation_scrap_kg_nonneg]') AND parent_object_id = OBJECT_ID(N'[production].[material_allocation]'))
ALTER TABLE [production].[material_allocation]  WITH CHECK ADD  CONSTRAINT [CK_material_allocation_scrap_kg_nonneg] CHECK  (([scrap_kg] IS NULL OR [scrap_kg]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_material_allocation_scrap_kg_nonneg]') AND parent_object_id = OBJECT_ID(N'[production].[material_allocation]'))
ALTER TABLE [production].[material_allocation] CHECK CONSTRAINT [CK_material_allocation_scrap_kg_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[material_scan_validations]') AND type in (N'U'))
BEGIN
CREATE TABLE [production].[material_scan_validations](
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[manufacturing_order_id] [uniqueidentifier] NOT NULL,
	[scanned_material_lot] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[expected_material_code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[match_result] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[scanned_by] [uniqueidentifier] NOT NULL,
	[scanned_at] [datetime2](3) NOT NULL,
	[machine_id] [uniqueidentifier] NULL,
	[override_approved] [bit] NOT NULL,
	[override_by] [uniqueidentifier] NULL,
	[override_reason] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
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
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[material_scan_validations]') AND name = N'idx_FK_material_scan_validations_machine_id')
CREATE NONCLUSTERED INDEX [idx_FK_material_scan_validations_machine_id] ON [production].[material_scan_validations]
(
	[machine_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[material_scan_validations]') AND name = N'IX_material_scan_validations_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_material_scan_validations_company_id_fk] ON [production].[material_scan_validations]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[material_scan_validations]') AND name = N'IX_material_scan_validations_manufacturing_order_id_fk')
CREATE NONCLUSTERED INDEX [IX_material_scan_validations_manufacturing_order_id_fk] ON [production].[material_scan_validations]
(
	[manufacturing_order_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__material___scann__3B969E48]') AND type = 'D')
BEGIN
ALTER TABLE [production].[material_scan_validations] ADD  DEFAULT (sysdatetime()) FOR [scanned_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__material___overr__3C8AC281]') AND type = 'D')
BEGIN
ALTER TABLE [production].[material_scan_validations] ADD  DEFAULT ((0)) FOR [override_approved]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__material___creat__70403C08]') AND type = 'D')
BEGIN
ALTER TABLE [production].[material_scan_validations] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__material___modif__04BDCCAF]') AND type = 'D')
BEGIN
ALTER TABLE [production].[material_scan_validations] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__material___is_de__4D843D0C]') AND type = 'D')
BEGIN
ALTER TABLE [production].[material_scan_validations] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_material_scan_validations_company_id]') AND parent_object_id = OBJECT_ID(N'[production].[material_scan_validations]'))
ALTER TABLE [production].[material_scan_validations]  WITH CHECK ADD  CONSTRAINT [FK_material_scan_validations_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_material_scan_validations_company_id]') AND parent_object_id = OBJECT_ID(N'[production].[material_scan_validations]'))
ALTER TABLE [production].[material_scan_validations] CHECK CONSTRAINT [FK_material_scan_validations_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_material_scan_validations_machine_id]') AND parent_object_id = OBJECT_ID(N'[production].[material_scan_validations]'))
ALTER TABLE [production].[material_scan_validations]  WITH CHECK ADD  CONSTRAINT [FK_material_scan_validations_machine_id] FOREIGN KEY([machine_id])
REFERENCES [master].[machines] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_material_scan_validations_machine_id]') AND parent_object_id = OBJECT_ID(N'[production].[material_scan_validations]'))
ALTER TABLE [production].[material_scan_validations] CHECK CONSTRAINT [FK_material_scan_validations_machine_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_material_scan_validations_manufacturing_order_id_to_manufacturing_orders]') AND parent_object_id = OBJECT_ID(N'[production].[material_scan_validations]'))
ALTER TABLE [production].[material_scan_validations]  WITH CHECK ADD  CONSTRAINT [FK_material_scan_validations_manufacturing_order_id_to_manufacturing_orders] FOREIGN KEY([manufacturing_order_id])
REFERENCES [maintenance].[manufacturing_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_material_scan_validations_manufacturing_order_id_to_manufacturing_orders]') AND parent_object_id = OBJECT_ID(N'[production].[material_scan_validations]'))
ALTER TABLE [production].[material_scan_validations] CHECK CONSTRAINT [FK_material_scan_validations_manufacturing_order_id_to_manufacturing_orders]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK__material___match__3AA27A0F]') AND parent_object_id = OBJECT_ID(N'[production].[material_scan_validations]'))
ALTER TABLE [production].[material_scan_validations]  WITH CHECK ADD CHECK  (([match_result]='unknown_lot' OR [match_result]='mismatch' OR [match_result]='match'))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[tr_material_scan_validations_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [production].[tr_material_scan_validations_audit] ON [production].[material_scan_validations] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''material_scan_validations'', @op, SYSTEM_USER, ''production'';
END' 
GO
ALTER TABLE [production].[material_scan_validations] ENABLE TRIGGER [tr_material_scan_validations_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[TR_material_scan_validations_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [production].[TR_material_scan_validations_modified_at] ON [production].[material_scan_validations] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [production].[material_scan_validations] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [production].[material_scan_validations] ENABLE TRIGGER [TR_material_scan_validations_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[trg_audit_production_material_scan_validations]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_production_material_scan_validations] ON [production].[material_scan_validations]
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
                    ''production.material_scan_validations'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [production].[material_scan_validations] ENABLE TRIGGER [trg_audit_production_material_scan_validations]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[micro_stops]') AND type in (N'U'))
BEGIN
CREATE TABLE [production].[micro_stops](
	[id] [uniqueidentifier] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[machine_id] [uniqueidentifier] NOT NULL,
	[production_run_id] [uniqueidentifier] NULL,
	[started_at] [datetime2](3) NOT NULL,
	[ended_at] [datetime2](3) NULL,
	[duration_seconds]  AS (datediff(second,[started_at],[ended_at])) PERSISTED,
	[stop_category] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[cause_detail] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[detected_by] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[resolved_by] [uniqueidentifier] NULL,
	[resolution_note] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[oee_impact_pct] [decimal](5, 2) NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [PK_micro_stops] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[micro_stops]') AND name = N'IX_micro_stops_company_id')
CREATE NONCLUSTERED INDEX [IX_micro_stops_company_id] ON [production].[micro_stops]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[micro_stops]') AND name = N'IX_micro_stops_machine')
CREATE NONCLUSTERED INDEX [IX_micro_stops_machine] ON [production].[micro_stops]
(
	[machine_id] ASC,
	[started_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[micro_stops]') AND name = N'IX_micro_stops_run')
CREATE NONCLUSTERED INDEX [IX_micro_stops_run] ON [production].[micro_stops]
(
	[production_run_id] ASC
)
WHERE ([production_run_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__micro_stops__id__2EC77E66]') AND type = 'D')
BEGIN
ALTER TABLE [production].[micro_stops] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__micro_sto__stop___2FBBA29F]') AND type = 'D')
BEGIN
ALTER TABLE [production].[micro_stops] ADD  DEFAULT ('UNKNOWN') FOR [stop_category]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__micro_sto__detec__31A3EB11]') AND type = 'D')
BEGIN
ALTER TABLE [production].[micro_stops] ADD  DEFAULT ('SCADA') FOR [detected_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__micro_sto__creat__348057BC]') AND type = 'D')
BEGIN
ALTER TABLE [production].[micro_stops] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__micro_sto__creat__1102DCAC]') AND type = 'D')
BEGIN
ALTER TABLE [production].[micro_stops] ADD  DEFAULT (suser_sname()) FOR [created_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__micro_sto__modif__56F701FF]') AND type = 'D')
BEGIN
ALTER TABLE [production].[micro_stops] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__micro_sto__modif__12EB251E]') AND type = 'D')
BEGIN
ALTER TABLE [production].[micro_stops] ADD  DEFAULT (suser_sname()) FOR [modified_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__micro_sto__is_de__4E786145]') AND type = 'D')
BEGIN
ALTER TABLE [production].[micro_stops] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_micro_stops_company_id]') AND parent_object_id = OBJECT_ID(N'[production].[micro_stops]'))
ALTER TABLE [production].[micro_stops]  WITH CHECK ADD  CONSTRAINT [FK_micro_stops_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_micro_stops_company_id]') AND parent_object_id = OBJECT_ID(N'[production].[micro_stops]'))
ALTER TABLE [production].[micro_stops] CHECK CONSTRAINT [FK_micro_stops_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_micro_stops_machine_id]') AND parent_object_id = OBJECT_ID(N'[production].[micro_stops]'))
ALTER TABLE [production].[micro_stops]  WITH CHECK ADD  CONSTRAINT [FK_micro_stops_machine_id] FOREIGN KEY([machine_id])
REFERENCES [master].[machines] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_micro_stops_machine_id]') AND parent_object_id = OBJECT_ID(N'[production].[micro_stops]'))
ALTER TABLE [production].[micro_stops] CHECK CONSTRAINT [FK_micro_stops_machine_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_micro_stops_production_run_id]') AND parent_object_id = OBJECT_ID(N'[production].[micro_stops]'))
ALTER TABLE [production].[micro_stops]  WITH CHECK ADD  CONSTRAINT [FK_micro_stops_production_run_id] FOREIGN KEY([production_run_id])
REFERENCES [production].[production_runs] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_micro_stops_production_run_id]') AND parent_object_id = OBJECT_ID(N'[production].[micro_stops]'))
ALTER TABLE [production].[micro_stops] CHECK CONSTRAINT [FK_micro_stops_production_run_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK__micro_sto__detec__32980F4A]') AND parent_object_id = OBJECT_ID(N'[production].[micro_stops]'))
ALTER TABLE [production].[micro_stops]  WITH CHECK ADD CHECK  (([detected_by]='AUTO' OR [detected_by]='OPERATOR' OR [detected_by]='HIM' OR [detected_by]='SCADA'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK__micro_sto__oee_i__338C3383]') AND parent_object_id = OBJECT_ID(N'[production].[micro_stops]'))
ALTER TABLE [production].[micro_stops]  WITH CHECK ADD CHECK  (([oee_impact_pct]>=(0) AND [oee_impact_pct]<=(100)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK__micro_sto__stop___30AFC6D8]') AND parent_object_id = OBJECT_ID(N'[production].[micro_stops]'))
ALTER TABLE [production].[micro_stops]  WITH CHECK ADD CHECK  (([stop_category]='UNKNOWN' OR [stop_category]='PNEUMATIC' OR [stop_category]='ELECTRICAL' OR [stop_category]='LUBRICATION' OR [stop_category]='TOOL' OR [stop_category]='OPERATOR' OR [stop_category]='MATERIAL' OR [stop_category]='SENSOR' OR [stop_category]='FEED_ERROR' OR [stop_category]='JAM'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_micro_stops_duration]') AND parent_object_id = OBJECT_ID(N'[production].[micro_stops]'))
ALTER TABLE [production].[micro_stops]  WITH CHECK ADD  CONSTRAINT [CK_micro_stops_duration] CHECK  (([ended_at] IS NULL OR [ended_at]>=[started_at]))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_micro_stops_duration]') AND parent_object_id = OBJECT_ID(N'[production].[micro_stops]'))
ALTER TABLE [production].[micro_stops] CHECK CONSTRAINT [CK_micro_stops_duration]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_micro_stops_under_5min]') AND parent_object_id = OBJECT_ID(N'[production].[micro_stops]'))
ALTER TABLE [production].[micro_stops]  WITH CHECK ADD  CONSTRAINT [CK_micro_stops_under_5min] CHECK  (([ended_at] IS NULL OR datediff(second,[started_at],[ended_at])<=(300)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_micro_stops_under_5min]') AND parent_object_id = OBJECT_ID(N'[production].[micro_stops]'))
ALTER TABLE [production].[micro_stops] CHECK CONSTRAINT [CK_micro_stops_under_5min]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[tr_micro_stops_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [production].[tr_micro_stops_audit] ON [production].[micro_stops] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''micro_stops'', @op, SYSTEM_USER, ''production'';
END' 
GO
ALTER TABLE [production].[micro_stops] ENABLE TRIGGER [tr_micro_stops_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[TR_micro_stops_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [production].[TR_micro_stops_modified_at] ON [production].[micro_stops] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [production].[micro_stops] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [production].[micro_stops] ENABLE TRIGGER [TR_micro_stops_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[trg_audit_production_micro_stops]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_production_micro_stops] ON [production].[micro_stops]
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
                    ''production.micro_stops'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [production].[micro_stops] ENABLE TRIGGER [trg_audit_production_micro_stops]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[operator_capacity_rules]') AND type in (N'U'))
BEGIN
CREATE TABLE [production].[operator_capacity_rules](
	[id] [uniqueidentifier] NOT NULL,
	[machine_category] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[max_machines_per_operator] [int] NOT NULL,
	[allows_monitoring] [bit] NOT NULL,
	[default_monitoring_allocation_pct] [decimal](5, 2) NULL,
	[default_primary_allocation_pct] [decimal](5, 2) NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[machine_category] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[operator_capacity_rules]') AND name = N'IX_operator_capacity_rules_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_operator_capacity_rules_company_id_fk] ON [production].[operator_capacity_rules]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__operator_cap__id__5A860513]') AND type = 'D')
BEGIN
ALTER TABLE [production].[operator_capacity_rules] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__operator___max_m__5B7A294C]') AND type = 'D')
BEGIN
ALTER TABLE [production].[operator_capacity_rules] ADD  DEFAULT ((1)) FOR [max_machines_per_operator]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__operator___allow__5C6E4D85]') AND type = 'D')
BEGIN
ALTER TABLE [production].[operator_capacity_rules] ADD  DEFAULT ((0)) FOR [allows_monitoring]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__operator___defau__5D6271BE]') AND type = 'D')
BEGIN
ALTER TABLE [production].[operator_capacity_rules] ADD  DEFAULT ((40.00)) FOR [default_monitoring_allocation_pct]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__operator___defau__5E5695F7]') AND type = 'D')
BEGIN
ALTER TABLE [production].[operator_capacity_rules] ADD  DEFAULT ((60.00)) FOR [default_primary_allocation_pct]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__operator___is_ac__5F4ABA30]') AND type = 'D')
BEGIN
ALTER TABLE [production].[operator_capacity_rules] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__operator___creat__71346041]') AND type = 'D')
BEGIN
ALTER TABLE [production].[operator_capacity_rules] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__operator___modif__00B831A1]') AND type = 'D')
BEGIN
ALTER TABLE [production].[operator_capacity_rules] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__operator___is_de__4F6C857E]') AND type = 'D')
BEGIN
ALTER TABLE [production].[operator_capacity_rules] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_operator_capacity_rules_company_id]') AND parent_object_id = OBJECT_ID(N'[production].[operator_capacity_rules]'))
ALTER TABLE [production].[operator_capacity_rules]  WITH CHECK ADD  CONSTRAINT [FK_operator_capacity_rules_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_operator_capacity_rules_company_id]') AND parent_object_id = OBJECT_ID(N'[production].[operator_capacity_rules]'))
ALTER TABLE [production].[operator_capacity_rules] CHECK CONSTRAINT [FK_operator_capacity_rules_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_operator_capacity_rules_default_monitoring_allocation_pct_pct]') AND parent_object_id = OBJECT_ID(N'[production].[operator_capacity_rules]'))
ALTER TABLE [production].[operator_capacity_rules]  WITH CHECK ADD  CONSTRAINT [CK_operator_capacity_rules_default_monitoring_allocation_pct_pct] CHECK  (([default_monitoring_allocation_pct] IS NULL OR [default_monitoring_allocation_pct]>=(0) AND [default_monitoring_allocation_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_operator_capacity_rules_default_monitoring_allocation_pct_pct]') AND parent_object_id = OBJECT_ID(N'[production].[operator_capacity_rules]'))
ALTER TABLE [production].[operator_capacity_rules] CHECK CONSTRAINT [CK_operator_capacity_rules_default_monitoring_allocation_pct_pct]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_operator_capacity_rules_default_primary_allocation_pct_pct]') AND parent_object_id = OBJECT_ID(N'[production].[operator_capacity_rules]'))
ALTER TABLE [production].[operator_capacity_rules]  WITH CHECK ADD  CONSTRAINT [CK_operator_capacity_rules_default_primary_allocation_pct_pct] CHECK  (([default_primary_allocation_pct] IS NULL OR [default_primary_allocation_pct]>=(0) AND [default_primary_allocation_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_operator_capacity_rules_default_primary_allocation_pct_pct]') AND parent_object_id = OBJECT_ID(N'[production].[operator_capacity_rules]'))
ALTER TABLE [production].[operator_capacity_rules] CHECK CONSTRAINT [CK_operator_capacity_rules_default_primary_allocation_pct_pct]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[tr_operator_capacity_rules_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [production].[tr_operator_capacity_rules_audit] ON [production].[operator_capacity_rules]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''operator_capacity_rules'', @id, @op, SYSTEM_USER, N''production'')
        END' 
GO
ALTER TABLE [production].[operator_capacity_rules] ENABLE TRIGGER [tr_operator_capacity_rules_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[TR_operator_capacity_rules_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [production].[TR_operator_capacity_rules_modified_at] ON [production].[operator_capacity_rules] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [production].[operator_capacity_rules] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [production].[operator_capacity_rules] ENABLE TRIGGER [TR_operator_capacity_rules_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[trg_audit_production_operator_capacity_rules]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_production_operator_capacity_rules] ON [production].[operator_capacity_rules]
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
                    ''production.operator_capacity_rules'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [production].[operator_capacity_rules] ENABLE TRIGGER [trg_audit_production_operator_capacity_rules]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[operator_instructions]') AND type in (N'U'))
BEGIN
CREATE TABLE [production].[operator_instructions](
	[id] [uniqueidentifier] NOT NULL,
	[die_id] [uniqueidentifier] NULL,
	[machine_id] [uniqueidentifier] NULL,
	[product_id] [uniqueidentifier] NULL,
	[instruction_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[sequence_order] [int] NOT NULL,
	[title] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[image_path] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[video_path] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[safety_warning] [bit] NOT NULL,
	[requires_confirmation] [bit] NOT NULL,
	[auto_display_on_start] [bit] NOT NULL,
	[language] [varchar](5) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[version] [int] NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_operator_instructions] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[operator_instructions]') AND name = N'idx_FK_operator_instructions_created_by')
CREATE NONCLUSTERED INDEX [idx_FK_operator_instructions_created_by] ON [production].[operator_instructions]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[operator_instructions]') AND name = N'ix_oi_die')
CREATE NONCLUSTERED INDEX [ix_oi_die] ON [production].[operator_instructions]
(
	[die_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[operator_instructions]') AND name = N'ix_oi_machine')
CREATE NONCLUSTERED INDEX [ix_oi_machine] ON [production].[operator_instructions]
(
	[machine_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[operator_instructions]') AND name = N'IX_operator_instructions_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_operator_instructions_company_id_fk] ON [production].[operator_instructions]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[operator_instructions]') AND name = N'IX_operator_instructions_product_id_fk')
CREATE NONCLUSTERED INDEX [IX_operator_instructions_product_id_fk] ON [production].[operator_instructions]
(
	[product_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__operator_ins__id__48A680A3]') AND type = 'D')
BEGIN
ALTER TABLE [production].[operator_instructions] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__operator___seque__499AA4DC]') AND type = 'D')
BEGIN
ALTER TABLE [production].[operator_instructions] ADD  DEFAULT ((1)) FOR [sequence_order]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__operator___safet__4A8EC915]') AND type = 'D')
BEGIN
ALTER TABLE [production].[operator_instructions] ADD  DEFAULT ((0)) FOR [safety_warning]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__operator___requi__4B82ED4E]') AND type = 'D')
BEGIN
ALTER TABLE [production].[operator_instructions] ADD  DEFAULT ((0)) FOR [requires_confirmation]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__operator___auto___4C771187]') AND type = 'D')
BEGIN
ALTER TABLE [production].[operator_instructions] ADD  DEFAULT ((1)) FOR [auto_display_on_start]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__operator___langu__4D6B35C0]') AND type = 'D')
BEGIN
ALTER TABLE [production].[operator_instructions] ADD  DEFAULT ('es') FOR [language]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__operator___versi__4E5F59F9]') AND type = 'D')
BEGIN
ALTER TABLE [production].[operator_instructions] ADD  DEFAULT ((1)) FOR [version]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__operator___is_ac__4F537E32]') AND type = 'D')
BEGIN
ALTER TABLE [production].[operator_instructions] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__operator___creat__5047A26B]') AND type = 'D')
BEGIN
ALTER TABLE [production].[operator_instructions] ADD  DEFAULT (getutcdate()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__operator___modif__3A25B927]') AND type = 'D')
BEGIN
ALTER TABLE [production].[operator_instructions] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__operator___is_de__5060A9B7]') AND type = 'D')
BEGIN
ALTER TABLE [production].[operator_instructions] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_operator_instructions_company_id]') AND parent_object_id = OBJECT_ID(N'[production].[operator_instructions]'))
ALTER TABLE [production].[operator_instructions]  WITH CHECK ADD  CONSTRAINT [FK_operator_instructions_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_operator_instructions_company_id]') AND parent_object_id = OBJECT_ID(N'[production].[operator_instructions]'))
ALTER TABLE [production].[operator_instructions] CHECK CONSTRAINT [FK_operator_instructions_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_operator_instructions_created_by]') AND parent_object_id = OBJECT_ID(N'[production].[operator_instructions]'))
ALTER TABLE [production].[operator_instructions]  WITH CHECK ADD  CONSTRAINT [FK_operator_instructions_created_by] FOREIGN KEY([created_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_operator_instructions_created_by]') AND parent_object_id = OBJECT_ID(N'[production].[operator_instructions]'))
ALTER TABLE [production].[operator_instructions] CHECK CONSTRAINT [FK_operator_instructions_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_operator_instructions_die_id]') AND parent_object_id = OBJECT_ID(N'[production].[operator_instructions]'))
ALTER TABLE [production].[operator_instructions]  WITH CHECK ADD  CONSTRAINT [FK_operator_instructions_die_id] FOREIGN KEY([die_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_operator_instructions_die_id]') AND parent_object_id = OBJECT_ID(N'[production].[operator_instructions]'))
ALTER TABLE [production].[operator_instructions] CHECK CONSTRAINT [FK_operator_instructions_die_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_operator_instructions_machine_id]') AND parent_object_id = OBJECT_ID(N'[production].[operator_instructions]'))
ALTER TABLE [production].[operator_instructions]  WITH CHECK ADD  CONSTRAINT [FK_operator_instructions_machine_id] FOREIGN KEY([machine_id])
REFERENCES [master].[machines] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_operator_instructions_machine_id]') AND parent_object_id = OBJECT_ID(N'[production].[operator_instructions]'))
ALTER TABLE [production].[operator_instructions] CHECK CONSTRAINT [FK_operator_instructions_machine_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_operator_instructions_product_id]') AND parent_object_id = OBJECT_ID(N'[production].[operator_instructions]'))
ALTER TABLE [production].[operator_instructions]  WITH CHECK ADD  CONSTRAINT [FK_operator_instructions_product_id] FOREIGN KEY([product_id])
REFERENCES [engineering].[products] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_operator_instructions_product_id]') AND parent_object_id = OBJECT_ID(N'[production].[operator_instructions]'))
ALTER TABLE [production].[operator_instructions] CHECK CONSTRAINT [FK_operator_instructions_product_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[ck_oi_type]') AND parent_object_id = OBJECT_ID(N'[production].[operator_instructions]'))
ALTER TABLE [production].[operator_instructions]  WITH CHECK ADD  CONSTRAINT [ck_oi_type] CHECK  (([instruction_type]='packaging' OR [instruction_type]='maintenance' OR [instruction_type]='lubrication' OR [instruction_type]='emergency' OR [instruction_type]='shutdown' OR [instruction_type]='changeover' OR [instruction_type]='safety' OR [instruction_type]='quality_check' OR [instruction_type]='operation' OR [instruction_type]='setup'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[ck_oi_type]') AND parent_object_id = OBJECT_ID(N'[production].[operator_instructions]'))
ALTER TABLE [production].[operator_instructions] CHECK CONSTRAINT [ck_oi_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[tr_operator_instructions_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [production].[tr_operator_instructions_audit] ON [production].[operator_instructions] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''operator_instructions'', @op, SYSTEM_USER, ''production'';
END' 
GO
ALTER TABLE [production].[operator_instructions] ENABLE TRIGGER [tr_operator_instructions_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[TR_operator_instructions_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [production].[TR_operator_instructions_modified_at] ON [production].[operator_instructions] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [production].[operator_instructions] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [production].[operator_instructions] ENABLE TRIGGER [TR_operator_instructions_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[trg_audit_production_operator_instructions]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_production_operator_instructions] ON [production].[operator_instructions]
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
                    ''production.operator_instructions'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [production].[operator_instructions] ENABLE TRIGGER [trg_audit_production_operator_instructions]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[operator_machine_sessions]') AND type in (N'U'))
BEGIN
CREATE TABLE [production].[operator_machine_sessions](
	[id] [uniqueidentifier] NOT NULL,
	[operator_id] [uniqueidentifier] NOT NULL,
	[machine_id] [uniqueidentifier] NOT NULL,
	[role] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[wo_id] [uniqueidentifier] NULL,
	[of_id] [uniqueidentifier] NULL,
	[run_id] [uniqueidentifier] NULL,
	[started_at] [datetime2](7) NOT NULL,
	[ended_at] [datetime2](7) NULL,
	[duration_minutes]  AS (datediff(minute,[started_at],isnull([ended_at],sysutcdatetime()))),
	[cost_allocation_pct] [decimal](5, 2) NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[machine_rate_history_id] [uniqueidentifier] NULL,
	[operator_checkin_at] [datetime2](7) NULL,
	[operator_checkout_at] [datetime2](7) NULL,
	[machine_start_at] [datetime2](7) NULL,
	[machine_end_at] [datetime2](7) NULL,
	[plc_signal_source] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[signal_authoritative] [bit] NOT NULL,
	[setup_seconds]  AS (case when [machine_start_at] IS NULL OR [operator_checkin_at] IS NULL then NULL when [machine_start_at]<[operator_checkin_at] then (0) else datediff(second,[operator_checkin_at],[machine_start_at]) end) PERSISTED,
	[productive_seconds]  AS (case when [machine_start_at] IS NULL OR [machine_end_at] IS NULL then NULL when [machine_end_at]<[machine_start_at] then (0) else datediff(second,[machine_start_at],[machine_end_at]) end) PERSISTED,
	[idle_seconds]  AS (case when [operator_checkout_at] IS NULL then NULL when [machine_end_at] IS NULL then NULL when [operator_checkout_at]<[machine_end_at] then (0) else datediff(second,[machine_end_at],[operator_checkout_at]) end) PERSISTED,
	[total_session_seconds]  AS (case when [operator_checkin_at] IS NULL then NULL else datediff(second,[operator_checkin_at],isnull([operator_checkout_at],sysutcdatetime())) end),
	[last_heartbeat_at] [datetime2](7) NULL,
	[heartbeat_timeout_seconds] [int] NOT NULL,
	[is_zombie] [bit] NOT NULL,
	[zombie_detected_at] [datetime2](7) NULL,
	[zombie_closed_by_system] [bit] NOT NULL,
	[checkout_reason_id] [uniqueidentifier] NULL,
	[cnc_program_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[cnc_program_version] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[cnc_program_checksum] [char](64) COLLATE Modern_Spanish_CI_AS NULL,
	[material_lot_id] [uniqueidentifier] NULL,
	[parts_produced_count] [int] NULL,
	[parts_scrap_count] [int] NULL,
	[is_training_session] [bit] NOT NULL,
	[is_disputed] [bit] NOT NULL,
	[dispute_reason] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NULL,
	[disputed_by] [uniqueidentifier] NULL,
	[disputed_at] [datetime2](7) NULL,
	[work_request_id] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[segment_response_id] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[production_event_type] [nvarchar](40) COLLATE Modern_Spanish_CI_AS NULL,
	[time_segments_json] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[primary_time_category] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[energy_kwh_consumed] [decimal](10, 3) NULL,
	[co2_kg_estimated] [decimal](10, 3) NULL,
	[department_id] [uniqueidentifier] NULL,
	[checkout_notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[root_cause_analysis_id] [uniqueidentifier] NULL,
	[data_quality_flag] [tinyint] NOT NULL,
	[adoption_period_marker] [bit] NOT NULL,
	[dst_offset] [smallint] NOT NULL,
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
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[operator_machine_sessions]') AND name = N'idx_FK_production_operator_machine_sessions_company')
CREATE NONCLUSTERED INDEX [idx_FK_production_operator_machine_sessions_company] ON [production].[operator_machine_sessions]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[operator_machine_sessions]') AND name = N'IX_oms_checkout_reason_id')
CREATE NONCLUSTERED INDEX [IX_oms_checkout_reason_id] ON [production].[operator_machine_sessions]
(
	[checkout_reason_id] ASC
)
WHERE ([checkout_reason_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[operator_machine_sessions]') AND name = N'IX_oms_disputed')
CREATE NONCLUSTERED INDEX [IX_oms_disputed] ON [production].[operator_machine_sessions]
(
	[is_disputed] ASC
)
WHERE ([is_disputed]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[operator_machine_sessions]') AND name = N'IX_oms_machine_active')
CREATE NONCLUSTERED INDEX [IX_oms_machine_active] ON [production].[operator_machine_sessions]
(
	[machine_id] ASC,
	[is_active] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[operator_machine_sessions]') AND name = N'IX_oms_material_lot')
CREATE NONCLUSTERED INDEX [IX_oms_material_lot] ON [production].[operator_machine_sessions]
(
	[material_lot_id] ASC
)
WHERE ([material_lot_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[operator_machine_sessions]') AND name = N'IX_oms_operator_active')
CREATE NONCLUSTERED INDEX [IX_oms_operator_active] ON [production].[operator_machine_sessions]
(
	[operator_id] ASC,
	[is_active] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[operator_machine_sessions]') AND name = N'IX_oms_training')
CREATE NONCLUSTERED INDEX [IX_oms_training] ON [production].[operator_machine_sessions]
(
	[is_training_session] ASC
)
WHERE ([is_training_session]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[operator_machine_sessions]') AND name = N'IX_operator_machine_sessions_department_id_fk')
CREATE NONCLUSTERED INDEX [IX_operator_machine_sessions_department_id_fk] ON [production].[operator_machine_sessions]
(
	[department_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[operator_machine_sessions]') AND name = N'IX_operator_machine_sessions_disputed_by_fk')
CREATE NONCLUSTERED INDEX [IX_operator_machine_sessions_disputed_by_fk] ON [production].[operator_machine_sessions]
(
	[disputed_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[operator_machine_sessions]') AND name = N'IX_operator_machine_sessions_machine_rate_history_id_fk')
CREATE NONCLUSTERED INDEX [IX_operator_machine_sessions_machine_rate_history_id_fk] ON [production].[operator_machine_sessions]
(
	[machine_rate_history_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[operator_machine_sessions]') AND name = N'IX_operator_machine_sessions_of_id_fk')
CREATE NONCLUSTERED INDEX [IX_operator_machine_sessions_of_id_fk] ON [production].[operator_machine_sessions]
(
	[of_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[operator_machine_sessions]') AND name = N'IX_operator_machine_sessions_wo_id_fk')
CREATE NONCLUSTERED INDEX [IX_operator_machine_sessions_wo_id_fk] ON [production].[operator_machine_sessions]
(
	[wo_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[operator_machine_sessions]') AND name = N'IX_production_operator_machine_sessions_started_at_part')
CREATE NONCLUSTERED INDEX [IX_production_operator_machine_sessions_started_at_part] ON [production].[operator_machine_sessions]
(
	[started_at] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PS_monthly_primary]([started_at])
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__operator_mac__id__50FC9AD9]') AND type = 'D')
BEGIN
ALTER TABLE [production].[operator_machine_sessions] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__operator_m__role__52E4E34B]') AND type = 'D')
BEGIN
ALTER TABLE [production].[operator_machine_sessions] ADD  DEFAULT ('primary') FOR [role]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__operator___start__53D90784]') AND type = 'D')
BEGIN
ALTER TABLE [production].[operator_machine_sessions] ADD  DEFAULT (sysutcdatetime()) FOR [started_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__operator___cost___54CD2BBD]') AND type = 'D')
BEGIN
ALTER TABLE [production].[operator_machine_sessions] ADD  DEFAULT ((100.00)) FOR [cost_allocation_pct]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__operator___is_ac__55C14FF6]') AND type = 'D')
BEGIN
ALTER TABLE [production].[operator_machine_sessions] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__operator___creat__7228847A]') AND type = 'D')
BEGIN
ALTER TABLE [production].[operator_machine_sessions] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__operator___modif__5E63199D]') AND type = 'D')
BEGIN
ALTER TABLE [production].[operator_machine_sessions] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__operator___signa__497D0B50]') AND type = 'D')
BEGIN
ALTER TABLE [production].[operator_machine_sessions] ADD  DEFAULT ((0)) FOR [signal_authoritative]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__operator___heart__57CB2AA7]') AND type = 'D')
BEGIN
ALTER TABLE [production].[operator_machine_sessions] ADD  DEFAULT ((30)) FOR [heartbeat_timeout_seconds]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__operator___is_zo__58BF4EE0]') AND type = 'D')
BEGIN
ALTER TABLE [production].[operator_machine_sessions] ADD  DEFAULT ((0)) FOR [is_zombie]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__operator___zombi__59B37319]') AND type = 'D')
BEGIN
ALTER TABLE [production].[operator_machine_sessions] ADD  DEFAULT ((0)) FOR [zombie_closed_by_system]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF_oms_training]') AND type = 'D')
BEGIN
ALTER TABLE [production].[operator_machine_sessions] ADD  CONSTRAINT [DF_oms_training]  DEFAULT ((0)) FOR [is_training_session]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF_oms_disputed]') AND type = 'D')
BEGIN
ALTER TABLE [production].[operator_machine_sessions] ADD  CONSTRAINT [DF_oms_disputed]  DEFAULT ((0)) FOR [is_disputed]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF_oms_data_quality_flag]') AND type = 'D')
BEGIN
ALTER TABLE [production].[operator_machine_sessions] ADD  CONSTRAINT [DF_oms_data_quality_flag]  DEFAULT ((0)) FOR [data_quality_flag]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF_oms_adoption_marker]') AND type = 'D')
BEGIN
ALTER TABLE [production].[operator_machine_sessions] ADD  CONSTRAINT [DF_oms_adoption_marker]  DEFAULT ((0)) FOR [adoption_period_marker]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF_oms_dst_offset]') AND type = 'D')
BEGIN
ALTER TABLE [production].[operator_machine_sessions] ADD  CONSTRAINT [DF_oms_dst_offset]  DEFAULT ((0)) FOR [dst_offset]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__operator___is_de__5154CDF0]') AND type = 'D')
BEGIN
ALTER TABLE [production].[operator_machine_sessions] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_oms_checkout_reason]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions]  WITH CHECK ADD  CONSTRAINT [FK_oms_checkout_reason] FOREIGN KEY([checkout_reason_id])
REFERENCES [production].[checkout_reason_codes] ([id])
ON DELETE SET NULL
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_oms_checkout_reason]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions] CHECK CONSTRAINT [FK_oms_checkout_reason]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_oms_department]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions]  WITH CHECK ADD  CONSTRAINT [FK_oms_department] FOREIGN KEY([department_id])
REFERENCES [master].[departments] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_oms_department]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions] CHECK CONSTRAINT [FK_oms_department]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_oms_disputed_by]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions]  WITH CHECK ADD  CONSTRAINT [FK_oms_disputed_by] FOREIGN KEY([disputed_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_oms_disputed_by]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions] CHECK CONSTRAINT [FK_oms_disputed_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_oms_material_lot]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions]  WITH CHECK ADD  CONSTRAINT [FK_oms_material_lot] FOREIGN KEY([material_lot_id])
REFERENCES [materials].[material_lots] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_oms_material_lot]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions] CHECK CONSTRAINT [FK_oms_material_lot]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_oms_rate_snapshot]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions]  WITH CHECK ADD  CONSTRAINT [FK_oms_rate_snapshot] FOREIGN KEY([machine_rate_history_id])
REFERENCES [master].[machine_rate_history] ([id])
ON DELETE SET NULL
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_oms_rate_snapshot]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions] CHECK CONSTRAINT [FK_oms_rate_snapshot]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_operator_machine_sessions_machine_id]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions]  WITH CHECK ADD  CONSTRAINT [FK_operator_machine_sessions_machine_id] FOREIGN KEY([machine_id])
REFERENCES [master].[machines] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_operator_machine_sessions_machine_id]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions] CHECK CONSTRAINT [FK_operator_machine_sessions_machine_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_operator_machine_sessions_of_id_to_manufacturing_orders]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions]  WITH CHECK ADD  CONSTRAINT [FK_operator_machine_sessions_of_id_to_manufacturing_orders] FOREIGN KEY([of_id])
REFERENCES [maintenance].[manufacturing_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_operator_machine_sessions_of_id_to_manufacturing_orders]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions] CHECK CONSTRAINT [FK_operator_machine_sessions_of_id_to_manufacturing_orders]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_operator_machine_sessions_operator_id]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions]  WITH CHECK ADD  CONSTRAINT [FK_operator_machine_sessions_operator_id] FOREIGN KEY([operator_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_operator_machine_sessions_operator_id]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions] CHECK CONSTRAINT [FK_operator_machine_sessions_operator_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_operator_machine_sessions_wo_id]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions]  WITH CHECK ADD  CONSTRAINT [FK_operator_machine_sessions_wo_id] FOREIGN KEY([wo_id])
REFERENCES [maintenance].[work_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_operator_machine_sessions_wo_id]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions] CHECK CONSTRAINT [FK_operator_machine_sessions_wo_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_production_operator_machine_sessions_company]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions]  WITH CHECK ADD  CONSTRAINT [FK_production_operator_machine_sessions_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_production_operator_machine_sessions_company]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions] CHECK CONSTRAINT [FK_production_operator_machine_sessions_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CHK_production_operator_machine_sessions_cost_allocation_pct_nn]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions]  WITH CHECK ADD  CONSTRAINT [CHK_production_operator_machine_sessions_cost_allocation_pct_nn] CHECK  (([cost_allocation_pct]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CHK_production_operator_machine_sessions_cost_allocation_pct_nn]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions] CHECK CONSTRAINT [CHK_production_operator_machine_sessions_cost_allocation_pct_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_oms_checkout_gte_checkin]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions]  WITH CHECK ADD  CONSTRAINT [CK_oms_checkout_gte_checkin] CHECK  (([operator_checkout_at] IS NULL OR [operator_checkin_at] IS NULL OR [operator_checkout_at]>=[operator_checkin_at]))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_oms_checkout_gte_checkin]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions] CHECK CONSTRAINT [CK_oms_checkout_gte_checkin]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_oms_co2]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions]  WITH CHECK ADD  CONSTRAINT [CK_oms_co2] CHECK  (([co2_kg_estimated]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_oms_co2]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions] CHECK CONSTRAINT [CK_oms_co2]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_oms_dq_flag]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions]  WITH CHECK ADD  CONSTRAINT [CK_oms_dq_flag] CHECK  (([data_quality_flag]>=(0) AND [data_quality_flag]<=(3)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_oms_dq_flag]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions] CHECK CONSTRAINT [CK_oms_dq_flag]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_oms_dst_offset]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions]  WITH CHECK ADD  CONSTRAINT [CK_oms_dst_offset] CHECK  (([dst_offset]>=(-840) AND [dst_offset]<=(840)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_oms_dst_offset]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions] CHECK CONSTRAINT [CK_oms_dst_offset]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_oms_event_type]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions]  WITH CHECK ADD  CONSTRAINT [CK_oms_event_type] CHECK  (([production_event_type] IS NULL OR ([production_event_type]='personnel_actual' OR [production_event_type]='equipment_actual' OR [production_event_type]='produced_actual' OR [production_event_type]='consumed_actual' OR [production_event_type]='production_response')))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_oms_event_type]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions] CHECK CONSTRAINT [CK_oms_event_type]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_oms_kwh]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions]  WITH CHECK ADD  CONSTRAINT [CK_oms_kwh] CHECK  (([energy_kwh_consumed]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_oms_kwh]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions] CHECK CONSTRAINT [CK_oms_kwh]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_oms_machine_end_gte_start]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions]  WITH CHECK ADD  CONSTRAINT [CK_oms_machine_end_gte_start] CHECK  (([machine_end_at] IS NULL OR [machine_start_at] IS NULL OR [machine_end_at]>=[machine_start_at]))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_oms_machine_end_gte_start]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions] CHECK CONSTRAINT [CK_oms_machine_end_gte_start]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_oms_machine_start_gte_checkin]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions]  WITH CHECK ADD  CONSTRAINT [CK_oms_machine_start_gte_checkin] CHECK  (([machine_start_at] IS NULL OR [operator_checkin_at] IS NULL OR [machine_start_at]>=[operator_checkin_at]))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_oms_machine_start_gte_checkin]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions] CHECK CONSTRAINT [CK_oms_machine_start_gte_checkin]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_oms_parts_count]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions]  WITH CHECK ADD  CONSTRAINT [CK_oms_parts_count] CHECK  (([parts_produced_count]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_oms_parts_count]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions] CHECK CONSTRAINT [CK_oms_parts_count]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_oms_parts_scrap]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions]  WITH CHECK ADD  CONSTRAINT [CK_oms_parts_scrap] CHECK  (([parts_scrap_count]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_oms_parts_scrap]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions] CHECK CONSTRAINT [CK_oms_parts_scrap]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_oms_role]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions]  WITH CHECK ADD  CONSTRAINT [CK_oms_role] CHECK  (([role]='secondary' OR [role]='monitoring' OR [role]='primary'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_oms_role]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions] CHECK CONSTRAINT [CK_oms_role]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_oms_time_cat]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions]  WITH CHECK ADD  CONSTRAINT [CK_oms_time_cat] CHECK  (([primary_time_category] IS NULL OR ([primary_time_category]='other' OR [primary_time_category]='training' OR [primary_time_category]='pause' OR [primary_time_category]='five_s' OR [primary_time_category]='maintenance' OR [primary_time_category]='setup' OR [primary_time_category]='production')))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_oms_time_cat]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions] CHECK CONSTRAINT [CK_oms_time_cat]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_oms_time_seg_json]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions]  WITH CHECK ADD  CONSTRAINT [CK_oms_time_seg_json] CHECK  (([time_segments_json] IS NULL OR isjson([time_segments_json])=(1)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_oms_time_seg_json]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions] CHECK CONSTRAINT [CK_oms_time_seg_json]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_operator_machine_sessions_heartbeat_timeout_seconds_nonneg]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions]  WITH CHECK ADD  CONSTRAINT [CK_operator_machine_sessions_heartbeat_timeout_seconds_nonneg] CHECK  (([heartbeat_timeout_seconds] IS NULL OR [heartbeat_timeout_seconds]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_operator_machine_sessions_heartbeat_timeout_seconds_nonneg]') AND parent_object_id = OBJECT_ID(N'[production].[operator_machine_sessions]'))
ALTER TABLE [production].[operator_machine_sessions] CHECK CONSTRAINT [CK_operator_machine_sessions_heartbeat_timeout_seconds_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[tr_operator_machine_sessions_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [production].[tr_operator_machine_sessions_audit] ON [production].[operator_machine_sessions]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''operator_machine_sessions'', @id, @op, SYSTEM_USER, N''production'')
        END' 
GO
ALTER TABLE [production].[operator_machine_sessions] ENABLE TRIGGER [tr_operator_machine_sessions_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[TR_operator_machine_sessions_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [production].[TR_operator_machine_sessions_modified_at] ON [production].[operator_machine_sessions] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [production].[operator_machine_sessions] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [production].[operator_machine_sessions] ENABLE TRIGGER [TR_operator_machine_sessions_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[trg_audit_production_operator_machine_sessions]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_production_operator_machine_sessions] ON [production].[operator_machine_sessions]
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
                    ''production.operator_machine_sessions'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [production].[operator_machine_sessions] ENABLE TRIGGER [trg_audit_production_operator_machine_sessions]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[trg_oms_block_machine_acr_pending]'))
EXEC dbo.sp_executesql @statement = N'
CREATE TRIGGER [production].[trg_oms_block_machine_acr_pending]
ON [production].[operator_machine_sessions]
AFTER INSERT
AS
/*
  Trigger  : trg_oms_block_machine_acr_pending
  Evento   : AFTER INSERT en production.operator_machine_sessions
  Proposito: Implementar el BLOQUEO de reinicio de maquina cuando existe un
             ACR (Analisis de Causa Raiz) pendiente en la sesion anterior
             de esa maquina (Biblia Mecanizados Â§7).
  Bypass   : SESSION_CONTEXT(N''security_level'') >= 5 (nivel supervisor+).
             El bypass queda registrado en maintenance.audit_ledger.
  Recreado en: V234 (fix RAISERROR multi-linea)
*/
BEGIN
    SET NOCOUNT ON;

    DECLARE @security_level INT
          = CAST(ISNULL(SESSION_CONTEXT(N''security_level''), 0) AS INT);

    DECLARE @new_session_id  UNIQUEIDENTIFIER;
    DECLARE @machine_id      UNIQUEIDENTIFIER;
    DECLARE @operator_id     UNIQUEIDENTIFIER;
    DECLARE @company_id_ins  UNIQUEIDENTIFIER;

    DECLARE @prev_session_id   UNIQUEIDENTIFIER;
    DECLARE @prev_ended_at     DATETIME2;
    DECLARE @prev_reason_code  NVARCHAR(20);
    DECLARE @prev_reason_label NVARCHAR(200);
    DECLARE @machine_name      NVARCHAR(300);
    DECLARE @msg_blk           NVARCHAR(2000);

    -- Cursor sobre filas insertadas (soporta batch insert)
    DECLARE cur_inserted CURSOR LOCAL FAST_FORWARD FOR
        SELECT i.id, i.machine_id, i.operator_id, i.company_id
        FROM   inserted i;

    OPEN cur_inserted;
    FETCH NEXT FROM cur_inserted
        INTO @new_session_id, @machine_id, @operator_id, @company_id_ins;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        SET @prev_session_id = NULL;

        -- Buscar la sesion anterior cerrada de la misma maquina con ACR pendiente
        SELECT TOP 1
            @prev_session_id   = oms.id,
            @prev_ended_at     = oms.ended_at,
            @prev_reason_code  = crc.code,
            @prev_reason_label = crc.label
        FROM   production.operator_machine_sessions oms
        INNER JOIN production.checkout_reason_codes crc
               ON crc.id = oms.checkout_reason_id
        WHERE  oms.machine_id             = @machine_id
          AND  oms.ended_at               IS NOT NULL
          AND  oms.id                     <> @new_session_id
          AND  crc.requires_root_cause    = 1
          AND  oms.root_cause_analysis_id IS NULL
        ORDER BY oms.ended_at DESC;

        IF @prev_session_id IS NOT NULL
        BEGIN
            -- Obtener nombre de maquina para el mensaje
            -- VERIFICADO: columna name en master.machines
            SELECT @machine_name = ISNULL(m.name, CAST(@machine_id AS NVARCHAR(36)))
            FROM   master.machines m
            WHERE  m.id = @machine_id;

            IF @security_level >= 5
            BEGIN
                -- --------------------------------------------------------
                -- BYPASS AUTORIZADO: registrar en maintenance.audit_ledger
                -- VERIFICADO: columnas canonicas
                -- --------------------------------------------------------
                BEGIN TRY
                    INSERT INTO maintenance.audit_ledger (
                        table_name, record_id, action, new_values, performed_by,
                        performed_at, company_id, is_active, created_at, modified_at
                    )
                    VALUES (
                        N''production.operator_machine_sessions'',
                        @new_session_id,
                        N''ACR_BLOCK_BYPASSED_BY_SECURITY_LEVEL'',
                        CONCAT(
                            N''{"machine":"'',        @machine_name,
                            N''","prev_session_id":"'', CAST(@prev_session_id AS NVARCHAR(36)),
                            N''","prev_ended_at":"'',   CONVERT(NVARCHAR(30), @prev_ended_at, 126),
                            N''","reason_code":"'',     @prev_reason_code,
                            N''","security_level":'',   CAST(@security_level AS NVARCHAR(5)),
                            N''}''
                        ),
                        ISNULL(@operator_id,
                               CAST(''00000000-0000-0000-0000-000000000000'' AS UNIQUEIDENTIFIER)),
                        SYSUTCDATETIME(),
                        @company_id_ins,
                        1,
                        SYSUTCDATETIME(),
                        SYSUTCDATETIME()
                    );
                END TRY
                BEGIN CATCH
                    PRINT N''ADVERTENCIA: Fallo al registrar bypass ACR en maintenance.audit_ledger: ''
                          + ERROR_MESSAGE();
                END CATCH;
            END
            ELSE
            BEGIN
                -- --------------------------------------------------------
                -- BLOQUEO EFECTIVO: construir @msg_blk y luego RAISERROR
                -- FIX: variable @msg_blk construida con CONCAT ANTES del RAISERROR
                -- --------------------------------------------------------
                CLOSE     cur_inserted;
                DEALLOCATE cur_inserted;

                -- FIX: CONCAT en una asignacion de variable, no como argumento de RAISERROR
                SET @msg_blk = CONCAT(
                    N''MAQUINA BLOQUEADA POR ACR PENDIENTE. '',
                    N''Maquina: "'', @machine_name, N''". '',
                    N''Ultimo cierre: '', CONVERT(NVARCHAR(30), @prev_ended_at, 126), N''. '',
                    N''Motivo: '', @prev_reason_code, N'' - '', @prev_reason_label, N''. '',
                    N''Resolver el Analisis de Causa Raiz antes de iniciar nueva sesion. '',
                    N''Supervisores con security_level >= 5 pueden hacer bypass con registro obligatorio.''
                );

                RAISERROR(@msg_blk, 16, 1);
                ROLLBACK TRANSACTION;
                RETURN;
            END
        END

        FETCH NEXT FROM cur_inserted
            INTO @new_session_id, @machine_id, @operator_id, @company_id_ins;
    END

    CLOSE     cur_inserted;
    DEALLOCATE cur_inserted;
END;
' 
GO
ALTER TABLE [production].[operator_machine_sessions] ENABLE TRIGGER [trg_oms_block_machine_acr_pending]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[trg_oms_checkout_reason_enforcement]'))
EXEC dbo.sp_executesql @statement = N'
CREATE TRIGGER [production].[trg_oms_checkout_reason_enforcement]
ON [production].[operator_machine_sessions]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- ----------------------------------------------------------------
    -- REGLA 1 (siempre, no solo cuando ended_at cambia):
    -- Bloquear cualquier UPDATE que deje la sesion con ended_at NOT NULL
    -- pero checkout_reason_id NULL.
    -- Cubre: cierre sin motivo + borrado manual de checkout_reason_id.
    -- ----------------------------------------------------------------
    IF EXISTS (
        SELECT 1
        FROM inserted i
        WHERE i.ended_at IS NOT NULL
          AND i.checkout_reason_id IS NULL
    )
    BEGIN
        -- FIX: RAISERROR en una sola linea
        RAISERROR(N''No se puede dejar una sesion cerrada sin motivo de cierre (checkout_reason_id). Use NORMAL_END para cierres de jornada normales.'', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END

    -- ----------------------------------------------------------------
    -- REGLA 2: Si el motivo exige ACR y no tiene ACR -> alerta en
    -- maintenance.audit_ledger. No bloquea, solo registra.
    -- VERIFICADO: columnas canonicas de maintenance.audit_ledger.
    -- ----------------------------------------------------------------
    BEGIN TRY
        INSERT INTO maintenance.audit_ledger (
            table_name, record_id, action, new_values, performed_by,
            performed_at, company_id, is_active, created_at, modified_at
        )
        SELECT
            N''production.operator_machine_sessions'',
            i.id,
            N''CHECKOUT_REASON_REQUIRES_ACR_PENDING'',
            CONCAT(
                N''{"checkout_reason_id":"'',   CAST(i.checkout_reason_id AS NVARCHAR(36)),
                N''","reason_code":"'',          crc.code,
                N''","machine_id":"'',           CAST(i.machine_id        AS NVARCHAR(36)),
                N''","operator_id":"'',          ISNULL(CAST(i.operator_id AS NVARCHAR(36)), N''null''),
                N''","ended_at":"'',             ISNULL(CONVERT(NVARCHAR(30), i.ended_at, 126), N''null''),
                N''"}''
            ),
            ISNULL(i.operator_id,
                   CAST(''00000000-0000-0000-0000-000000000000'' AS UNIQUEIDENTIFIER)),
            SYSUTCDATETIME(),
            i.company_id,
            1,
            SYSUTCDATETIME(),
            SYSUTCDATETIME()
        FROM inserted i
        INNER JOIN deleted d ON d.id = i.id
        INNER JOIN production.checkout_reason_codes crc
               ON crc.id = i.checkout_reason_id
        WHERE i.ended_at IS NOT NULL
          AND crc.requires_root_cause = 1
          AND i.root_cause_analysis_id IS NULL;
    END TRY
    BEGIN CATCH
        -- El fallo en la alerta no aborta el cierre de sesion
        PRINT N''ADVERTENCIA: Fallo al registrar alerta ACR en maintenance.audit_ledger: ''
              + ERROR_MESSAGE();
    END CATCH;

    -- ----------------------------------------------------------------
    -- REGLA 3: Si el motivo genera senal predictiva â†’
    -- INSERT en production.predictive_signals_queue.
    -- ----------------------------------------------------------------
    BEGIN TRY
        INSERT INTO production.predictive_signals_queue (
            session_id,
            reason_code_id,
            machine_id,
            signal_timestamp,
            notes
        )
        SELECT
            i.id,
            i.checkout_reason_id,
            i.machine_id,
            i.ended_at,
            CONCAT(
                N''Senal predictiva generada al cerrar sesion. '',
                N''Codigo: '',    crc.code,
                N'' | Categoria: '', crc.category,
                N'' | Severidad: '', CAST(crc.severity AS NVARCHAR(2))
            )
        FROM inserted i
        INNER JOIN deleted d ON d.id = i.id
        INNER JOIN production.checkout_reason_codes crc
               ON crc.id = i.checkout_reason_id
        WHERE i.ended_at IS NOT NULL
          AND crc.generates_predictive_signal = 1;
    END TRY
    BEGIN CATCH
        -- No bloqueante: la senal predictiva es un enriquecimiento
        PRINT N''ADVERTENCIA: Fallo al encolar senal predictiva: '' + ERROR_MESSAGE();
    END CATCH;
END;
' 
GO
ALTER TABLE [production].[operator_machine_sessions] ENABLE TRIGGER [trg_oms_checkout_reason_enforcement]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[trg_oms_iluo_check]'))
EXEC dbo.sp_executesql @statement = N'
CREATE TRIGGER [production].[trg_oms_iluo_check]
ON [production].[operator_machine_sessions]
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    -- -----------------------------------------------------------------------
    -- Leer contexto de sesion con proteccion frente a NULL.
    -- Bypass SOLO si security_level >= 5 Y bypass_reason esta presente.
    -- -----------------------------------------------------------------------
    DECLARE @security_level INT =
        CAST(ISNULL(SESSION_CONTEXT(N''security_level''), N''0'') AS INT);

    DECLARE @bypass_reason NVARCHAR(500) =
        CAST(SESSION_CONTEXT(N''bypass_reason'') AS NVARCHAR(500));

    IF @security_level >= 5 AND @bypass_reason IS NULL
    BEGIN
        -- FIX: RAISERROR en una sola linea
        RAISERROR(N''Bypass de ILUO requiere SESSION_CONTEXT(''''bypass_reason''''). Establezca el motivo antes de la operacion.'', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END

    -- -----------------------------------------------------------------------
    -- Identificar violaciones en modo set-based (sin cursor).
    -- VERIFICADO: first_name + last_name (no full_name), asset_code (no machine_code).
    -- Solo procesar filas con requisito generico configurado (mir.id IS NOT NULL).
    -- -----------------------------------------------------------------------
    ;WITH violaciones AS (
        SELECT
            i.id                                                             AS session_id,
            i.operator_id,
            i.machine_id,
            i.company_id                                                     AS session_company_id,
            -- VERIFICADO: box00_adn.staff no tiene full_name
            s.first_name + N'' '' + s.last_name                               AS operario_nombre,
            m.name                                                           AS maquina_nombre,
            -- VERIFICADO: columna real es asset_code
            m.asset_code                                                     AS maquina_codigo,
            mir.minimum_level                                                AS nivel_requerido
        FROM inserted                                    AS i
        INNER JOIN box00_adn.staff                       AS s   ON s.id  = i.operator_id
        INNER JOIN master.machines                       AS m   ON m.id  = i.machine_id
        LEFT  JOIN master.machine_iluo_requirements      AS mir ON mir.machine_id     = i.machine_id
                                                               AND mir.phase_type_id IS NULL
        WHERE mir.id IS NOT NULL
          AND dbo.fn_check_operator_iluo(i.operator_id, i.machine_id, NULL) = 0
    )
    SELECT *
    INTO #violaciones_ins
    FROM violaciones;

    IF EXISTS (SELECT 1 FROM #violaciones_ins)
    BEGIN
        -- ===================================================================
        -- RAMA A: Bypass autorizado por administrador con motivo documentado
        -- ===================================================================
        IF @security_level >= 5 AND @bypass_reason IS NOT NULL
        BEGIN
            -- Auditar cada violacion bypasseada en maintenance.audit_ledger
            INSERT INTO maintenance.audit_ledger (
                table_name, record_id, action, new_values, performed_by,
                performed_at, company_id, is_active, created_at, modified_at
            )
            SELECT
                N''production.operator_machine_sessions'',
                v.session_id,
                N''ILUO_BYPASS_BY_ADMIN'',
                N''{"operario":"''       + v.operario_nombre
                  + N''","maquina":"''      + v.maquina_nombre
                  + N''","asset_code":"''   + v.maquina_codigo
                  + N''","nivel_requerido":"'' + v.nivel_requerido
                  + N''","bypass_reason":"'' + @bypass_reason + N''"}'',
                ISNULL(CAST(SESSION_CONTEXT(N''user_id'') AS UNIQUEIDENTIFIER),
                       ''00000000-0000-0000-0000-000000000000''),
                SYSUTCDATETIME(),
                v.session_company_id,
                1,
                SYSUTCDATETIME(),
                SYSUTCDATETIME()
            FROM #violaciones_ins AS v;

            -- FIX: subconsulta no permitida en PRINT, usar variable
            DECLARE @cnt_bypassed_ins INT = (SELECT COUNT(*) FROM #violaciones_ins);
            DECLARE @msg_audit_ins NVARCHAR(500) = N''  [AUDIT] Bypass ILUO registrado en maintenance.audit_ledger para '' + CAST(@cnt_bypassed_ins AS NVARCHAR(10)) + N'' sesiones.'';
            PRINT @msg_audit_ins;
        END
        ELSE
        BEGIN
            -- ===============================================================
            -- RAMA B: Bloqueo â€” auditar intento y revertir transaccion
            -- ===============================================================

            -- Auditar el intento bloqueado en maintenance.audit_ledger
            INSERT INTO maintenance.audit_ledger (
                table_name, record_id, action, new_values, performed_by,
                performed_at, company_id, is_active, created_at, modified_at
            )
            SELECT
                N''production.operator_machine_sessions'',
                v.session_id,
                N''ILUO_BLOCKED'',
                N''{"operario":"''       + v.operario_nombre
                  + N''","maquina":"''         + v.maquina_nombre
                  + N''","asset_code":"''      + v.maquina_codigo
                  + N''","nivel_requerido":"'' + v.nivel_requerido + N''"}'',
                ISNULL(CAST(SESSION_CONTEXT(N''user_id'') AS UNIQUEIDENTIFIER),
                       ''00000000-0000-0000-0000-000000000000''),
                SYSUTCDATETIME(),
                v.session_company_id,
                1,
                SYSUTCDATETIME(),
                SYSUTCDATETIME()
            FROM #violaciones_ins AS v;

            -- FIX: construir mensaje ANTES del RAISERROR, no como argumento concatenado
            DECLARE @msg_iluo_ins NVARCHAR(2000) =
                N''BLOQUEADO POR ILUO. Operarios sin nivel requerido: ''
                + (
                    SELECT STRING_AGG(
                        v.operario_nombre
                        + N'' en maquina '' + v.maquina_nombre
                        + N'' ('' + v.maquina_codigo + N'')'',
                        N''; ''
                    )
                    FROM #violaciones_ins AS v
                  );
            SET @msg_iluo_ins = @msg_iluo_ins + N''. Contacte con RRHH para actualizar la cualificacion ILUO.'';

            DROP TABLE IF EXISTS #violaciones_ins;

            ROLLBACK TRANSACTION;
            RAISERROR(@msg_iluo_ins, 16, 1);
            RETURN;
        END
    END

    DROP TABLE IF EXISTS #violaciones_ins;
END;
' 
GO
ALTER TABLE [production].[operator_machine_sessions] ENABLE TRIGGER [trg_oms_iluo_check]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[trg_oms_iluo_check_update]'))
EXEC dbo.sp_executesql @statement = N'
CREATE TRIGGER [production].[trg_oms_iluo_check_update]
ON [production].[operator_machine_sessions]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- Ejecutar solo si operator_id fue modificado en alguna fila
    IF NOT UPDATE(operator_id)
        RETURN;

    -- -----------------------------------------------------------------------
    -- Contexto de sesion con proteccion frente a NULL
    -- -----------------------------------------------------------------------
    DECLARE @security_level INT =
        CAST(ISNULL(SESSION_CONTEXT(N''security_level''), N''0'') AS INT);

    DECLARE @bypass_reason NVARCHAR(500) =
        CAST(SESSION_CONTEXT(N''bypass_reason'') AS NVARCHAR(500));

    IF @security_level >= 5 AND @bypass_reason IS NULL
    BEGIN
        -- FIX: RAISERROR en una sola linea
        RAISERROR(N''Bypass de ILUO requiere SESSION_CONTEXT(''''bypass_reason''''). Establezca el motivo antes de la operacion.'', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END

    -- -----------------------------------------------------------------------
    -- Identificar filas donde operator_id cambio y violan ILUO (set-based).
    -- VERIFICADO: first_name + last_name (no full_name), asset_code (no machine_code).
    -- -----------------------------------------------------------------------
    ;WITH violaciones AS (
        SELECT
            i.id                                                              AS session_id,
            i.operator_id,
            i.machine_id,
            i.company_id                                                      AS session_company_id,
            -- VERIFICADO: no full_name
            s.first_name + N'' '' + s.last_name                                AS operario_nombre,
            m.name                                                            AS maquina_nombre,
            -- VERIFICADO: asset_code
            m.asset_code                                                      AS maquina_codigo,
            mir.minimum_level                                                 AS nivel_requerido
        FROM inserted                                     AS i
        INNER JOIN deleted                                AS d   ON d.id  = i.id
                                                               AND d.operator_id <> i.operator_id
        INNER JOIN box00_adn.staff                        AS s   ON s.id  = i.operator_id
        INNER JOIN master.machines                        AS m   ON m.id  = i.machine_id
        LEFT  JOIN master.machine_iluo_requirements       AS mir ON mir.machine_id     = i.machine_id
                                                                AND mir.phase_type_id IS NULL
        WHERE mir.id IS NOT NULL
          AND dbo.fn_check_operator_iluo(i.operator_id, i.machine_id, NULL) = 0
    )
    SELECT *
    INTO #violaciones_upd
    FROM violaciones;

    IF EXISTS (SELECT 1 FROM #violaciones_upd)
    BEGIN
        IF @security_level >= 5 AND @bypass_reason IS NOT NULL
        BEGIN
            -- Bypass autorizado: auditar en maintenance.audit_ledger
            INSERT INTO maintenance.audit_ledger (
                table_name, record_id, action, new_values, performed_by,
                performed_at, company_id, is_active, created_at, modified_at
            )
            SELECT
                N''production.operator_machine_sessions'',
                v.session_id,
                N''ILUO_BYPASS_BY_ADMIN'',
                N''{"operario":"''       + v.operario_nombre
                  + N''","maquina":"''         + v.maquina_nombre
                  + N''","asset_code":"''      + v.maquina_codigo
                  + N''","nivel_requerido":"'' + v.nivel_requerido
                  + N''","bypass_reason":"''   + @bypass_reason
                  + N''","origin":"UPDATE"}'',
                ISNULL(CAST(SESSION_CONTEXT(N''user_id'') AS UNIQUEIDENTIFIER),
                       ''00000000-0000-0000-0000-000000000000''),
                SYSUTCDATETIME(),
                v.session_company_id,
                1,
                SYSUTCDATETIME(),
                SYSUTCDATETIME()
            FROM #violaciones_upd AS v;
        END
        ELSE
        BEGIN
            -- Bloqueo: auditar y revertir
            INSERT INTO maintenance.audit_ledger (
                table_name, record_id, action, new_values, performed_by,
                performed_at, company_id, is_active, created_at, modified_at
            )
            SELECT
                N''production.operator_machine_sessions'',
                v.session_id,
                N''ILUO_BLOCKED'',
                N''{"operario":"''       + v.operario_nombre
                  + N''","maquina":"''         + v.maquina_nombre
                  + N''","asset_code":"''      + v.maquina_codigo
                  + N''","nivel_requerido":"'' + v.nivel_requerido
                  + N''","origin":"UPDATE"}'',
                ISNULL(CAST(SESSION_CONTEXT(N''user_id'') AS UNIQUEIDENTIFIER),
                       ''00000000-0000-0000-0000-000000000000''),
                SYSUTCDATETIME(),
                v.session_company_id,
                1,
                SYSUTCDATETIME(),
                SYSUTCDATETIME()
            FROM #violaciones_upd AS v;

            -- FIX: construir mensaje ANTES del RAISERROR
            DECLARE @msg_iluo_upd NVARCHAR(2000) =
                N''BLOQUEADO POR ILUO (UPDATE). Operarios sin nivel requerido: ''
                + (
                    SELECT STRING_AGG(
                        v.operario_nombre
                        + N'' en maquina '' + v.maquina_nombre
                        + N'' ('' + v.maquina_codigo + N'')'',
                        N''; ''
                    )
                    FROM #violaciones_upd AS v
                  );
            SET @msg_iluo_upd = @msg_iluo_upd + N''. Contacte con RRHH para actualizar la cualificacion ILUO.'';

            DROP TABLE IF EXISTS #violaciones_upd;

            ROLLBACK TRANSACTION;
            RAISERROR(@msg_iluo_upd, 16, 1);
            RETURN;
        END
    END

    DROP TABLE IF EXISTS #violaciones_upd;
END;
' 
GO
ALTER TABLE [production].[operator_machine_sessions] ENABLE TRIGGER [trg_oms_iluo_check_update]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[trg_oms_machine_start_delay_alert]'))
EXEC dbo.sp_executesql @statement = N'
CREATE TRIGGER [production].[trg_oms_machine_start_delay_alert]
ON [production].[operator_machine_sessions]
AFTER UPDATE
AS
/*
  Trigger  : trg_oms_machine_start_delay_alert
  Evento   : AFTER UPDATE en production.operator_machine_sessions
  Proposito: Detectar cuando machine_start_at se registra con mas de 5 min
             (300 segundos) de retraso respecto al fichaje del operario
             (operator_checkin_at). Si se detecta, inserta alerta WARNING
             en maintenance.audit_ledger para analisis de Mejora Continua.
  Nota     : Solo actua cuando machine_start_at pasa de NULL a NOT NULL
             (primera asignacion de senal PLC).
  Actualizado en: V230 (esquema verificado)
*/
BEGIN
    SET NOCOUNT ON;

    -- Guarda anti-recursividad
    IF TRIGGER_NESTLEVEL() > 1 RETURN;

    BEGIN TRY

        DECLARE @session_id   UNIQUEIDENTIFIER;
        DECLARE @user_id      UNIQUEIDENTIFIER;
        DECLARE @company_id   UNIQUEIDENTIFIER;
        DECLARE @json_details NVARCHAR(MAX);
        DECLARE @delay_secs   INT;

        -- Seleccionar la primera sesion con retraso > 5 min en este UPDATE
        -- (en insercion masiva procesaria la primera; para produccion real
        --  se deberia iterar, pero el caso habitual es row-by-row)
        SELECT TOP 1
            @session_id   = i.id,
            @user_id      = ISNULL(
                                i.operator_id,
                                CAST(''00000000-0000-0000-0000-000000000000'' AS UNIQUEIDENTIFIER)
                            ),
            @company_id   = i.company_id,
            @delay_secs   = DATEDIFF(SECOND, i.operator_checkin_at, i.machine_start_at),
            -- JSON con ISNULL para evitar cadenas rotas por valores NULL
            @json_details = CONCAT(
                N''{"session_id":"'',       CAST(i.id AS NVARCHAR(36)),
                N''","operator_id":"'',     ISNULL(CAST(i.operator_id  AS NVARCHAR(36)), N''null''),
                N''","machine_id":"'',      ISNULL(CAST(i.machine_id   AS NVARCHAR(36)), N''null''),
                N''","company_id":"'',      ISNULL(CAST(i.company_id   AS NVARCHAR(36)), N''null''),
                N''","operator_checkin_at":"'',
                    ISNULL(CONVERT(NVARCHAR(30), i.operator_checkin_at, 126), N''null''),
                N''","machine_start_at":"'',
                    ISNULL(CONVERT(NVARCHAR(30), i.machine_start_at,    126), N''null''),
                N''","delay_seconds":'',
                    ISNULL(CAST(DATEDIFF(SECOND, i.operator_checkin_at, i.machine_start_at) AS NVARCHAR(10)), N''null''),
                N''}''
            )
        FROM       inserted i
        INNER JOIN deleted  d ON d.id = i.id
        WHERE  d.machine_start_at       IS NULL         -- primera asignacion
          AND  i.machine_start_at       IS NOT NULL
          AND  i.operator_checkin_at    IS NOT NULL
          AND  DATEDIFF(SECOND, i.operator_checkin_at, i.machine_start_at) > 300;

        -- Solo registrar si se detecto retraso
        IF @session_id IS NOT NULL
        BEGIN
            INSERT INTO maintenance.audit_ledger (
                table_name,
                record_id,
                action,
                new_values,
                performed_by,
                performed_at,
                company_id,
                is_active,
                created_at,
                modified_at
            )
            VALUES (
                N''production.operator_machine_sessions'',
                @session_id,
                N''MACHINE_START_DELAY_ALERT'',
                @json_details,
                ISNULL(@user_id, CAST(''00000000-0000-0000-0000-000000000000'' AS UNIQUEIDENTIFIER)),
                SYSUTCDATETIME(),
                @company_id,
                1,
                SYSUTCDATETIME(),
                SYSUTCDATETIME()
            );
        END

    END TRY
    BEGIN CATCH
        -- El fallo en auditoria NO debe bloquear la operacion principal.
        DECLARE @msg_blk8 NVARCHAR(2048) = ERROR_MESSAGE();
        RAISERROR(
            N''[V230][trg_oms_machine_start_delay_alert] Error al insertar en maintenance.audit_ledger: %s'',
            10, 1, @msg_blk8
        ) WITH LOG;
    END CATCH;
END;
' 
GO
ALTER TABLE [production].[operator_machine_sessions] ENABLE TRIGGER [trg_oms_machine_start_delay_alert]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[trg_oms_no_overlap]'))
EXEC dbo.sp_executesql @statement = N'
CREATE TRIGGER [production].[trg_oms_no_overlap]
ON [production].[operator_machine_sessions]
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    -- Detectar overlapping con sesion existente del mismo operario
    IF EXISTS (
        SELECT 1
        FROM inserted i
        INNER JOIN production.operator_machine_sessions existing
            ON existing.operator_id = i.operator_id
           AND existing.id <> i.id
           AND existing.is_active = 1
           AND existing.ended_at IS NULL
           AND existing.started_at <= i.started_at
    )
    BEGIN
        DECLARE @msg NVARCHAR(500) = N''TIEMPO CORRIDO: detectado solapamiento de sesiones del mismo operario. Use sp_kiosk_start_session que cierra la anterior automaticamente.'';
        ROLLBACK TRANSACTION;
        RAISERROR(@msg, 16, 1);
        RETURN;
    END
END;
' 
GO
ALTER TABLE [production].[operator_machine_sessions] ENABLE TRIGGER [trg_oms_no_overlap]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[trg_oms_require_time_category]'))
EXEC dbo.sp_executesql @statement = N'
CREATE TRIGGER [production].[trg_oms_require_time_category]
ON [production].[operator_machine_sessions]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- Si la sesion se esta cerrando (ended_at NULL â†’ NOT NULL)
    -- exigir que tenga primary_time_category asignada
    IF EXISTS (
        SELECT 1
        FROM inserted i
        INNER JOIN deleted d ON d.id = i.id
        WHERE d.ended_at IS NULL
          AND i.ended_at IS NOT NULL
          AND i.primary_time_category IS NULL
          AND ISNULL(i.is_training_session, 0) = 0
    )
    BEGIN
        DECLARE @msg NVARCHAR(500) = N''TIEMPO CORRIDO ERS Â§2.A: no se puede cerrar sesion sin primary_time_category. Use sp_kiosk_change_time_category antes de cerrar.'';
        ROLLBACK TRANSACTION;
        RAISERROR(@msg, 16, 1);
        RETURN;
    END
END;
' 
GO
ALTER TABLE [production].[operator_machine_sessions] ENABLE TRIGGER [trg_oms_require_time_category]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[trg_oms_snapshot_rate]'))
EXEC dbo.sp_executesql @statement = N'
CREATE TRIGGER [production].[trg_oms_snapshot_rate]
ON [production].[operator_machine_sessions]
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    -- Solo procesar filas donde el snapshot no fue asignado por la aplicaciÃ³n
    IF NOT EXISTS (SELECT 1 FROM inserted WHERE machine_rate_history_id IS NULL)
        RETURN;

    DECLARE @ahora DATETIME2 = SYSUTCDATETIME();

    -- Paso 1: Construir tabla temporal con sesiones sin snapshot
    SELECT
        i.id                        AS session_id,
        i.machine_id                AS machine_id,
        mrh.id                      AS mrh_id_vigente,
        m.machine_rate_eur_hour     AS tarifa_actual
    INTO #sesiones_sin_snapshot
    FROM inserted AS i
    INNER JOIN master.machines AS m
        ON m.id = i.machine_id
    LEFT JOIN master.machine_rate_history AS mrh WITH (UPDLOCK, HOLDLOCK, ROWLOCK)
        ON  mrh.machine_id   = i.machine_id
        AND mrh.effective_to IS NULL
    WHERE i.machine_rate_history_id IS NULL;

    -- Paso 2: Para mÃ¡quinas sin perÃ­odo vigente, crear registro de emergencia
    INSERT INTO master.machine_rate_history
        (machine_id, rate_eur_hour, effective_from, effective_to, changed_by, change_reason)
    SELECT
        s.machine_id,
        ISNULL(s.tarifa_actual, 0),
        @ahora,
        NULL,
        TRY_CAST(SESSION_CONTEXT(N''user_id'') AS UNIQUEIDENTIFIER),
        N''Registro de tarifa creado automÃ¡ticamente al check-in (mÃ¡quina sin historial previo)''
    FROM #sesiones_sin_snapshot AS s
    WHERE s.mrh_id_vigente IS NULL;

    -- Paso 3: Releer mrh_id para las mÃ¡quinas reciÃ©n creadas
    UPDATE s
    SET s.mrh_id_vigente = mrh.id
    FROM #sesiones_sin_snapshot AS s
    INNER JOIN master.machine_rate_history AS mrh
        ON  mrh.machine_id   = s.machine_id
        AND mrh.effective_to IS NULL
    WHERE s.mrh_id_vigente IS NULL;

    -- Paso 4: Actualizar las sesiones con el snapshot correspondiente
    UPDATE oms
    SET oms.machine_rate_history_id = s.mrh_id_vigente
    FROM production.operator_machine_sessions AS oms
    INNER JOIN #sesiones_sin_snapshot AS s ON s.session_id = oms.id
    WHERE s.mrh_id_vigente IS NOT NULL;

    DROP TABLE #sesiones_sin_snapshot;
END;
' 
GO
ALTER TABLE [production].[operator_machine_sessions] ENABLE TRIGGER [trg_oms_snapshot_rate]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[trg_oms_sync_legacy_timestamps]'))
EXEC dbo.sp_executesql @statement = N'
CREATE TRIGGER [production].[trg_oms_sync_legacy_timestamps]
ON [production].[operator_machine_sessions]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- Guarda anti-recursividad: si llamado desde otro trigger, salir.
    IF TRIGGER_NESTLEVEL() > 1 RETURN;

    -- Solo actuar si se actualizaron campos de timestamp relevantes
    IF NOT (
           UPDATE(started_at)          OR UPDATE(ended_at)
        OR UPDATE(operator_checkin_at) OR UPDATE(operator_checkout_at)
    )
        RETURN;

    -- ------------------------------------------------------------------
    -- Sincronizacion started_at -> operator_checkin_at
    -- Si se actualizo started_at pero NO operator_checkin_at en este UPDATE
    -- ------------------------------------------------------------------
    IF UPDATE(started_at) AND NOT UPDATE(operator_checkin_at)
    BEGIN
        UPDATE oms
        SET    oms.operator_checkin_at = i.started_at
        FROM   production.operator_machine_sessions oms
        INNER JOIN inserted i ON oms.id = i.id
        WHERE  i.started_at IS NOT NULL
          AND  (oms.operator_checkin_at IS NULL
                OR oms.operator_checkin_at <> i.started_at);
    END

    -- ------------------------------------------------------------------
    -- Sincronizacion operator_checkin_at -> started_at
    -- Si se actualizo operator_checkin_at pero NO started_at en este UPDATE
    -- ------------------------------------------------------------------
    IF UPDATE(operator_checkin_at) AND NOT UPDATE(started_at)
    BEGIN
        UPDATE oms
        SET    oms.started_at = i.operator_checkin_at
        FROM   production.operator_machine_sessions oms
        INNER JOIN inserted i ON oms.id = i.id
        WHERE  i.operator_checkin_at IS NOT NULL
          AND  (oms.started_at IS NULL
                OR oms.started_at <> i.operator_checkin_at);
    END

    -- ------------------------------------------------------------------
    -- Sincronizacion ended_at -> operator_checkout_at
    -- ------------------------------------------------------------------
    IF UPDATE(ended_at) AND NOT UPDATE(operator_checkout_at)
    BEGIN
        UPDATE oms
        SET    oms.operator_checkout_at = i.ended_at
        FROM   production.operator_machine_sessions oms
        INNER JOIN inserted i ON oms.id = i.id
        WHERE  i.ended_at IS NOT NULL
          AND  (oms.operator_checkout_at IS NULL
                OR oms.operator_checkout_at <> i.ended_at);
    END

    -- ------------------------------------------------------------------
    -- Sincronizacion operator_checkout_at -> ended_at
    -- ------------------------------------------------------------------
    IF UPDATE(operator_checkout_at) AND NOT UPDATE(ended_at)
    BEGIN
        UPDATE oms
        SET    oms.ended_at = i.operator_checkout_at
        FROM   production.operator_machine_sessions oms
        INNER JOIN inserted i ON oms.id = i.id
        WHERE  i.operator_checkout_at IS NOT NULL
          AND  (oms.ended_at IS NULL
                OR oms.ended_at <> i.operator_checkout_at);
    END
END;
' 
GO
ALTER TABLE [production].[operator_machine_sessions] ENABLE TRIGGER [trg_oms_sync_legacy_timestamps]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[operator_movement_log]') AND type in (N'U'))
BEGIN
CREATE TABLE [production].[operator_movement_log](
	[id] [uniqueidentifier] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[operator_id] [uniqueidentifier] NOT NULL,
	[from_location] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[to_location] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[movement_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[distance_m] [decimal](8, 2) NULL,
	[duration_seconds] [int] NULL,
	[reason] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[shift_id] [uniqueidentifier] NULL,
	[logged_at] [datetime2](7) NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
 CONSTRAINT [PK_operator_movement] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[operator_movement_log]') AND name = N'idx_FK_production_operator_movement_log_company')
CREATE NONCLUSTERED INDEX [idx_FK_production_operator_movement_log_company] ON [production].[operator_movement_log]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[operator_movement_log]') AND name = N'IX_movement_operator')
CREATE NONCLUSTERED INDEX [IX_movement_operator] ON [production].[operator_movement_log]
(
	[operator_id] ASC,
	[logged_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[operator_movement_log]') AND name = N'IX_operator_movement_log_shift_id_fk')
CREATE NONCLUSTERED INDEX [IX_operator_movement_log_shift_id_fk] ON [production].[operator_movement_log]
(
	[shift_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__operator_mov__id__12EA59C7]') AND type = 'D')
BEGIN
ALTER TABLE [production].[operator_movement_log] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__operator___movem__13DE7E00]') AND type = 'D')
BEGIN
ALTER TABLE [production].[operator_movement_log] ADD  DEFAULT ('WALK') FOR [movement_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__operator___logge__15C6C672]') AND type = 'D')
BEGIN
ALTER TABLE [production].[operator_movement_log] ADD  DEFAULT (sysutcdatetime()) FOR [logged_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__operator___creat__4E4B16B7]') AND type = 'D')
BEGIN
ALTER TABLE [production].[operator_movement_log] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__operator___creat__01C0991C]') AND type = 'D')
BEGIN
ALTER TABLE [production].[operator_movement_log] ADD  DEFAULT (suser_sname()) FOR [created_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__operator___modif__76A4B782]') AND type = 'D')
BEGIN
ALTER TABLE [production].[operator_movement_log] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__operator___modif__03A8E18E]') AND type = 'D')
BEGIN
ALTER TABLE [production].[operator_movement_log] ADD  DEFAULT (suser_sname()) FOR [modified_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_operator_movement_log_operator_id]') AND parent_object_id = OBJECT_ID(N'[production].[operator_movement_log]'))
ALTER TABLE [production].[operator_movement_log]  WITH CHECK ADD  CONSTRAINT [FK_operator_movement_log_operator_id] FOREIGN KEY([operator_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_operator_movement_log_operator_id]') AND parent_object_id = OBJECT_ID(N'[production].[operator_movement_log]'))
ALTER TABLE [production].[operator_movement_log] CHECK CONSTRAINT [FK_operator_movement_log_operator_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_operator_movement_log_shift_id]') AND parent_object_id = OBJECT_ID(N'[production].[operator_movement_log]'))
ALTER TABLE [production].[operator_movement_log]  WITH CHECK ADD  CONSTRAINT [FK_operator_movement_log_shift_id] FOREIGN KEY([shift_id])
REFERENCES [production].[shifts] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_operator_movement_log_shift_id]') AND parent_object_id = OBJECT_ID(N'[production].[operator_movement_log]'))
ALTER TABLE [production].[operator_movement_log] CHECK CONSTRAINT [FK_operator_movement_log_shift_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_production_operator_movement_log_company]') AND parent_object_id = OBJECT_ID(N'[production].[operator_movement_log]'))
ALTER TABLE [production].[operator_movement_log]  WITH CHECK ADD  CONSTRAINT [FK_production_operator_movement_log_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_production_operator_movement_log_company]') AND parent_object_id = OBJECT_ID(N'[production].[operator_movement_log]'))
ALTER TABLE [production].[operator_movement_log] CHECK CONSTRAINT [FK_production_operator_movement_log_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK__operator___movem__14D2A239]') AND parent_object_id = OBJECT_ID(N'[production].[operator_movement_log]'))
ALTER TABLE [production].[operator_movement_log]  WITH CHECK ADD CHECK  (([movement_type]='OTHER' OR [movement_type]='KIOSK_TAP' OR [movement_type]='CRANE' OR [movement_type]='CART' OR [movement_type]='FORKLIFT' OR [movement_type]='WALK'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_operator_movement_log_duration_seconds_nonneg]') AND parent_object_id = OBJECT_ID(N'[production].[operator_movement_log]'))
ALTER TABLE [production].[operator_movement_log]  WITH CHECK ADD  CONSTRAINT [CK_operator_movement_log_duration_seconds_nonneg] CHECK  (([duration_seconds] IS NULL OR [duration_seconds]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_operator_movement_log_duration_seconds_nonneg]') AND parent_object_id = OBJECT_ID(N'[production].[operator_movement_log]'))
ALTER TABLE [production].[operator_movement_log] CHECK CONSTRAINT [CK_operator_movement_log_duration_seconds_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[tr_operator_movement_log_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [production].[tr_operator_movement_log_audit] ON [production].[operator_movement_log] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''operator_movement_log'', @op, SYSTEM_USER, ''production'';
END' 
GO
ALTER TABLE [production].[operator_movement_log] ENABLE TRIGGER [tr_operator_movement_log_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[TR_operator_movement_log_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [production].[TR_operator_movement_log_modified_at] ON [production].[operator_movement_log] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [production].[operator_movement_log] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [production].[operator_movement_log] ENABLE TRIGGER [TR_operator_movement_log_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[trg_audit_production_operator_movement_log]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_production_operator_movement_log] ON [production].[operator_movement_log]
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
                    ''production.operator_movement_log'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [production].[operator_movement_log] ENABLE TRIGGER [trg_audit_production_operator_movement_log]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[predictive_signals_queue]') AND type in (N'U'))
BEGIN
CREATE TABLE [production].[predictive_signals_queue](
	[id] [uniqueidentifier] NOT NULL,
	[session_id] [uniqueidentifier] NOT NULL,
	[reason_code_id] [uniqueidentifier] NOT NULL,
	[machine_id] [uniqueidentifier] NOT NULL,
	[signal_timestamp] [datetime2](7) NOT NULL,
	[is_processed] [bit] NOT NULL,
	[processed_at] [datetime2](7) NULL,
	[alert_generated] [bit] NOT NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [PK_predictive_signals_queue] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[predictive_signals_queue]') AND name = N'IX_predictive_signals_queue_reason_code_id_fk')
CREATE NONCLUSTERED INDEX [IX_predictive_signals_queue_reason_code_id_fk] ON [production].[predictive_signals_queue]
(
	[reason_code_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[predictive_signals_queue]') AND name = N'IX_predictive_signals_queue_session_id_fk')
CREATE NONCLUSTERED INDEX [IX_predictive_signals_queue_session_id_fk] ON [production].[predictive_signals_queue]
(
	[session_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[predictive_signals_queue]') AND name = N'IX_psq_is_processed_signal_ts')
CREATE NONCLUSTERED INDEX [IX_psq_is_processed_signal_ts] ON [production].[predictive_signals_queue]
(
	[is_processed] ASC,
	[signal_timestamp] ASC
)
INCLUDE([machine_id],[reason_code_id]) 
WHERE ([is_processed]=(0))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[predictive_signals_queue]') AND name = N'IX_psq_machine_id_ts')
CREATE NONCLUSTERED INDEX [IX_psq_machine_id_ts] ON [production].[predictive_signals_queue]
(
	[machine_id] ASC,
	[signal_timestamp] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__predictive_s__id__41DBE988]') AND type = 'D')
BEGIN
ALTER TABLE [production].[predictive_signals_queue] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF_psq_signal_timestamp]') AND type = 'D')
BEGIN
ALTER TABLE [production].[predictive_signals_queue] ADD  CONSTRAINT [DF_psq_signal_timestamp]  DEFAULT (sysutcdatetime()) FOR [signal_timestamp]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF_psq_is_processed]') AND type = 'D')
BEGIN
ALTER TABLE [production].[predictive_signals_queue] ADD  CONSTRAINT [DF_psq_is_processed]  DEFAULT ((0)) FOR [is_processed]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF_psq_alert_generated]') AND type = 'D')
BEGIN
ALTER TABLE [production].[predictive_signals_queue] ADD  CONSTRAINT [DF_psq_alert_generated]  DEFAULT ((0)) FOR [alert_generated]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_psq_machine]') AND parent_object_id = OBJECT_ID(N'[production].[predictive_signals_queue]'))
ALTER TABLE [production].[predictive_signals_queue]  WITH CHECK ADD  CONSTRAINT [FK_psq_machine] FOREIGN KEY([machine_id])
REFERENCES [master].[machines] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_psq_machine]') AND parent_object_id = OBJECT_ID(N'[production].[predictive_signals_queue]'))
ALTER TABLE [production].[predictive_signals_queue] CHECK CONSTRAINT [FK_psq_machine]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_psq_reason_code]') AND parent_object_id = OBJECT_ID(N'[production].[predictive_signals_queue]'))
ALTER TABLE [production].[predictive_signals_queue]  WITH CHECK ADD  CONSTRAINT [FK_psq_reason_code] FOREIGN KEY([reason_code_id])
REFERENCES [production].[checkout_reason_codes] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_psq_reason_code]') AND parent_object_id = OBJECT_ID(N'[production].[predictive_signals_queue]'))
ALTER TABLE [production].[predictive_signals_queue] CHECK CONSTRAINT [FK_psq_reason_code]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_psq_session]') AND parent_object_id = OBJECT_ID(N'[production].[predictive_signals_queue]'))
ALTER TABLE [production].[predictive_signals_queue]  WITH CHECK ADD  CONSTRAINT [FK_psq_session] FOREIGN KEY([session_id])
REFERENCES [production].[operator_machine_sessions] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_psq_session]') AND parent_object_id = OBJECT_ID(N'[production].[predictive_signals_queue]'))
ALTER TABLE [production].[predictive_signals_queue] CHECK CONSTRAINT [FK_psq_session]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[production_orders]') AND type in (N'U'))
BEGIN
CREATE TABLE [production].[production_orders](
	[id] [uniqueidentifier] NOT NULL,
	[po_number] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[commercial_order_id] [uniqueidentifier] NULL,
	[product_id] [uniqueidentifier] NULL,
	[die_id] [uniqueidentifier] NOT NULL,
	[customer_id] [uniqueidentifier] NULL,
	[workcenter_id] [uniqueidentifier] NULL,
	[quantity_ordered] [int] NOT NULL,
	[quantity_produced] [int] NOT NULL,
	[quantity_scrap] [int] NOT NULL,
	[quantity_good]  AS ([quantity_produced]-[quantity_scrap]) PERSISTED,
	[material_spec] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[raw_material_lot_id] [uniqueidentifier] NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[shift_id] [uniqueidentifier] NULL,
	[planned_start] [datetime2](3) NULL,
	[planned_end] [datetime2](3) NULL,
	[actual_start] [datetime2](3) NULL,
	[actual_end] [datetime2](3) NULL,
	[estimated_cost_eur] [decimal](12, 4) NULL,
	[actual_cost_eur] [decimal](12, 4) NULL,
	[cost_per_piece_eur] [decimal](10, 6) NULL,
	[oee_availability_pct] [decimal](5, 2) NULL,
	[oee_performance_pct] [decimal](5, 2) NULL,
	[oee_quality_pct] [decimal](5, 2) NULL,
	[oee_overall_pct] [decimal](5, 2) NULL,
	[notes] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [uniqueidentifier] NOT NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[modified_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[material_lot_id] [uniqueidentifier] NULL,
	[department_id] [uniqueidentifier] NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_prod_orders] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, FILLFACTOR = 90, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_po_number] UNIQUE NONCLUSTERED 
(
	[po_number] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[production_orders]') AND name = N'ix_po_date')
CREATE NONCLUSTERED INDEX [ix_po_date] ON [production].[production_orders]
(
	[planned_start] DESC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[production_orders]') AND name = N'ix_po_die')
CREATE NONCLUSTERED INDEX [ix_po_die] ON [production].[production_orders]
(
	[die_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[production_orders]') AND name = N'ix_po_status')
CREATE NONCLUSTERED INDEX [ix_po_status] ON [production].[production_orders]
(
	[status] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[production_orders]') AND name = N'ix_po_wc')
CREATE NONCLUSTERED INDEX [ix_po_wc] ON [production].[production_orders]
(
	[workcenter_id] ASC
)
WHERE ([workcenter_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[production_orders]') AND name = N'IX_production_orders_commercial_order_id')
CREATE NONCLUSTERED INDEX [IX_production_orders_commercial_order_id] ON [production].[production_orders]
(
	[commercial_order_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[production_orders]') AND name = N'IX_production_orders_company_id')
CREATE NONCLUSTERED INDEX [IX_production_orders_company_id] ON [production].[production_orders]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[production_orders]') AND name = N'IX_production_orders_created_by')
CREATE NONCLUSTERED INDEX [IX_production_orders_created_by] ON [production].[production_orders]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[production_orders]') AND name = N'IX_production_orders_customer_id')
CREATE NONCLUSTERED INDEX [IX_production_orders_customer_id] ON [production].[production_orders]
(
	[customer_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[production_orders]') AND name = N'IX_production_orders_department_id_fk')
CREATE NONCLUSTERED INDEX [IX_production_orders_department_id_fk] ON [production].[production_orders]
(
	[department_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[production_orders]') AND name = N'IX_production_orders_material_lot_id_fk')
CREATE NONCLUSTERED INDEX [IX_production_orders_material_lot_id_fk] ON [production].[production_orders]
(
	[material_lot_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[production_orders]') AND name = N'IX_production_orders_product_id')
CREATE NONCLUSTERED INDEX [IX_production_orders_product_id] ON [production].[production_orders]
(
	[product_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[production_orders]') AND name = N'IX_production_orders_raw_material_lot_id')
CREATE NONCLUSTERED INDEX [IX_production_orders_raw_material_lot_id] ON [production].[production_orders]
(
	[raw_material_lot_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[production_orders]') AND name = N'IX_production_orders_shift_id')
CREATE NONCLUSTERED INDEX [IX_production_orders_shift_id] ON [production].[production_orders]
(
	[shift_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[production_orders]') AND name = N'IX_production_orders_status')
CREATE NONCLUSTERED INDEX [IX_production_orders_status] ON [production].[production_orders]
(
	[status] ASC,
	[company_id] ASC
)
INCLUDE([po_number],[product_id],[customer_id],[created_at]) 
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[production_orders]') AND name = N'IX_production_orders_status_planned_start')
CREATE NONCLUSTERED INDEX [IX_production_orders_status_planned_start] ON [production].[production_orders]
(
	[status] ASC,
	[planned_start] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[production_orders]') AND name = N'IX_production_production_orders_created_at_part')
CREATE NONCLUSTERED INDEX [IX_production_production_orders_created_at_part] ON [production].[production_orders]
(
	[created_at] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PS_monthly_dt23_primary]([created_at])
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__production_o__id__2F25DA6B]') AND type = 'D')
BEGIN
ALTER TABLE [production].[production_orders] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__productio__quant__3019FEA4]') AND type = 'D')
BEGIN
ALTER TABLE [production].[production_orders] ADD  DEFAULT ((0)) FOR [quantity_produced]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__productio__quant__310E22DD]') AND type = 'D')
BEGIN
ALTER TABLE [production].[production_orders] ADD  DEFAULT ((0)) FOR [quantity_scrap]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__productio__statu__32024716]') AND type = 'D')
BEGIN
ALTER TABLE [production].[production_orders] ADD  DEFAULT ('planificada') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__productio__creat__32F66B4F]') AND type = 'D')
BEGIN
ALTER TABLE [production].[production_orders] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__productio__modif__33EA8F88]') AND type = 'D')
BEGIN
ALTER TABLE [production].[production_orders] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__productio__is_ac__34DEB3C1]') AND type = 'D')
BEGIN
ALTER TABLE [production].[production_orders] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__productio__is_de__5248F229]') AND type = 'D')
BEGIN
ALTER TABLE [production].[production_orders] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_po_commercial]') AND parent_object_id = OBJECT_ID(N'[production].[production_orders]'))
ALTER TABLE [production].[production_orders]  WITH CHECK ADD  CONSTRAINT [fk_po_commercial] FOREIGN KEY([commercial_order_id])
REFERENCES [commercial].[orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_po_commercial]') AND parent_object_id = OBJECT_ID(N'[production].[production_orders]'))
ALTER TABLE [production].[production_orders] CHECK CONSTRAINT [fk_po_commercial]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_po_created]') AND parent_object_id = OBJECT_ID(N'[production].[production_orders]'))
ALTER TABLE [production].[production_orders]  WITH CHECK ADD  CONSTRAINT [fk_po_created] FOREIGN KEY([created_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_po_created]') AND parent_object_id = OBJECT_ID(N'[production].[production_orders]'))
ALTER TABLE [production].[production_orders] CHECK CONSTRAINT [fk_po_created]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_po_customer]') AND parent_object_id = OBJECT_ID(N'[production].[production_orders]'))
ALTER TABLE [production].[production_orders]  WITH CHECK ADD  CONSTRAINT [fk_po_customer] FOREIGN KEY([customer_id])
REFERENCES [engineering].[customers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_po_customer]') AND parent_object_id = OBJECT_ID(N'[production].[production_orders]'))
ALTER TABLE [production].[production_orders] CHECK CONSTRAINT [fk_po_customer]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_po_department]') AND parent_object_id = OBJECT_ID(N'[production].[production_orders]'))
ALTER TABLE [production].[production_orders]  WITH CHECK ADD  CONSTRAINT [FK_po_department] FOREIGN KEY([department_id])
REFERENCES [master].[departments] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_po_department]') AND parent_object_id = OBJECT_ID(N'[production].[production_orders]'))
ALTER TABLE [production].[production_orders] CHECK CONSTRAINT [FK_po_department]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_po_die]') AND parent_object_id = OBJECT_ID(N'[production].[production_orders]'))
ALTER TABLE [production].[production_orders]  WITH CHECK ADD  CONSTRAINT [fk_po_die] FOREIGN KEY([die_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_po_die]') AND parent_object_id = OBJECT_ID(N'[production].[production_orders]'))
ALTER TABLE [production].[production_orders] CHECK CONSTRAINT [fk_po_die]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_po_material_lot]') AND parent_object_id = OBJECT_ID(N'[production].[production_orders]'))
ALTER TABLE [production].[production_orders]  WITH CHECK ADD  CONSTRAINT [FK_po_material_lot] FOREIGN KEY([material_lot_id])
REFERENCES [materials].[material_lots] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_po_material_lot]') AND parent_object_id = OBJECT_ID(N'[production].[production_orders]'))
ALTER TABLE [production].[production_orders] CHECK CONSTRAINT [FK_po_material_lot]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_po_product]') AND parent_object_id = OBJECT_ID(N'[production].[production_orders]'))
ALTER TABLE [production].[production_orders]  WITH CHECK ADD  CONSTRAINT [fk_po_product] FOREIGN KEY([product_id])
REFERENCES [engineering].[products] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_po_product]') AND parent_object_id = OBJECT_ID(N'[production].[production_orders]'))
ALTER TABLE [production].[production_orders] CHECK CONSTRAINT [fk_po_product]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_po_rml]') AND parent_object_id = OBJECT_ID(N'[production].[production_orders]'))
ALTER TABLE [production].[production_orders]  WITH CHECK ADD  CONSTRAINT [fk_po_rml] FOREIGN KEY([raw_material_lot_id])
REFERENCES [engineering].[raw_material_lots] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_po_rml]') AND parent_object_id = OBJECT_ID(N'[production].[production_orders]'))
ALTER TABLE [production].[production_orders] CHECK CONSTRAINT [fk_po_rml]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_po_shift]') AND parent_object_id = OBJECT_ID(N'[production].[production_orders]'))
ALTER TABLE [production].[production_orders]  WITH CHECK ADD  CONSTRAINT [fk_po_shift] FOREIGN KEY([shift_id])
REFERENCES [production].[shifts] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_po_shift]') AND parent_object_id = OBJECT_ID(N'[production].[production_orders]'))
ALTER TABLE [production].[production_orders] CHECK CONSTRAINT [fk_po_shift]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_po_wc]') AND parent_object_id = OBJECT_ID(N'[production].[production_orders]'))
ALTER TABLE [production].[production_orders]  WITH CHECK ADD  CONSTRAINT [fk_po_wc] FOREIGN KEY([workcenter_id])
REFERENCES [production].[workcenters] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_po_wc]') AND parent_object_id = OBJECT_ID(N'[production].[production_orders]'))
ALTER TABLE [production].[production_orders] CHECK CONSTRAINT [fk_po_wc]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_production_production_orders_company]') AND parent_object_id = OBJECT_ID(N'[production].[production_orders]'))
ALTER TABLE [production].[production_orders]  WITH CHECK ADD  CONSTRAINT [FK_production_production_orders_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_production_production_orders_company]') AND parent_object_id = OBJECT_ID(N'[production].[production_orders]'))
ALTER TABLE [production].[production_orders] CHECK CONSTRAINT [FK_production_production_orders_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CHK_production_production_orders_actual_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[production].[production_orders]'))
ALTER TABLE [production].[production_orders]  WITH CHECK ADD  CONSTRAINT [CHK_production_production_orders_actual_cost_eur_nn] CHECK  (([actual_cost_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CHK_production_production_orders_actual_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[production].[production_orders]'))
ALTER TABLE [production].[production_orders] CHECK CONSTRAINT [CHK_production_production_orders_actual_cost_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CHK_production_production_orders_cost_per_piece_eur_nn]') AND parent_object_id = OBJECT_ID(N'[production].[production_orders]'))
ALTER TABLE [production].[production_orders]  WITH CHECK ADD  CONSTRAINT [CHK_production_production_orders_cost_per_piece_eur_nn] CHECK  (([cost_per_piece_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CHK_production_production_orders_cost_per_piece_eur_nn]') AND parent_object_id = OBJECT_ID(N'[production].[production_orders]'))
ALTER TABLE [production].[production_orders] CHECK CONSTRAINT [CHK_production_production_orders_cost_per_piece_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CHK_production_production_orders_estimated_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[production].[production_orders]'))
ALTER TABLE [production].[production_orders]  WITH CHECK ADD  CONSTRAINT [CHK_production_production_orders_estimated_cost_eur_nn] CHECK  (([estimated_cost_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CHK_production_production_orders_estimated_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[production].[production_orders]'))
ALTER TABLE [production].[production_orders] CHECK CONSTRAINT [CHK_production_production_orders_estimated_cost_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CHK_production_production_orders_quantity_good_nn]') AND parent_object_id = OBJECT_ID(N'[production].[production_orders]'))
ALTER TABLE [production].[production_orders]  WITH CHECK ADD  CONSTRAINT [CHK_production_production_orders_quantity_good_nn] CHECK  (([quantity_good]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CHK_production_production_orders_quantity_good_nn]') AND parent_object_id = OBJECT_ID(N'[production].[production_orders]'))
ALTER TABLE [production].[production_orders] CHECK CONSTRAINT [CHK_production_production_orders_quantity_good_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CHK_production_production_orders_quantity_ordered_nn]') AND parent_object_id = OBJECT_ID(N'[production].[production_orders]'))
ALTER TABLE [production].[production_orders]  WITH CHECK ADD  CONSTRAINT [CHK_production_production_orders_quantity_ordered_nn] CHECK  (([quantity_ordered]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CHK_production_production_orders_quantity_ordered_nn]') AND parent_object_id = OBJECT_ID(N'[production].[production_orders]'))
ALTER TABLE [production].[production_orders] CHECK CONSTRAINT [CHK_production_production_orders_quantity_ordered_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CHK_production_production_orders_quantity_produced_nn]') AND parent_object_id = OBJECT_ID(N'[production].[production_orders]'))
ALTER TABLE [production].[production_orders]  WITH CHECK ADD  CONSTRAINT [CHK_production_production_orders_quantity_produced_nn] CHECK  (([quantity_produced]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CHK_production_production_orders_quantity_produced_nn]') AND parent_object_id = OBJECT_ID(N'[production].[production_orders]'))
ALTER TABLE [production].[production_orders] CHECK CONSTRAINT [CHK_production_production_orders_quantity_produced_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CHK_production_production_orders_quantity_scrap_nn]') AND parent_object_id = OBJECT_ID(N'[production].[production_orders]'))
ALTER TABLE [production].[production_orders]  WITH CHECK ADD  CONSTRAINT [CHK_production_production_orders_quantity_scrap_nn] CHECK  (([quantity_scrap]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CHK_production_production_orders_quantity_scrap_nn]') AND parent_object_id = OBJECT_ID(N'[production].[production_orders]'))
ALTER TABLE [production].[production_orders] CHECK CONSTRAINT [CHK_production_production_orders_quantity_scrap_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[ck_po_status]') AND parent_object_id = OBJECT_ID(N'[production].[production_orders]'))
ALTER TABLE [production].[production_orders]  WITH CHECK ADD  CONSTRAINT [ck_po_status] CHECK  (([status]='cancelada' OR [status]='completada' OR [status]='pausada' OR [status]='en_produccion' OR [status]='preparando' OR [status]='planificada'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[ck_po_status]') AND parent_object_id = OBJECT_ID(N'[production].[production_orders]'))
ALTER TABLE [production].[production_orders] CHECK CONSTRAINT [ck_po_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_production_orders_oee_availability_pct_pct]') AND parent_object_id = OBJECT_ID(N'[production].[production_orders]'))
ALTER TABLE [production].[production_orders]  WITH CHECK ADD  CONSTRAINT [CK_production_orders_oee_availability_pct_pct] CHECK  (([oee_availability_pct] IS NULL OR [oee_availability_pct]>=(0) AND [oee_availability_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_production_orders_oee_availability_pct_pct]') AND parent_object_id = OBJECT_ID(N'[production].[production_orders]'))
ALTER TABLE [production].[production_orders] CHECK CONSTRAINT [CK_production_orders_oee_availability_pct_pct]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_production_orders_oee_overall_pct_pct]') AND parent_object_id = OBJECT_ID(N'[production].[production_orders]'))
ALTER TABLE [production].[production_orders]  WITH CHECK ADD  CONSTRAINT [CK_production_orders_oee_overall_pct_pct] CHECK  (([oee_overall_pct] IS NULL OR [oee_overall_pct]>=(0) AND [oee_overall_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_production_orders_oee_overall_pct_pct]') AND parent_object_id = OBJECT_ID(N'[production].[production_orders]'))
ALTER TABLE [production].[production_orders] CHECK CONSTRAINT [CK_production_orders_oee_overall_pct_pct]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_production_orders_oee_performance_pct_pct]') AND parent_object_id = OBJECT_ID(N'[production].[production_orders]'))
ALTER TABLE [production].[production_orders]  WITH CHECK ADD  CONSTRAINT [CK_production_orders_oee_performance_pct_pct] CHECK  (([oee_performance_pct] IS NULL OR [oee_performance_pct]>=(0) AND [oee_performance_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_production_orders_oee_performance_pct_pct]') AND parent_object_id = OBJECT_ID(N'[production].[production_orders]'))
ALTER TABLE [production].[production_orders] CHECK CONSTRAINT [CK_production_orders_oee_performance_pct_pct]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_production_orders_oee_quality_pct_pct]') AND parent_object_id = OBJECT_ID(N'[production].[production_orders]'))
ALTER TABLE [production].[production_orders]  WITH CHECK ADD  CONSTRAINT [CK_production_orders_oee_quality_pct_pct] CHECK  (([oee_quality_pct] IS NULL OR [oee_quality_pct]>=(0) AND [oee_quality_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_production_orders_oee_quality_pct_pct]') AND parent_object_id = OBJECT_ID(N'[production].[production_orders]'))
ALTER TABLE [production].[production_orders] CHECK CONSTRAINT [CK_production_orders_oee_quality_pct_pct]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[TR_production_order_gates]'))
EXEC dbo.sp_executesql @statement = N'
CREATE TRIGGER [production].[TR_production_order_gates]
ON [production].[production_orders]
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    -- For each new production order, generate the 6 quality gates
    DECLARE @of_id UNIQUEIDENTIFIER, @company_id TINYINT;

    DECLARE gate_cursor CURSOR LOCAL FAST_FORWARD FOR
        SELECT id, company_id FROM inserted;

    OPEN gate_cursor;
    FETCH NEXT FROM gate_cursor INTO @of_id, @company_id;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        EXEC quality.sp_generate_of_gates @of_id = @of_id, @company_id = @company_id;
        FETCH NEXT FROM gate_cursor INTO @of_id, @company_id;
    END

    CLOSE gate_cursor;
    DEALLOCATE gate_cursor;
END
' 
GO
ALTER TABLE [production].[production_orders] ENABLE TRIGGER [TR_production_order_gates]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[tr_production_orders_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [production].[tr_production_orders_audit] ON [production].[production_orders] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''production_orders'', @op, SYSTEM_USER, ''production'';
END' 
GO
ALTER TABLE [production].[production_orders] ENABLE TRIGGER [tr_production_orders_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[TR_production_orders_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [production].[TR_production_orders_modified_at] ON [production].[production_orders] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [production].[production_orders] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [production].[production_orders] ENABLE TRIGGER [TR_production_orders_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[TR_readiness_check_notify]'))
EXEC dbo.sp_executesql @statement = N'
CREATE TRIGGER [production].[TR_readiness_check_notify]
ON [production].[production_orders]
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @po_id UNIQUEIDENTIFIER;
    DECLARE @result NVARCHAR(MAX);
    DECLARE @company_id UNIQUEIDENTIFIER;

    DECLARE po_cursor CURSOR LOCAL FAST_FORWARD FOR
        SELECT id, company_id FROM inserted WHERE die_id IS NOT NULL;

    OPEN po_cursor;
    FETCH NEXT FROM po_cursor INTO @po_id, @company_id;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        EXEC production.sp_validate_production_readiness
            @production_order_id = @po_id,
            @result_json = @result OUTPUT;

        INSERT INTO maintenance.audit_ledger (
            id, company_id, table_name, record_id, action,
            new_values, performed_at, created_at, is_active
        ) VALUES (
            NEWID(), @company_id, ''production.production_orders'', @po_id,
            ''READINESS_CHECK'', @result, SYSDATETIME(), SYSDATETIME(), 1
        );

        FETCH NEXT FROM po_cursor INTO @po_id, @company_id;
    END;

    CLOSE po_cursor;
    DEALLOCATE po_cursor;
END' 
GO
ALTER TABLE [production].[production_orders] ENABLE TRIGGER [TR_readiness_check_notify]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[trg_audit_production_production_orders]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_production_production_orders] ON [production].[production_orders]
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
                    ''production.production_orders'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [production].[production_orders] ENABLE TRIGGER [trg_audit_production_production_orders]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[trg_prod_orders_material_gate]'))
EXEC dbo.sp_executesql @statement = N'
CREATE TRIGGER [production].[trg_prod_orders_material_gate]
ON [production].[production_orders]
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- Solo procesar filas que pasan a in_progress (transiciÃ³n o INSERT directo)
    IF NOT EXISTS (
        SELECT 1
        FROM inserted i
        LEFT JOIN deleted d ON d.id = i.id
        WHERE i.status IN (''en_produccion'',''active'')
          AND (d.id IS NULL OR d.status IS NULL OR d.status NOT IN (''en_produccion'',''active''))
    )
        RETURN;

    -- VerificaciÃ³n (a): material_lot_id debe estar asignado
    IF EXISTS (
        SELECT 1 FROM inserted i
        LEFT JOIN deleted d ON d.id = i.id
        WHERE i.status IN (''en_produccion'',''active'')
          AND i.material_lot_id IS NULL
          AND (d.id IS NULL OR d.status IS NULL OR d.status NOT IN (''en_produccion'',''active''))
    )
    BEGIN
        DECLARE @msg_lot NVARCHAR(1000) = N''BIBLIA MECANIZADOS Ley 2: no se puede iniciar mecanizado sin material_lot_id asignado en production.production_orders. Asigne un lote de material aprobado antes de cambiar status a en_produccion.'';
        ROLLBACK TRANSACTION;
        RAISERROR(@msg_lot, 16, 1);
        RETURN;
    END

    -- VerificaciÃ³n (b): HRC, espectrometrÃ­a Y status=''approved'' en el lote
    IF EXISTS (
        SELECT 1
        FROM inserted i
        INNER JOIN materials.material_lots ml ON ml.id = i.material_lot_id
        LEFT JOIN deleted d ON d.id = i.id
        WHERE i.status IN (''en_produccion'',''active'')
          AND (d.id IS NULL OR d.status IS NULL OR d.status NOT IN (''en_produccion'',''active''))
          AND (
              ml.hardness_hrc IS NULL
              OR ml.spectrometry_passed IS NULL
              OR ml.spectrometry_passed <> 1
              OR ml.status <> ''approved''
          )
    )
    BEGIN
        DECLARE @msg_cert NVARCHAR(1000) = N''BIBLIA MECANIZADOS Ley 2: el lote de material no cumple los requisitos de entrada. El lote debe tener hardness_hrc medido, spectrometry_passed=1 y status=approved antes del primer corte.'';
        ROLLBACK TRANSACTION;
        RAISERROR(@msg_cert, 16, 1);
        RETURN;
    END

    -- AuditorÃ­a del gate aprobado
    INSERT INTO maintenance.audit_ledger
        (table_name, record_id, action, new_values, performed_by, performed_at,
         company_id, is_active, created_at, modified_at)
    SELECT
        ''production.production_orders'',
        i.id,
        ''MACHINING_GATE_PASSED'',
        CONCAT(N''{"material_lot_id":"'', CAST(i.material_lot_id AS NVARCHAR(36)), N''"}''),
        ISNULL(TRY_CAST(SESSION_CONTEXT(N''user_id'') AS UNIQUEIDENTIFIER),
               CAST(''00000000-0000-0000-0000-000000000000'' AS UNIQUEIDENTIFIER)),
        SYSUTCDATETIME(),
        i.company_id,
        1,
        SYSUTCDATETIME(),
        SYSUTCDATETIME()
    FROM inserted i
    LEFT JOIN deleted d ON d.id = i.id
    WHERE i.status IN (''en_produccion'',''active'')
      AND i.material_lot_id IS NOT NULL
      AND (d.id IS NULL OR d.status IS NULL OR d.status NOT IN (''en_produccion'',''active''));
END;
' 
GO
ALTER TABLE [production].[production_orders] ENABLE TRIGGER [trg_prod_orders_material_gate]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[production_runs]') AND type in (N'U'))
BEGIN
CREATE TABLE [production].[production_runs](
	[id] [uniqueidentifier] NOT NULL,
	[production_order_id] [uniqueidentifier] NOT NULL,
	[run_start] [datetime2](3) NOT NULL,
	[run_end] [datetime2](3) NULL,
	[strokes] [int] NOT NULL,
	[pieces_produced] [int] NOT NULL,
	[pieces_scrap] [int] NOT NULL,
	[pieces_good]  AS ([pieces_produced]-[pieces_scrap]) PERSISTED,
	[strokes_per_minute] [decimal](8, 2) NULL,
	[operator_id] [uniqueidentifier] NOT NULL,
	[chr_snapshot_eur_hour] [decimal](18, 6) NULL,
	[machine_id] [uniqueidentifier] NULL,
	[machine_rate_snapshot] [decimal](12, 4) NULL,
	[created_at] [datetime2](3) NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_prod_runs] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF, DATA_COMPRESSION = PAGE) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[production_runs]') AND name = N'ix_pr_date')
CREATE NONCLUSTERED INDEX [ix_pr_date] ON [production].[production_runs]
(
	[run_start] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF, DATA_COMPRESSION = PAGE) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[production_runs]') AND name = N'ix_pr_operator')
CREATE NONCLUSTERED INDEX [ix_pr_operator] ON [production].[production_runs]
(
	[operator_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF, DATA_COMPRESSION = PAGE) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[production_runs]') AND name = N'ix_pr_order')
CREATE NONCLUSTERED INDEX [ix_pr_order] ON [production].[production_runs]
(
	[production_order_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF, DATA_COMPRESSION = PAGE) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[production_runs]') AND name = N'IX_production_production_runs_created_at_part')
CREATE NONCLUSTERED INDEX [IX_production_production_runs_created_at_part] ON [production].[production_runs]
(
	[created_at] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PS_monthly_dt23_primary]([created_at])
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[production_runs]') AND name = N'IX_production_runs_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_production_runs_company_id_fk] ON [production].[production_runs]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[production_runs]') AND name = N'IX_production_runs_machine_id')
CREATE NONCLUSTERED INDEX [IX_production_runs_machine_id] ON [production].[production_runs]
(
	[machine_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF, DATA_COMPRESSION = PAGE) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__production_r__id__41448AA6]') AND type = 'D')
BEGIN
ALTER TABLE [production].[production_runs] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__productio__strok__4238AEDF]') AND type = 'D')
BEGIN
ALTER TABLE [production].[production_runs] ADD  DEFAULT ((0)) FOR [strokes]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__productio__piece__432CD318]') AND type = 'D')
BEGIN
ALTER TABLE [production].[production_runs] ADD  DEFAULT ((0)) FOR [pieces_produced]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__productio__piece__4420F751]') AND type = 'D')
BEGIN
ALTER TABLE [production].[production_runs] ADD  DEFAULT ((0)) FOR [pieces_scrap]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__productio__creat__45151B8A]') AND type = 'D')
BEGIN
ALTER TABLE [production].[production_runs] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__productio__is_ac__46093FC3]') AND type = 'D')
BEGIN
ALTER TABLE [production].[production_runs] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__productio__modif__2065E724]') AND type = 'D')
BEGIN
ALTER TABLE [production].[production_runs] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__productio__is_de__533D1662]') AND type = 'D')
BEGIN
ALTER TABLE [production].[production_runs] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_pr_machine]') AND parent_object_id = OBJECT_ID(N'[production].[production_runs]'))
ALTER TABLE [production].[production_runs]  WITH CHECK ADD  CONSTRAINT [fk_pr_machine] FOREIGN KEY([machine_id])
REFERENCES [master].[machines] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_pr_machine]') AND parent_object_id = OBJECT_ID(N'[production].[production_runs]'))
ALTER TABLE [production].[production_runs] CHECK CONSTRAINT [fk_pr_machine]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_pr_operator]') AND parent_object_id = OBJECT_ID(N'[production].[production_runs]'))
ALTER TABLE [production].[production_runs]  WITH CHECK ADD  CONSTRAINT [fk_pr_operator] FOREIGN KEY([operator_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_pr_operator]') AND parent_object_id = OBJECT_ID(N'[production].[production_runs]'))
ALTER TABLE [production].[production_runs] CHECK CONSTRAINT [fk_pr_operator]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_pr_order]') AND parent_object_id = OBJECT_ID(N'[production].[production_runs]'))
ALTER TABLE [production].[production_runs]  WITH CHECK ADD  CONSTRAINT [fk_pr_order] FOREIGN KEY([production_order_id])
REFERENCES [production].[production_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_pr_order]') AND parent_object_id = OBJECT_ID(N'[production].[production_runs]'))
ALTER TABLE [production].[production_runs] CHECK CONSTRAINT [fk_pr_order]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_production_runs_company_id]') AND parent_object_id = OBJECT_ID(N'[production].[production_runs]'))
ALTER TABLE [production].[production_runs]  WITH CHECK ADD  CONSTRAINT [FK_production_runs_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_production_runs_company_id]') AND parent_object_id = OBJECT_ID(N'[production].[production_runs]'))
ALTER TABLE [production].[production_runs] CHECK CONSTRAINT [FK_production_runs_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_pr_chr_snapshot_strict_positive]') AND parent_object_id = OBJECT_ID(N'[production].[production_runs]'))
ALTER TABLE [production].[production_runs]  WITH CHECK ADD  CONSTRAINT [CK_pr_chr_snapshot_strict_positive] CHECK  (([chr_snapshot_eur_hour] IS NULL OR [chr_snapshot_eur_hour]>(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_pr_chr_snapshot_strict_positive]') AND parent_object_id = OBJECT_ID(N'[production].[production_runs]'))
ALTER TABLE [production].[production_runs] CHECK CONSTRAINT [CK_pr_chr_snapshot_strict_positive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[tr_production_runs_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [production].[tr_production_runs_audit] ON [production].[production_runs] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''production_runs'', @op, SYSTEM_USER, ''production'';
END' 
GO
ALTER TABLE [production].[production_runs] ENABLE TRIGGER [tr_production_runs_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[TR_production_runs_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [production].[TR_production_runs_modified_at] ON [production].[production_runs] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [production].[production_runs] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [production].[production_runs] ENABLE TRIGGER [TR_production_runs_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[trg_audit_production_production_runs]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_production_production_runs] ON [production].[production_runs]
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
                    ''production.production_runs'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [production].[production_runs] ENABLE TRIGGER [trg_audit_production_production_runs]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[readiness_action_approvals]') AND type in (N'U'))
BEGIN
CREATE TABLE [production].[readiness_action_approvals](
	[id] [uniqueidentifier] NOT NULL,
	[order_id] [uniqueidentifier] NOT NULL,
	[check_id] [nvarchar](80) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[check_category] [varchar](40) COLLATE Modern_Spanish_CI_AS NULL,
	[proposed_action] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[notes] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[approved_by] [uniqueidentifier] NOT NULL,
	[approved_at] [datetime2](7) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[is_active] [bit] NOT NULL,
	[is_demo_data] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
 CONSTRAINT [PK_readiness_action_approvals] PRIMARY KEY CLUSTERED 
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
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[readiness_action_approvals]') AND name = N'IX_rraa_check')
CREATE NONCLUSTERED INDEX [IX_rraa_check] ON [production].[readiness_action_approvals]
(
	[check_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[readiness_action_approvals]') AND name = N'IX_rraa_order_approved')
CREATE NONCLUSTERED INDEX [IX_rraa_order_approved] ON [production].[readiness_action_approvals]
(
	[order_id] ASC,
	[approved_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[readiness_action_approvals]') AND name = N'UX_rraa_active_order_check')
CREATE UNIQUE NONCLUSTERED INDEX [UX_rraa_active_order_check] ON [production].[readiness_action_approvals]
(
	[order_id] ASC,
	[check_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF_rraa_id]') AND type = 'D')
BEGIN
ALTER TABLE [production].[readiness_action_approvals] ADD  CONSTRAINT [DF_rraa_id]  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF_rraa_approved_at]') AND type = 'D')
BEGIN
ALTER TABLE [production].[readiness_action_approvals] ADD  CONSTRAINT [DF_rraa_approved_at]  DEFAULT (sysutcdatetime()) FOR [approved_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF_rraa_is_active]') AND type = 'D')
BEGIN
ALTER TABLE [production].[readiness_action_approvals] ADD  CONSTRAINT [DF_rraa_is_active]  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF_readiness_action_approvals_is_demo]') AND type = 'D')
BEGIN
ALTER TABLE [production].[readiness_action_approvals] ADD  CONSTRAINT [DF_readiness_action_approvals_is_demo]  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF_rraa_created_at]') AND type = 'D')
BEGIN
ALTER TABLE [production].[readiness_action_approvals] ADD  CONSTRAINT [DF_rraa_created_at]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_rraa_order]') AND parent_object_id = OBJECT_ID(N'[production].[readiness_action_approvals]'))
ALTER TABLE [production].[readiness_action_approvals]  WITH CHECK ADD  CONSTRAINT [FK_rraa_order] FOREIGN KEY([order_id])
REFERENCES [production].[production_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_rraa_order]') AND parent_object_id = OBJECT_ID(N'[production].[readiness_action_approvals]'))
ALTER TABLE [production].[readiness_action_approvals] CHECK CONSTRAINT [FK_rraa_order]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_rraa_approved_at_not_future]') AND parent_object_id = OBJECT_ID(N'[production].[readiness_action_approvals]'))
ALTER TABLE [production].[readiness_action_approvals]  WITH CHECK ADD  CONSTRAINT [CK_rraa_approved_at_not_future] CHECK  (([approved_at]<=dateadd(minute,(5),sysutcdatetime())))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_rraa_approved_at_not_future]') AND parent_object_id = OBJECT_ID(N'[production].[readiness_action_approvals]'))
ALTER TABLE [production].[readiness_action_approvals] CHECK CONSTRAINT [CK_rraa_approved_at_not_future]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[trg_audit_production_readiness_action_approvals]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [production].[trg_audit_production_readiness_action_approvals] ON [production].[readiness_action_approvals]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''production.readiness_action_approvals'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [production].[readiness_action_approvals] ENABLE TRIGGER [trg_audit_production_readiness_action_approvals]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[session_heartbeats]') AND type in (N'U'))
BEGIN
CREATE TABLE [production].[session_heartbeats](
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[session_id] [uniqueidentifier] NOT NULL,
	[heartbeat_at] [datetime2](7) NOT NULL,
	[source] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[signal_payload_json] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[signal_quality] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
 CONSTRAINT [PK_session_heartbeats] PRIMARY KEY NONCLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[session_heartbeats]') AND name = N'IX_session_heartbeats_session_time')
CREATE CLUSTERED INDEX [IX_session_heartbeats_session_time] ON [production].[session_heartbeats]
(
	[session_id] ASC,
	[heartbeat_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[session_heartbeats]') AND name = N'IX_production_session_heartbeats_heartbeat_at_part')
CREATE NONCLUSTERED INDEX [IX_production_session_heartbeats_heartbeat_at_part] ON [production].[session_heartbeats]
(
	[heartbeat_at] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PS_monthly_primary]([heartbeat_at])
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__session_h__heart__5306758A]') AND type = 'D')
BEGIN
ALTER TABLE [production].[session_heartbeats] ADD  DEFAULT (sysutcdatetime()) FOR [heartbeat_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__session_h__signa__53FA99C3]') AND type = 'D')
BEGIN
ALTER TABLE [production].[session_heartbeats] ADD  DEFAULT ('good') FOR [signal_quality]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_session_heartbeats_session]') AND parent_object_id = OBJECT_ID(N'[production].[session_heartbeats]'))
ALTER TABLE [production].[session_heartbeats]  WITH CHECK ADD  CONSTRAINT [FK_session_heartbeats_session] FOREIGN KEY([session_id])
REFERENCES [production].[operator_machine_sessions] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_session_heartbeats_session]') AND parent_object_id = OBJECT_ID(N'[production].[session_heartbeats]'))
ALTER TABLE [production].[session_heartbeats] CHECK CONSTRAINT [FK_session_heartbeats_session]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_session_heartbeats_quality]') AND parent_object_id = OBJECT_ID(N'[production].[session_heartbeats]'))
ALTER TABLE [production].[session_heartbeats]  WITH CHECK ADD  CONSTRAINT [CK_session_heartbeats_quality] CHECK  (([signal_quality]='bad' OR [signal_quality]='degraded' OR [signal_quality]='good'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_session_heartbeats_quality]') AND parent_object_id = OBJECT_ID(N'[production].[session_heartbeats]'))
ALTER TABLE [production].[session_heartbeats] CHECK CONSTRAINT [CK_session_heartbeats_quality]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_session_heartbeats_source]') AND parent_object_id = OBJECT_ID(N'[production].[session_heartbeats]'))
ALTER TABLE [production].[session_heartbeats]  WITH CHECK ADD  CONSTRAINT [CK_session_heartbeats_source] CHECK  (([source]='manual' OR [source]='watchdog' OR [source]='iot_sensor' OR [source]='operator_panel' OR [source]='plc'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_session_heartbeats_source]') AND parent_object_id = OBJECT_ID(N'[production].[session_heartbeats]'))
ALTER TABLE [production].[session_heartbeats] CHECK CONSTRAINT [CK_session_heartbeats_source]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[trg_heartbeat_update_session]'))
EXEC dbo.sp_executesql @statement = N'
CREATE TRIGGER [production].[trg_heartbeat_update_session]
ON [production].[session_heartbeats]
AFTER INSERT
AS
/*
  Trigger  : production.trg_heartbeat_update_session
  Evento   : AFTER INSERT en production.session_heartbeats
  PropÃ³sito: Mantener actualizado el campo denormalizado
             operator_machine_sessions.last_heartbeat_at
             con cada nueva seÃ±al recibida.
             Usa MAX(heartbeat_at) del batch insertado para soportar
             inserciones en bloque desde el watchdog.
  Set-based: sin cursor â€” actualiza todas las sesiones afectadas de una vez.
  Creado en: V231
*/
SET NOCOUNT ON;

BEGIN TRY

    UPDATE oms
    SET    oms.last_heartbeat_at = hb.max_hb
    FROM   production.operator_machine_sessions oms
    INNER JOIN (
        SELECT session_id, MAX(heartbeat_at) AS max_hb
        FROM   inserted
        GROUP BY session_id
    ) hb ON hb.session_id = oms.id
    WHERE  hb.max_hb > ISNULL(oms.last_heartbeat_at, ''1900-01-01'');

END TRY
BEGIN CATCH
    DECLARE @msg NVARCHAR(2048) = ERROR_MESSAGE();
    RAISERROR(''[V231][trg_heartbeat_update_session] Error al actualizar last_heartbeat_at: %s'',
              10, 1, @msg) WITH LOG;
END CATCH;
' 
GO
ALTER TABLE [production].[session_heartbeats] ENABLE TRIGGER [trg_heartbeat_update_session]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[session_time_segments]') AND type in (N'U'))
BEGIN
CREATE TABLE [production].[session_time_segments](
	[id] [uniqueidentifier] NOT NULL,
	[session_id] [uniqueidentifier] NOT NULL,
	[segment_started_at] [datetime2](7) NOT NULL,
	[segment_ended_at] [datetime2](7) NULL,
	[time_category] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
 CONSTRAINT [PK_session_time_segments] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[session_time_segments]') AND name = N'IX_sts_session')
CREATE NONCLUSTERED INDEX [IX_sts_session] ON [production].[session_time_segments]
(
	[session_id] ASC,
	[segment_started_at] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF_sts_id]') AND type = 'D')
BEGIN
ALTER TABLE [production].[session_time_segments] ADD  CONSTRAINT [DF_sts_id]  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF_sts_at]') AND type = 'D')
BEGIN
ALTER TABLE [production].[session_time_segments] ADD  CONSTRAINT [DF_sts_at]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_sts_session]') AND parent_object_id = OBJECT_ID(N'[production].[session_time_segments]'))
ALTER TABLE [production].[session_time_segments]  WITH CHECK ADD  CONSTRAINT [FK_sts_session] FOREIGN KEY([session_id])
REFERENCES [production].[operator_machine_sessions] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_sts_session]') AND parent_object_id = OBJECT_ID(N'[production].[session_time_segments]'))
ALTER TABLE [production].[session_time_segments] CHECK CONSTRAINT [FK_sts_session]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_sts_category]') AND parent_object_id = OBJECT_ID(N'[production].[session_time_segments]'))
ALTER TABLE [production].[session_time_segments]  WITH CHECK ADD  CONSTRAINT [CK_sts_category] CHECK  (([time_category]='other' OR [time_category]='training' OR [time_category]='pause' OR [time_category]='five_s' OR [time_category]='maintenance' OR [time_category]='setup' OR [time_category]='production'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_sts_category]') AND parent_object_id = OBJECT_ID(N'[production].[session_time_segments]'))
ALTER TABLE [production].[session_time_segments] CHECK CONSTRAINT [CK_sts_category]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_sts_dates]') AND parent_object_id = OBJECT_ID(N'[production].[session_time_segments]'))
ALTER TABLE [production].[session_time_segments]  WITH CHECK ADD  CONSTRAINT [CK_sts_dates] CHECK  (([segment_ended_at] IS NULL OR [segment_ended_at]>=[segment_started_at]))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_sts_dates]') AND parent_object_id = OBJECT_ID(N'[production].[session_time_segments]'))
ALTER TABLE [production].[session_time_segments] CHECK CONSTRAINT [CK_sts_dates]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[shift_handover_notes]') AND type in (N'U'))
BEGIN
CREATE TABLE [production].[shift_handover_notes](
	[id] [uniqueidentifier] NOT NULL,
	[shift_date] [date] NOT NULL,
	[shift_code] [varchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[outgoing_supervisor] [uniqueidentifier] NOT NULL,
	[incoming_supervisor] [uniqueidentifier] NULL,
	[department_id] [uniqueidentifier] NOT NULL,
	[machine_issues] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[quality_issues] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[pending_work] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[safety_notes] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[general_notes] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[acknowledged_at] [datetime2](3) NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_handover] UNIQUE NONCLUSTERED 
(
	[shift_date] ASC,
	[shift_code] ASC,
	[department_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[shift_handover_notes]') AND name = N'idx_FK_production_shift_handover_notes_company')
CREATE NONCLUSTERED INDEX [idx_FK_production_shift_handover_notes_company] ON [production].[shift_handover_notes]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[shift_handover_notes]') AND name = N'IX_shift_handover_notes_department_id_fk')
CREATE NONCLUSTERED INDEX [IX_shift_handover_notes_department_id_fk] ON [production].[shift_handover_notes]
(
	[department_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__shift_handov__id__0EC3F7D1]') AND type = 'D')
BEGIN
ALTER TABLE [production].[shift_handover_notes] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__shift_han__is_ac__11A0647C]') AND type = 'D')
BEGIN
ALTER TABLE [production].[shift_handover_notes] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__shift_han__creat__129488B5]') AND type = 'D')
BEGIN
ALTER TABLE [production].[shift_handover_notes] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__shift_han__creat__7EE42C71]') AND type = 'D')
BEGIN
ALTER TABLE [production].[shift_handover_notes] ADD  DEFAULT (suser_sname()) FOR [created_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__shift_han__modif__5FC1522A]') AND type = 'D')
BEGIN
ALTER TABLE [production].[shift_handover_notes] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__shift_han__modif__00CC74E3]') AND type = 'D')
BEGIN
ALTER TABLE [production].[shift_handover_notes] ADD  DEFAULT (suser_sname()) FOR [modified_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__shift_han__is_de__54313A9B]') AND type = 'D')
BEGIN
ALTER TABLE [production].[shift_handover_notes] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_production_shift_handover_notes_company]') AND parent_object_id = OBJECT_ID(N'[production].[shift_handover_notes]'))
ALTER TABLE [production].[shift_handover_notes]  WITH CHECK ADD  CONSTRAINT [FK_production_shift_handover_notes_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_production_shift_handover_notes_company]') AND parent_object_id = OBJECT_ID(N'[production].[shift_handover_notes]'))
ALTER TABLE [production].[shift_handover_notes] CHECK CONSTRAINT [FK_production_shift_handover_notes_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_shift_handover_notes_department_id]') AND parent_object_id = OBJECT_ID(N'[production].[shift_handover_notes]'))
ALTER TABLE [production].[shift_handover_notes]  WITH CHECK ADD  CONSTRAINT [FK_shift_handover_notes_department_id] FOREIGN KEY([department_id])
REFERENCES [box00_adn].[departments] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_shift_handover_notes_department_id]') AND parent_object_id = OBJECT_ID(N'[production].[shift_handover_notes]'))
ALTER TABLE [production].[shift_handover_notes] CHECK CONSTRAINT [FK_shift_handover_notes_department_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK__shift_han__shift__0FB81C0A]') AND parent_object_id = OBJECT_ID(N'[production].[shift_handover_notes]'))
ALTER TABLE [production].[shift_handover_notes]  WITH CHECK ADD CHECK  (([shift_code]='split' OR [shift_code]='night' OR [shift_code]='afternoon' OR [shift_code]='morning'))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[tr_shift_handover_notes_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [production].[tr_shift_handover_notes_audit] ON [production].[shift_handover_notes] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''shift_handover_notes'', @op, SYSTEM_USER, ''production'';
END' 
GO
ALTER TABLE [production].[shift_handover_notes] ENABLE TRIGGER [tr_shift_handover_notes_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[TR_shift_handover_notes_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [production].[TR_shift_handover_notes_modified_at] ON [production].[shift_handover_notes] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [production].[shift_handover_notes] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [production].[shift_handover_notes] ENABLE TRIGGER [TR_shift_handover_notes_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[trg_audit_production_shift_handover_notes]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_production_shift_handover_notes] ON [production].[shift_handover_notes]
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
                    ''production.shift_handover_notes'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [production].[shift_handover_notes] ENABLE TRIGGER [trg_audit_production_shift_handover_notes]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[shifts]') AND type in (N'U'))
BEGIN
CREATE TABLE [production].[shifts](
	[id] [uniqueidentifier] NOT NULL,
	[shift_code] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[shift_name] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[start_time] [time](7) NOT NULL,
	[end_time] [time](7) NOT NULL,
	[break_minutes] [int] NOT NULL,
	[effective_minutes]  AS (datediff(minute,[start_time],[end_time])-[break_minutes]) PERSISTED,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_shifts] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_shift_code] UNIQUE NONCLUSTERED 
(
	[company_id] ASC,
	[shift_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__shifts__id__1A2ABD85]') AND type = 'D')
BEGIN
ALTER TABLE [production].[shifts] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__shifts__break_mi__1B1EE1BE]') AND type = 'D')
BEGIN
ALTER TABLE [production].[shifts] ADD  DEFAULT ((0)) FOR [break_minutes]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__shifts__is_activ__1C1305F7]') AND type = 'D')
BEGIN
ALTER TABLE [production].[shifts] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__shifts__created___1D072A30]') AND type = 'D')
BEGIN
ALTER TABLE [production].[shifts] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__shifts__created___05912A00]') AND type = 'D')
BEGIN
ALTER TABLE [production].[shifts] ADD  DEFAULT (suser_sname()) FOR [created_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__shifts__modified__10648985]') AND type = 'D')
BEGIN
ALTER TABLE [production].[shifts] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__shifts__modified__07797272]') AND type = 'D')
BEGIN
ALTER TABLE [production].[shifts] ADD  DEFAULT (suser_sname()) FOR [modified_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__shifts__is_demo___55255ED4]') AND type = 'D')
BEGIN
ALTER TABLE [production].[shifts] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_production_shifts_company]') AND parent_object_id = OBJECT_ID(N'[production].[shifts]'))
ALTER TABLE [production].[shifts]  WITH CHECK ADD  CONSTRAINT [FK_production_shifts_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_production_shifts_company]') AND parent_object_id = OBJECT_ID(N'[production].[shifts]'))
ALTER TABLE [production].[shifts] CHECK CONSTRAINT [FK_production_shifts_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_shifts_break_minutes_nonneg]') AND parent_object_id = OBJECT_ID(N'[production].[shifts]'))
ALTER TABLE [production].[shifts]  WITH CHECK ADD  CONSTRAINT [CK_shifts_break_minutes_nonneg] CHECK  (([break_minutes] IS NULL OR [break_minutes]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_shifts_break_minutes_nonneg]') AND parent_object_id = OBJECT_ID(N'[production].[shifts]'))
ALTER TABLE [production].[shifts] CHECK CONSTRAINT [CK_shifts_break_minutes_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[tr_shifts_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [production].[tr_shifts_audit] ON [production].[shifts] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''shifts'', @op, SYSTEM_USER, ''production'';
END' 
GO
ALTER TABLE [production].[shifts] ENABLE TRIGGER [tr_shifts_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[TR_shifts_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [production].[TR_shifts_modified_at] ON [production].[shifts] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [production].[shifts] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [production].[shifts] ENABLE TRIGGER [TR_shifts_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[trg_audit_production_shifts]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_production_shifts] ON [production].[shifts]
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
                    ''production.shifts'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [production].[shifts] ENABLE TRIGGER [trg_audit_production_shifts]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[smed_changeovers]') AND type in (N'U'))
BEGIN
CREATE TABLE [production].[smed_changeovers](
	[id] [uniqueidentifier] NOT NULL,
	[press_line_id] [uniqueidentifier] NOT NULL,
	[die_out_id] [uniqueidentifier] NULL,
	[die_in_id] [uniqueidentifier] NOT NULL,
	[production_order_id] [uniqueidentifier] NULL,
	[changeover_date] [date] NOT NULL,
	[shift_id] [uniqueidentifier] NULL,
	[planned_start] [datetime2](3) NULL,
	[actual_start] [datetime2](3) NOT NULL,
	[actual_end] [datetime2](3) NULL,
	[planned_minutes] [int] NOT NULL,
	[actual_minutes]  AS (datediff(minute,[actual_start],[actual_end])) PERSISTED,
	[deviation_pct]  AS (case when [planned_minutes]>(0) AND [actual_end] IS NOT NULL then CONVERT([decimal](5,1),((datediff(minute,[actual_start],[actual_end])-[planned_minutes])*(100.0))/[planned_minutes])  end) PERSISTED,
	[team_leader_id] [uniqueidentifier] NOT NULL,
	[operators_count] [int] NOT NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[interruption_reason] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[notes] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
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
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[smed_changeovers]') AND name = N'IX_smed_changeovers_company')
CREATE NONCLUSTERED INDEX [IX_smed_changeovers_company] ON [production].[smed_changeovers]
(
	[company_id] ASC,
	[is_active] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[smed_changeovers]') AND name = N'IX_smed_changeovers_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_smed_changeovers_created_by_fk] ON [production].[smed_changeovers]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[smed_changeovers]') AND name = N'IX_smed_changeovers_die_in_id_fk')
CREATE NONCLUSTERED INDEX [IX_smed_changeovers_die_in_id_fk] ON [production].[smed_changeovers]
(
	[die_in_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[smed_changeovers]') AND name = N'IX_smed_changeovers_die_out_id_fk')
CREATE NONCLUSTERED INDEX [IX_smed_changeovers_die_out_id_fk] ON [production].[smed_changeovers]
(
	[die_out_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[smed_changeovers]') AND name = N'IX_smed_changeovers_press_line_id_fk')
CREATE NONCLUSTERED INDEX [IX_smed_changeovers_press_line_id_fk] ON [production].[smed_changeovers]
(
	[press_line_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[smed_changeovers]') AND name = N'IX_smed_changeovers_production_order_id_fk')
CREATE NONCLUSTERED INDEX [IX_smed_changeovers_production_order_id_fk] ON [production].[smed_changeovers]
(
	[production_order_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[smed_changeovers]') AND name = N'IX_smed_changeovers_shift_id_fk')
CREATE NONCLUSTERED INDEX [IX_smed_changeovers_shift_id_fk] ON [production].[smed_changeovers]
(
	[shift_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[smed_changeovers]') AND name = N'IX_smed_changeovers_status')
CREATE NONCLUSTERED INDEX [IX_smed_changeovers_status] ON [production].[smed_changeovers]
(
	[status] ASC,
	[is_active] ASC
)
INCLUDE([company_id]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__smed_changeo__id__16C50C4C]') AND type = 'D')
BEGIN
ALTER TABLE [production].[smed_changeovers] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__smed_chan__plann__18AD54BE]') AND type = 'D')
BEGIN
ALTER TABLE [production].[smed_changeovers] ADD  DEFAULT ((60)) FOR [planned_minutes]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__smed_chan__opera__19A178F7]') AND type = 'D')
BEGIN
ALTER TABLE [production].[smed_changeovers] ADD  DEFAULT ((2)) FOR [operators_count]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__smed_chan__statu__1A959D30]') AND type = 'D')
BEGIN
ALTER TABLE [production].[smed_changeovers] ADD  DEFAULT ('completed') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__smed_chan__is_ac__1C7DE5A2]') AND type = 'D')
BEGIN
ALTER TABLE [production].[smed_changeovers] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__smed_chan__creat__1D7209DB]') AND type = 'D')
BEGIN
ALTER TABLE [production].[smed_changeovers] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__smed_chan__modif__1E662E14]') AND type = 'D')
BEGIN
ALTER TABLE [production].[smed_changeovers] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__smed_chan__modif__049D05C7]') AND type = 'D')
BEGIN
ALTER TABLE [production].[smed_changeovers] ADD  DEFAULT (suser_sname()) FOR [modified_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__smed_chan__is_de__5619830D]') AND type = 'D')
BEGIN
ALTER TABLE [production].[smed_changeovers] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_production_smed_changeovers_company]') AND parent_object_id = OBJECT_ID(N'[production].[smed_changeovers]'))
ALTER TABLE [production].[smed_changeovers]  WITH CHECK ADD  CONSTRAINT [FK_production_smed_changeovers_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_production_smed_changeovers_company]') AND parent_object_id = OBJECT_ID(N'[production].[smed_changeovers]'))
ALTER TABLE [production].[smed_changeovers] CHECK CONSTRAINT [FK_production_smed_changeovers_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_smed_changeovers_created_by]') AND parent_object_id = OBJECT_ID(N'[production].[smed_changeovers]'))
ALTER TABLE [production].[smed_changeovers]  WITH CHECK ADD  CONSTRAINT [FK_smed_changeovers_created_by] FOREIGN KEY([created_by])
REFERENCES [dome_iam].[users] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_smed_changeovers_created_by]') AND parent_object_id = OBJECT_ID(N'[production].[smed_changeovers]'))
ALTER TABLE [production].[smed_changeovers] CHECK CONSTRAINT [FK_smed_changeovers_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_smed_changeovers_die_in_id]') AND parent_object_id = OBJECT_ID(N'[production].[smed_changeovers]'))
ALTER TABLE [production].[smed_changeovers]  WITH CHECK ADD  CONSTRAINT [FK_smed_changeovers_die_in_id] FOREIGN KEY([die_in_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_smed_changeovers_die_in_id]') AND parent_object_id = OBJECT_ID(N'[production].[smed_changeovers]'))
ALTER TABLE [production].[smed_changeovers] CHECK CONSTRAINT [FK_smed_changeovers_die_in_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_smed_changeovers_die_out_id]') AND parent_object_id = OBJECT_ID(N'[production].[smed_changeovers]'))
ALTER TABLE [production].[smed_changeovers]  WITH CHECK ADD  CONSTRAINT [FK_smed_changeovers_die_out_id] FOREIGN KEY([die_out_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_smed_changeovers_die_out_id]') AND parent_object_id = OBJECT_ID(N'[production].[smed_changeovers]'))
ALTER TABLE [production].[smed_changeovers] CHECK CONSTRAINT [FK_smed_changeovers_die_out_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_smed_changeovers_press_line_id_to_press_lines]') AND parent_object_id = OBJECT_ID(N'[production].[smed_changeovers]'))
ALTER TABLE [production].[smed_changeovers]  WITH CHECK ADD  CONSTRAINT [FK_smed_changeovers_press_line_id_to_press_lines] FOREIGN KEY([press_line_id])
REFERENCES [engineering].[press_lines] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_smed_changeovers_press_line_id_to_press_lines]') AND parent_object_id = OBJECT_ID(N'[production].[smed_changeovers]'))
ALTER TABLE [production].[smed_changeovers] CHECK CONSTRAINT [FK_smed_changeovers_press_line_id_to_press_lines]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_smed_changeovers_production_order_id]') AND parent_object_id = OBJECT_ID(N'[production].[smed_changeovers]'))
ALTER TABLE [production].[smed_changeovers]  WITH CHECK ADD  CONSTRAINT [FK_smed_changeovers_production_order_id] FOREIGN KEY([production_order_id])
REFERENCES [production].[production_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_smed_changeovers_production_order_id]') AND parent_object_id = OBJECT_ID(N'[production].[smed_changeovers]'))
ALTER TABLE [production].[smed_changeovers] CHECK CONSTRAINT [FK_smed_changeovers_production_order_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_smed_changeovers_shift_id]') AND parent_object_id = OBJECT_ID(N'[production].[smed_changeovers]'))
ALTER TABLE [production].[smed_changeovers]  WITH CHECK ADD  CONSTRAINT [FK_smed_changeovers_shift_id] FOREIGN KEY([shift_id])
REFERENCES [production].[shifts] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_smed_changeovers_shift_id]') AND parent_object_id = OBJECT_ID(N'[production].[smed_changeovers]'))
ALTER TABLE [production].[smed_changeovers] CHECK CONSTRAINT [FK_smed_changeovers_shift_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK__smed_chan__statu__1B89C169]') AND parent_object_id = OBJECT_ID(N'[production].[smed_changeovers]'))
ALTER TABLE [production].[smed_changeovers]  WITH CHECK ADD CHECK  (([status]='interrupted' OR [status]='cancelled' OR [status]='completed' OR [status]='in_progress' OR [status]='planned'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_smed_changeovers_operators_count_nonneg]') AND parent_object_id = OBJECT_ID(N'[production].[smed_changeovers]'))
ALTER TABLE [production].[smed_changeovers]  WITH CHECK ADD  CONSTRAINT [CK_smed_changeovers_operators_count_nonneg] CHECK  (([operators_count] IS NULL OR [operators_count]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_smed_changeovers_operators_count_nonneg]') AND parent_object_id = OBJECT_ID(N'[production].[smed_changeovers]'))
ALTER TABLE [production].[smed_changeovers] CHECK CONSTRAINT [CK_smed_changeovers_operators_count_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_smed_changeovers_planned_minutes_nonneg]') AND parent_object_id = OBJECT_ID(N'[production].[smed_changeovers]'))
ALTER TABLE [production].[smed_changeovers]  WITH CHECK ADD  CONSTRAINT [CK_smed_changeovers_planned_minutes_nonneg] CHECK  (([planned_minutes] IS NULL OR [planned_minutes]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_smed_changeovers_planned_minutes_nonneg]') AND parent_object_id = OBJECT_ID(N'[production].[smed_changeovers]'))
ALTER TABLE [production].[smed_changeovers] CHECK CONSTRAINT [CK_smed_changeovers_planned_minutes_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[tr_smed_changeovers_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [production].[tr_smed_changeovers_audit] ON [production].[smed_changeovers] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''smed_changeovers'', @op, SYSTEM_USER, ''production'';
END' 
GO
ALTER TABLE [production].[smed_changeovers] ENABLE TRIGGER [tr_smed_changeovers_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[TR_smed_changeovers_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [production].[TR_smed_changeovers_modified_at] ON [production].[smed_changeovers] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [production].[smed_changeovers] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [production].[smed_changeovers] ENABLE TRIGGER [TR_smed_changeovers_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[trg_audit_production_smed_changeovers]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_production_smed_changeovers] ON [production].[smed_changeovers]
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
                    ''production.smed_changeovers'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [production].[smed_changeovers] ENABLE TRIGGER [trg_audit_production_smed_changeovers]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[smed_tasks]') AND type in (N'U'))
BEGIN
CREATE TABLE [production].[smed_tasks](
	[id] [uniqueidentifier] NOT NULL,
	[changeover_id] [uniqueidentifier] NOT NULL,
	[sequence_order] [int] NOT NULL,
	[task_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[task_type] [varchar](15) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[task_category] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[operator_id] [uniqueidentifier] NULL,
	[estimated_minutes] [int] NOT NULL,
	[actual_minutes] [int] NULL,
	[machine_stopped] [bit] NOT NULL,
	[can_be_external] [bit] NOT NULL,
	[improvement_notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[company_id] [uniqueidentifier] NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF, DATA_COMPRESSION = PAGE) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[smed_tasks]') AND name = N'IX_production_smed_tasks_created_at_part')
CREATE NONCLUSTERED INDEX [IX_production_smed_tasks_created_at_part] ON [production].[smed_tasks]
(
	[created_at] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PS_monthly_dt23_primary]([created_at])
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[smed_tasks]') AND name = N'IX_smed_tasks_changeover')
CREATE NONCLUSTERED INDEX [IX_smed_tasks_changeover] ON [production].[smed_tasks]
(
	[changeover_id] ASC
)
INCLUDE([status],[is_active]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF, DATA_COMPRESSION = PAGE) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[smed_tasks]') AND name = N'IX_smed_tasks_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_smed_tasks_company_id_fk] ON [production].[smed_tasks]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[smed_tasks]') AND name = N'IX_smed_tasks_operator_id_fk')
CREATE NONCLUSTERED INDEX [IX_smed_tasks_operator_id_fk] ON [production].[smed_tasks]
(
	[operator_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[smed_tasks]') AND name = N'IX_smed_tasks_status')
CREATE NONCLUSTERED INDEX [IX_smed_tasks_status] ON [production].[smed_tasks]
(
	[status] ASC,
	[is_active] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF, DATA_COMPRESSION = PAGE) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__smed_tasks__id__21429ABF]') AND type = 'D')
BEGIN
ALTER TABLE [production].[smed_tasks] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__smed_task__machi__25132BA3]') AND type = 'D')
BEGIN
ALTER TABLE [production].[smed_tasks] ADD  DEFAULT ((1)) FOR [machine_stopped]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__smed_task__can_b__26074FDC]') AND type = 'D')
BEGIN
ALTER TABLE [production].[smed_tasks] ADD  DEFAULT ((0)) FOR [can_be_external]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__smed_task__statu__26FB7415]') AND type = 'D')
BEGIN
ALTER TABLE [production].[smed_tasks] ADD  DEFAULT ('completed') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__smed_task__is_ac__28E3BC87]') AND type = 'D')
BEGIN
ALTER TABLE [production].[smed_tasks] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__smed_task__creat__29D7E0C0]') AND type = 'D')
BEGIN
ALTER TABLE [production].[smed_tasks] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__smed_task__creat__0A55DF1D]') AND type = 'D')
BEGIN
ALTER TABLE [production].[smed_tasks] ADD  DEFAULT (suser_sname()) FOR [created_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__smed_task__modif__2C0CA3FA]') AND type = 'D')
BEGIN
ALTER TABLE [production].[smed_tasks] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__smed_task__modif__0C3E278F]') AND type = 'D')
BEGIN
ALTER TABLE [production].[smed_tasks] ADD  DEFAULT (suser_sname()) FOR [modified_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__smed_task__is_de__570DA746]') AND type = 'D')
BEGIN
ALTER TABLE [production].[smed_tasks] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK__smed_task__chang__2236BEF8]') AND parent_object_id = OBJECT_ID(N'[production].[smed_tasks]'))
ALTER TABLE [production].[smed_tasks]  WITH CHECK ADD FOREIGN KEY([changeover_id])
REFERENCES [production].[smed_changeovers] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_smed_tasks_company_id]') AND parent_object_id = OBJECT_ID(N'[production].[smed_tasks]'))
ALTER TABLE [production].[smed_tasks]  WITH CHECK ADD  CONSTRAINT [FK_smed_tasks_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_smed_tasks_company_id]') AND parent_object_id = OBJECT_ID(N'[production].[smed_tasks]'))
ALTER TABLE [production].[smed_tasks] CHECK CONSTRAINT [FK_smed_tasks_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_smed_tasks_operator_id]') AND parent_object_id = OBJECT_ID(N'[production].[smed_tasks]'))
ALTER TABLE [production].[smed_tasks]  WITH CHECK ADD  CONSTRAINT [FK_smed_tasks_operator_id] FOREIGN KEY([operator_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_smed_tasks_operator_id]') AND parent_object_id = OBJECT_ID(N'[production].[smed_tasks]'))
ALTER TABLE [production].[smed_tasks] CHECK CONSTRAINT [FK_smed_tasks_operator_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK__smed_task__statu__27EF984E]') AND parent_object_id = OBJECT_ID(N'[production].[smed_tasks]'))
ALTER TABLE [production].[smed_tasks]  WITH CHECK ADD CHECK  (([status]='skipped' OR [status]='completed' OR [status]='in_progress' OR [status]='pending'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK__smed_task__task___232AE331]') AND parent_object_id = OBJECT_ID(N'[production].[smed_tasks]'))
ALTER TABLE [production].[smed_tasks]  WITH CHECK ADD CHECK  (([task_type]='eliminada' OR [task_type]='externa' OR [task_type]='interna'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK__smed_task__task___241F076A]') AND parent_object_id = OBJECT_ID(N'[production].[smed_tasks]'))
ALTER TABLE [production].[smed_tasks]  WITH CHECK ADD CHECK  (([task_category]='documentacion' OR [task_category]='preparacion' OR [task_category]='limpieza' OR [task_category]='verificacion' OR [task_category]='conexion' OR [task_category]='ajuste' OR [task_category]='montaje' OR [task_category]='transporte' OR [task_category]='desmontaje'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_smed_tasks_actual_minutes_nonneg]') AND parent_object_id = OBJECT_ID(N'[production].[smed_tasks]'))
ALTER TABLE [production].[smed_tasks]  WITH CHECK ADD  CONSTRAINT [CK_smed_tasks_actual_minutes_nonneg] CHECK  (([actual_minutes] IS NULL OR [actual_minutes]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_smed_tasks_actual_minutes_nonneg]') AND parent_object_id = OBJECT_ID(N'[production].[smed_tasks]'))
ALTER TABLE [production].[smed_tasks] CHECK CONSTRAINT [CK_smed_tasks_actual_minutes_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_smed_tasks_estimated_minutes_nonneg]') AND parent_object_id = OBJECT_ID(N'[production].[smed_tasks]'))
ALTER TABLE [production].[smed_tasks]  WITH CHECK ADD  CONSTRAINT [CK_smed_tasks_estimated_minutes_nonneg] CHECK  (([estimated_minutes] IS NULL OR [estimated_minutes]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_smed_tasks_estimated_minutes_nonneg]') AND parent_object_id = OBJECT_ID(N'[production].[smed_tasks]'))
ALTER TABLE [production].[smed_tasks] CHECK CONSTRAINT [CK_smed_tasks_estimated_minutes_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[tr_smed_tasks_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [production].[tr_smed_tasks_audit] ON [production].[smed_tasks] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''smed_tasks'', @op, SYSTEM_USER, ''production'';
END' 
GO
ALTER TABLE [production].[smed_tasks] ENABLE TRIGGER [tr_smed_tasks_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[TR_smed_tasks_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [production].[TR_smed_tasks_modified_at] ON [production].[smed_tasks] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [production].[smed_tasks] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [production].[smed_tasks] ENABLE TRIGGER [TR_smed_tasks_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[trg_audit_production_smed_tasks]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_production_smed_tasks] ON [production].[smed_tasks]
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
                    ''production.smed_tasks'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [production].[smed_tasks] ENABLE TRIGGER [trg_audit_production_smed_tasks]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[smed_template_steps]') AND type in (N'U'))
BEGIN
CREATE TABLE [production].[smed_template_steps](
	[id] [uniqueidentifier] NOT NULL,
	[template_id] [uniqueidentifier] NOT NULL,
	[sequence_order] [int] NOT NULL,
	[step_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[task_type] [varchar](15) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[task_category] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[target_minutes] [int] NOT NULL,
	[machine_stopped] [bit] NOT NULL,
	[responsible_role] [varchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[instructions] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[company_id] [uniqueidentifier] NULL,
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
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[smed_template_steps]') AND name = N'idx_FK__smed_temp__templ__33614AFA')
CREATE NONCLUSTERED INDEX [idx_FK__smed_temp__templ__33614AFA] ON [production].[smed_template_steps]
(
	[template_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[smed_template_steps]') AND name = N'IX_smed_template_steps_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_smed_template_steps_company_id_fk] ON [production].[smed_template_steps]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__smed_templat__id__326D26C1]') AND type = 'D')
BEGIN
ALTER TABLE [production].[smed_template_steps] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__smed_temp__machi__363DB7A5]') AND type = 'D')
BEGIN
ALTER TABLE [production].[smed_template_steps] ADD  DEFAULT ((1)) FOR [machine_stopped]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__smed_temp__is_ac__3731DBDE]') AND type = 'D')
BEGIN
ALTER TABLE [production].[smed_template_steps] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__smed_temp__creat__731CA8B3]') AND type = 'D')
BEGIN
ALTER TABLE [production].[smed_template_steps] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__smed_temp__creat__13DF4957]') AND type = 'D')
BEGIN
ALTER TABLE [production].[smed_template_steps] ADD  DEFAULT (suser_sname()) FOR [created_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__smed_temp__modif__6450FD1D]') AND type = 'D')
BEGIN
ALTER TABLE [production].[smed_template_steps] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__smed_temp__modif__15C791C9]') AND type = 'D')
BEGIN
ALTER TABLE [production].[smed_template_steps] ADD  DEFAULT (suser_sname()) FOR [modified_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__smed_temp__is_de__5801CB7F]') AND type = 'D')
BEGIN
ALTER TABLE [production].[smed_template_steps] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK__smed_temp__templ__33614AFA]') AND parent_object_id = OBJECT_ID(N'[production].[smed_template_steps]'))
ALTER TABLE [production].[smed_template_steps]  WITH CHECK ADD FOREIGN KEY([template_id])
REFERENCES [production].[smed_templates] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_smed_template_steps_company_id]') AND parent_object_id = OBJECT_ID(N'[production].[smed_template_steps]'))
ALTER TABLE [production].[smed_template_steps]  WITH CHECK ADD  CONSTRAINT [FK_smed_template_steps_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_smed_template_steps_company_id]') AND parent_object_id = OBJECT_ID(N'[production].[smed_template_steps]'))
ALTER TABLE [production].[smed_template_steps] CHECK CONSTRAINT [FK_smed_template_steps_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK__smed_temp__task___34556F33]') AND parent_object_id = OBJECT_ID(N'[production].[smed_template_steps]'))
ALTER TABLE [production].[smed_template_steps]  WITH CHECK ADD CHECK  (([task_type]='eliminada' OR [task_type]='externa' OR [task_type]='interna'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK__smed_temp__task___3549936C]') AND parent_object_id = OBJECT_ID(N'[production].[smed_template_steps]'))
ALTER TABLE [production].[smed_template_steps]  WITH CHECK ADD CHECK  (([task_category]='documentacion' OR [task_category]='preparacion' OR [task_category]='limpieza' OR [task_category]='verificacion' OR [task_category]='conexion' OR [task_category]='ajuste' OR [task_category]='montaje' OR [task_category]='transporte' OR [task_category]='desmontaje'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_smed_template_steps_target_minutes_nonneg]') AND parent_object_id = OBJECT_ID(N'[production].[smed_template_steps]'))
ALTER TABLE [production].[smed_template_steps]  WITH CHECK ADD  CONSTRAINT [CK_smed_template_steps_target_minutes_nonneg] CHECK  (([target_minutes] IS NULL OR [target_minutes]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_smed_template_steps_target_minutes_nonneg]') AND parent_object_id = OBJECT_ID(N'[production].[smed_template_steps]'))
ALTER TABLE [production].[smed_template_steps] CHECK CONSTRAINT [CK_smed_template_steps_target_minutes_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[tr_smed_template_steps_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [production].[tr_smed_template_steps_audit] ON [production].[smed_template_steps] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''smed_template_steps'', @op, SYSTEM_USER, ''production'';
END' 
GO
ALTER TABLE [production].[smed_template_steps] ENABLE TRIGGER [tr_smed_template_steps_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[TR_smed_template_steps_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [production].[TR_smed_template_steps_modified_at] ON [production].[smed_template_steps] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [production].[smed_template_steps] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [production].[smed_template_steps] ENABLE TRIGGER [TR_smed_template_steps_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[trg_audit_production_smed_template_steps]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_production_smed_template_steps] ON [production].[smed_template_steps]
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
                    ''production.smed_template_steps'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [production].[smed_template_steps] ENABLE TRIGGER [trg_audit_production_smed_template_steps]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[smed_templates]') AND type in (N'U'))
BEGIN
CREATE TABLE [production].[smed_templates](
	[id] [uniqueidentifier] NOT NULL,
	[template_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[press_category] [varchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[die_category] [varchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[target_minutes] [int] NOT NULL,
	[best_time_minutes] [int] NULL,
	[version] [varchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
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
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[smed_templates]') AND name = N'IX_smed_templates_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_smed_templates_company_id_fk] ON [production].[smed_templates]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__smed_templat__id__2CB44D6B]') AND type = 'D')
BEGIN
ALTER TABLE [production].[smed_templates] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__smed_temp__versi__2DA871A4]') AND type = 'D')
BEGIN
ALTER TABLE [production].[smed_templates] ADD  DEFAULT ('v1.0') FOR [version]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__smed_temp__is_ac__2E9C95DD]') AND type = 'D')
BEGIN
ALTER TABLE [production].[smed_templates] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__smed_temp__creat__2F90BA16]') AND type = 'D')
BEGIN
ALTER TABLE [production].[smed_templates] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__smed_temp__creat__0D324BC8]') AND type = 'D')
BEGIN
ALTER TABLE [production].[smed_templates] ADD  DEFAULT (suser_sname()) FOR [created_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__smed_temp__modif__52324CE2]') AND type = 'D')
BEGIN
ALTER TABLE [production].[smed_templates] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__smed_temp__modif__0F1A943A]') AND type = 'D')
BEGIN
ALTER TABLE [production].[smed_templates] ADD  DEFAULT (suser_sname()) FOR [modified_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__smed_temp__is_de__58F5EFB8]') AND type = 'D')
BEGIN
ALTER TABLE [production].[smed_templates] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_smed_templates_company_id]') AND parent_object_id = OBJECT_ID(N'[production].[smed_templates]'))
ALTER TABLE [production].[smed_templates]  WITH CHECK ADD  CONSTRAINT [FK_smed_templates_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_smed_templates_company_id]') AND parent_object_id = OBJECT_ID(N'[production].[smed_templates]'))
ALTER TABLE [production].[smed_templates] CHECK CONSTRAINT [FK_smed_templates_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_smed_templates_best_time_minutes_nonneg]') AND parent_object_id = OBJECT_ID(N'[production].[smed_templates]'))
ALTER TABLE [production].[smed_templates]  WITH CHECK ADD  CONSTRAINT [CK_smed_templates_best_time_minutes_nonneg] CHECK  (([best_time_minutes] IS NULL OR [best_time_minutes]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_smed_templates_best_time_minutes_nonneg]') AND parent_object_id = OBJECT_ID(N'[production].[smed_templates]'))
ALTER TABLE [production].[smed_templates] CHECK CONSTRAINT [CK_smed_templates_best_time_minutes_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_smed_templates_target_minutes_nonneg]') AND parent_object_id = OBJECT_ID(N'[production].[smed_templates]'))
ALTER TABLE [production].[smed_templates]  WITH CHECK ADD  CONSTRAINT [CK_smed_templates_target_minutes_nonneg] CHECK  (([target_minutes] IS NULL OR [target_minutes]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_smed_templates_target_minutes_nonneg]') AND parent_object_id = OBJECT_ID(N'[production].[smed_templates]'))
ALTER TABLE [production].[smed_templates] CHECK CONSTRAINT [CK_smed_templates_target_minutes_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[tr_smed_templates_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [production].[tr_smed_templates_audit] ON [production].[smed_templates] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''smed_templates'', @op, SYSTEM_USER, ''production'';
END' 
GO
ALTER TABLE [production].[smed_templates] ENABLE TRIGGER [tr_smed_templates_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[TR_smed_templates_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [production].[TR_smed_templates_modified_at] ON [production].[smed_templates] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [production].[smed_templates] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [production].[smed_templates] ENABLE TRIGGER [TR_smed_templates_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[trg_audit_production_smed_templates]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_production_smed_templates] ON [production].[smed_templates]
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
                    ''production.smed_templates'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [production].[smed_templates] ENABLE TRIGGER [trg_audit_production_smed_templates]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[three_button_sessions]') AND type in (N'U'))
BEGIN
CREATE TABLE [production].[three_button_sessions](
	[id] [uniqueidentifier] NOT NULL,
	[operator_id] [uniqueidentifier] NOT NULL,
	[machine_id] [uniqueidentifier] NULL,
	[die_id] [uniqueidentifier] NULL,
	[manufacturing_order_id] [uniqueidentifier] NULL,
	[phase_id] [uniqueidentifier] NULL,
	[department_id] [uniqueidentifier] NULL,
	[started_at] [datetime2](7) NOT NULL,
	[ended_at] [datetime2](7) NULL,
	[duration_min]  AS (datediff(minute,[started_at],[ended_at])),
	[incident_count] [int] NOT NULL,
	[stop_time_min] [int] NOT NULL,
	[parts_at_start] [int] NULL,
	[parts_at_end] [int] NULL,
	[parts_produced]  AS (isnull([parts_at_end],(0))-isnull([parts_at_start],(0))),
	[status] [varchar](15) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[session_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[company_id] [uniqueidentifier] NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_three_button] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[three_button_sessions]') AND name = N'idx_FK_production_three_button_sessions_company')
CREATE NONCLUSTERED INDEX [idx_FK_production_three_button_sessions_company] ON [production].[three_button_sessions]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[three_button_sessions]') AND name = N'ix_tb_machine')
CREATE NONCLUSTERED INDEX [ix_tb_machine] ON [production].[three_button_sessions]
(
	[machine_id] ASC,
	[status] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[three_button_sessions]') AND name = N'ix_tb_operator')
CREATE NONCLUSTERED INDEX [ix_tb_operator] ON [production].[three_button_sessions]
(
	[operator_id] ASC,
	[status] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[three_button_sessions]') AND name = N'IX_three_button_sessions_department_id_fk')
CREATE NONCLUSTERED INDEX [IX_three_button_sessions_department_id_fk] ON [production].[three_button_sessions]
(
	[department_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[three_button_sessions]') AND name = N'IX_three_button_sessions_die_id_fk')
CREATE NONCLUSTERED INDEX [IX_three_button_sessions_die_id_fk] ON [production].[three_button_sessions]
(
	[die_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[three_button_sessions]') AND name = N'IX_three_button_sessions_manufacturing_order_id_fk')
CREATE NONCLUSTERED INDEX [IX_three_button_sessions_manufacturing_order_id_fk] ON [production].[three_button_sessions]
(
	[manufacturing_order_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[three_button_sessions]') AND name = N'IX_three_button_sessions_phase_id_fk')
CREATE NONCLUSTERED INDEX [IX_three_button_sessions_phase_id_fk] ON [production].[three_button_sessions]
(
	[phase_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__three_button__id__5F89E5FB]') AND type = 'D')
BEGIN
ALTER TABLE [production].[three_button_sessions] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__three_but__start__607E0A34]') AND type = 'D')
BEGIN
ALTER TABLE [production].[three_button_sessions] ADD  DEFAULT (getutcdate()) FOR [started_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__three_but__incid__61722E6D]') AND type = 'D')
BEGIN
ALTER TABLE [production].[three_button_sessions] ADD  DEFAULT ((0)) FOR [incident_count]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__three_but__stop___626652A6]') AND type = 'D')
BEGIN
ALTER TABLE [production].[three_button_sessions] ADD  DEFAULT ((0)) FOR [stop_time_min]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__three_but__statu__635A76DF]') AND type = 'D')
BEGIN
ALTER TABLE [production].[three_button_sessions] ADD  DEFAULT ('active') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__three_but__sessi__644E9B18]') AND type = 'D')
BEGIN
ALTER TABLE [production].[three_button_sessions] ADD  DEFAULT ('production') FOR [session_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__three_but__creat__7410CCEC]') AND type = 'D')
BEGIN
ALTER TABLE [production].[three_button_sessions] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__three_but__modif__14BF2A4E]') AND type = 'D')
BEGIN
ALTER TABLE [production].[three_button_sessions] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__three_but__is_de__59EA13F1]') AND type = 'D')
BEGIN
ALTER TABLE [production].[three_button_sessions] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_production_three_button_sessions_company]') AND parent_object_id = OBJECT_ID(N'[production].[three_button_sessions]'))
ALTER TABLE [production].[three_button_sessions]  WITH CHECK ADD  CONSTRAINT [FK_production_three_button_sessions_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_production_three_button_sessions_company]') AND parent_object_id = OBJECT_ID(N'[production].[three_button_sessions]'))
ALTER TABLE [production].[three_button_sessions] CHECK CONSTRAINT [FK_production_three_button_sessions_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_tb_operator]') AND parent_object_id = OBJECT_ID(N'[production].[three_button_sessions]'))
ALTER TABLE [production].[three_button_sessions]  WITH CHECK ADD  CONSTRAINT [fk_tb_operator] FOREIGN KEY([operator_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_tb_operator]') AND parent_object_id = OBJECT_ID(N'[production].[three_button_sessions]'))
ALTER TABLE [production].[three_button_sessions] CHECK CONSTRAINT [fk_tb_operator]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_three_button_sessions_department_id]') AND parent_object_id = OBJECT_ID(N'[production].[three_button_sessions]'))
ALTER TABLE [production].[three_button_sessions]  WITH CHECK ADD  CONSTRAINT [FK_three_button_sessions_department_id] FOREIGN KEY([department_id])
REFERENCES [box00_adn].[departments] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_three_button_sessions_department_id]') AND parent_object_id = OBJECT_ID(N'[production].[three_button_sessions]'))
ALTER TABLE [production].[three_button_sessions] CHECK CONSTRAINT [FK_three_button_sessions_department_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_three_button_sessions_die_id_to_dies]') AND parent_object_id = OBJECT_ID(N'[production].[three_button_sessions]'))
ALTER TABLE [production].[three_button_sessions]  WITH CHECK ADD  CONSTRAINT [FK_three_button_sessions_die_id_to_dies] FOREIGN KEY([die_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_three_button_sessions_die_id_to_dies]') AND parent_object_id = OBJECT_ID(N'[production].[three_button_sessions]'))
ALTER TABLE [production].[three_button_sessions] CHECK CONSTRAINT [FK_three_button_sessions_die_id_to_dies]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_three_button_sessions_machine_id_to_machines]') AND parent_object_id = OBJECT_ID(N'[production].[three_button_sessions]'))
ALTER TABLE [production].[three_button_sessions]  WITH CHECK ADD  CONSTRAINT [FK_three_button_sessions_machine_id_to_machines] FOREIGN KEY([machine_id])
REFERENCES [master].[machines] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_three_button_sessions_machine_id_to_machines]') AND parent_object_id = OBJECT_ID(N'[production].[three_button_sessions]'))
ALTER TABLE [production].[three_button_sessions] CHECK CONSTRAINT [FK_three_button_sessions_machine_id_to_machines]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_three_button_sessions_manufacturing_order_id_to_manufacturing_orders]') AND parent_object_id = OBJECT_ID(N'[production].[three_button_sessions]'))
ALTER TABLE [production].[three_button_sessions]  WITH CHECK ADD  CONSTRAINT [FK_three_button_sessions_manufacturing_order_id_to_manufacturing_orders] FOREIGN KEY([manufacturing_order_id])
REFERENCES [maintenance].[manufacturing_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_three_button_sessions_manufacturing_order_id_to_manufacturing_orders]') AND parent_object_id = OBJECT_ID(N'[production].[three_button_sessions]'))
ALTER TABLE [production].[three_button_sessions] CHECK CONSTRAINT [FK_three_button_sessions_manufacturing_order_id_to_manufacturing_orders]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_three_button_sessions_phase_id]') AND parent_object_id = OBJECT_ID(N'[production].[three_button_sessions]'))
ALTER TABLE [production].[three_button_sessions]  WITH CHECK ADD  CONSTRAINT [FK_three_button_sessions_phase_id] FOREIGN KEY([phase_id])
REFERENCES [master].[manufacturing_phase_types] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_three_button_sessions_phase_id]') AND parent_object_id = OBJECT_ID(N'[production].[three_button_sessions]'))
ALTER TABLE [production].[three_button_sessions] CHECK CONSTRAINT [FK_three_button_sessions_phase_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[ck_tb_status]') AND parent_object_id = OBJECT_ID(N'[production].[three_button_sessions]'))
ALTER TABLE [production].[three_button_sessions]  WITH CHECK ADD  CONSTRAINT [ck_tb_status] CHECK  (([status]='aborted' OR [status]='completed' OR [status]='paused' OR [status]='active'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[ck_tb_status]') AND parent_object_id = OBJECT_ID(N'[production].[three_button_sessions]'))
ALTER TABLE [production].[three_button_sessions] CHECK CONSTRAINT [ck_tb_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[ck_tb_type]') AND parent_object_id = OBJECT_ID(N'[production].[three_button_sessions]'))
ALTER TABLE [production].[three_button_sessions]  WITH CHECK ADD  CONSTRAINT [ck_tb_type] CHECK  (([session_type]='changeover' OR [session_type]='quality_check' OR [session_type]='tryout' OR [session_type]='maintenance' OR [session_type]='setup' OR [session_type]='production'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[ck_tb_type]') AND parent_object_id = OBJECT_ID(N'[production].[three_button_sessions]'))
ALTER TABLE [production].[three_button_sessions] CHECK CONSTRAINT [ck_tb_type]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_three_button_sessions_incident_count_nonneg]') AND parent_object_id = OBJECT_ID(N'[production].[three_button_sessions]'))
ALTER TABLE [production].[three_button_sessions]  WITH CHECK ADD  CONSTRAINT [CK_three_button_sessions_incident_count_nonneg] CHECK  (([incident_count] IS NULL OR [incident_count]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_three_button_sessions_incident_count_nonneg]') AND parent_object_id = OBJECT_ID(N'[production].[three_button_sessions]'))
ALTER TABLE [production].[three_button_sessions] CHECK CONSTRAINT [CK_three_button_sessions_incident_count_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[tr_three_button_sessions_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [production].[tr_three_button_sessions_audit] ON [production].[three_button_sessions]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''three_button_sessions'', @id, @op, SYSTEM_USER, N''production'')
        END' 
GO
ALTER TABLE [production].[three_button_sessions] ENABLE TRIGGER [tr_three_button_sessions_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[TR_three_button_sessions_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [production].[TR_three_button_sessions_modified_at] ON [production].[three_button_sessions] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [production].[three_button_sessions] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [production].[three_button_sessions] ENABLE TRIGGER [TR_three_button_sessions_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[trg_audit_production_three_button_sessions]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_production_three_button_sessions] ON [production].[three_button_sessions]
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
                    ''production.three_button_sessions'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [production].[three_button_sessions] ENABLE TRIGGER [trg_audit_production_three_button_sessions]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[time_entries]') AND type in (N'U'))
BEGIN
CREATE TABLE [production].[time_entries](
	[id] [uniqueidentifier] NOT NULL,
	[staff_id] [uniqueidentifier] NOT NULL,
	[shift_id] [uniqueidentifier] NULL,
	[activity_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[activity_description] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NULL,
	[production_order_id] [uniqueidentifier] NULL,
	[work_order_id] [uniqueidentifier] NULL,
	[workcenter_id] [uniqueidentifier] NULL,
	[machine_id] [uniqueidentifier] NULL,
	[start_at] [datetime2](3) NOT NULL,
	[end_at] [datetime2](3) NULL,
	[duration_minutes]  AS (datediff(minute,[start_at],isnull([end_at],getdate()))),
	[chr_snapshot_eur_hour] [decimal](18, 6) NULL,
	[labor_cost_eur] [decimal](12, 4) NULL,
	[auto_closed] [bit] NOT NULL,
	[closed_by_entry_id] [uniqueidentifier] NULL,
	[created_at] [datetime2](3) NOT NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_time_entries] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[time_entries]') AND name = N'ix_te_active')
CREATE NONCLUSTERED INDEX [ix_te_active] ON [production].[time_entries]
(
	[staff_id] ASC,
	[end_at] ASC
)
WHERE ([end_at] IS NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[time_entries]') AND name = N'ix_te_date')
CREATE NONCLUSTERED INDEX [ix_te_date] ON [production].[time_entries]
(
	[start_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[time_entries]') AND name = N'ix_te_po')
CREATE NONCLUSTERED INDEX [ix_te_po] ON [production].[time_entries]
(
	[production_order_id] ASC
)
WHERE ([production_order_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[time_entries]') AND name = N'ix_te_staff')
CREATE NONCLUSTERED INDEX [ix_te_staff] ON [production].[time_entries]
(
	[staff_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[time_entries]') AND name = N'ix_te_wo')
CREATE NONCLUSTERED INDEX [ix_te_wo] ON [production].[time_entries]
(
	[work_order_id] ASC
)
WHERE ([work_order_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[time_entries]') AND name = N'IX_time_entries_company_id')
CREATE NONCLUSTERED INDEX [IX_time_entries_company_id] ON [production].[time_entries]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[time_entries]') AND name = N'IX_time_entries_machine_id')
CREATE NONCLUSTERED INDEX [IX_time_entries_machine_id] ON [production].[time_entries]
(
	[machine_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[time_entries]') AND name = N'IX_time_entries_shift_id')
CREATE NONCLUSTERED INDEX [IX_time_entries_shift_id] ON [production].[time_entries]
(
	[shift_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[time_entries]') AND name = N'IX_time_entries_workcenter_id')
CREATE NONCLUSTERED INDEX [IX_time_entries_workcenter_id] ON [production].[time_entries]
(
	[workcenter_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__time_entries__id__4DAA618B]') AND type = 'D')
BEGIN
ALTER TABLE [production].[time_entries] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__time_entr__auto___4E9E85C4]') AND type = 'D')
BEGIN
ALTER TABLE [production].[time_entries] ADD  DEFAULT ((0)) FOR [auto_closed]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__time_entr__creat__4F92A9FD]') AND type = 'D')
BEGIN
ALTER TABLE [production].[time_entries] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__time_entr__is_ac__5086CE36]') AND type = 'D')
BEGIN
ALTER TABLE [production].[time_entries] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__time_entr__modif__51FD42B8]') AND type = 'D')
BEGIN
ALTER TABLE [production].[time_entries] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__time_entr__is_de__5ADE382A]') AND type = 'D')
BEGIN
ALTER TABLE [production].[time_entries] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_production_time_entries_company]') AND parent_object_id = OBJECT_ID(N'[production].[time_entries]'))
ALTER TABLE [production].[time_entries]  WITH CHECK ADD  CONSTRAINT [FK_production_time_entries_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_production_time_entries_company]') AND parent_object_id = OBJECT_ID(N'[production].[time_entries]'))
ALTER TABLE [production].[time_entries] CHECK CONSTRAINT [FK_production_time_entries_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_te_machine]') AND parent_object_id = OBJECT_ID(N'[production].[time_entries]'))
ALTER TABLE [production].[time_entries]  WITH CHECK ADD  CONSTRAINT [fk_te_machine] FOREIGN KEY([machine_id])
REFERENCES [master].[machines] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_te_machine]') AND parent_object_id = OBJECT_ID(N'[production].[time_entries]'))
ALTER TABLE [production].[time_entries] CHECK CONSTRAINT [fk_te_machine]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_te_po]') AND parent_object_id = OBJECT_ID(N'[production].[time_entries]'))
ALTER TABLE [production].[time_entries]  WITH CHECK ADD  CONSTRAINT [fk_te_po] FOREIGN KEY([production_order_id])
REFERENCES [production].[production_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_te_po]') AND parent_object_id = OBJECT_ID(N'[production].[time_entries]'))
ALTER TABLE [production].[time_entries] CHECK CONSTRAINT [fk_te_po]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_te_shift]') AND parent_object_id = OBJECT_ID(N'[production].[time_entries]'))
ALTER TABLE [production].[time_entries]  WITH CHECK ADD  CONSTRAINT [fk_te_shift] FOREIGN KEY([shift_id])
REFERENCES [production].[shifts] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_te_shift]') AND parent_object_id = OBJECT_ID(N'[production].[time_entries]'))
ALTER TABLE [production].[time_entries] CHECK CONSTRAINT [fk_te_shift]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_te_staff]') AND parent_object_id = OBJECT_ID(N'[production].[time_entries]'))
ALTER TABLE [production].[time_entries]  WITH CHECK ADD  CONSTRAINT [fk_te_staff] FOREIGN KEY([staff_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_te_staff]') AND parent_object_id = OBJECT_ID(N'[production].[time_entries]'))
ALTER TABLE [production].[time_entries] CHECK CONSTRAINT [fk_te_staff]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_te_wc]') AND parent_object_id = OBJECT_ID(N'[production].[time_entries]'))
ALTER TABLE [production].[time_entries]  WITH CHECK ADD  CONSTRAINT [fk_te_wc] FOREIGN KEY([workcenter_id])
REFERENCES [production].[workcenters] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_te_wc]') AND parent_object_id = OBJECT_ID(N'[production].[time_entries]'))
ALTER TABLE [production].[time_entries] CHECK CONSTRAINT [fk_te_wc]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_te_wo]') AND parent_object_id = OBJECT_ID(N'[production].[time_entries]'))
ALTER TABLE [production].[time_entries]  WITH CHECK ADD  CONSTRAINT [fk_te_wo] FOREIGN KEY([work_order_id])
REFERENCES [maintenance].[work_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_te_wo]') AND parent_object_id = OBJECT_ID(N'[production].[time_entries]'))
ALTER TABLE [production].[time_entries] CHECK CONSTRAINT [fk_te_wo]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CHK_production_time_entries_labor_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[production].[time_entries]'))
ALTER TABLE [production].[time_entries]  WITH CHECK ADD  CONSTRAINT [CHK_production_time_entries_labor_cost_eur_nn] CHECK  (([labor_cost_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CHK_production_time_entries_labor_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[production].[time_entries]'))
ALTER TABLE [production].[time_entries] CHECK CONSTRAINT [CHK_production_time_entries_labor_cost_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[ck_te_activity]') AND parent_object_id = OBJECT_ID(N'[production].[time_entries]'))
ALTER TABLE [production].[time_entries]  WITH CHECK ADD  CONSTRAINT [ck_te_activity] CHECK  (([activity_type]='otro' OR [activity_type]='transporte' OR [activity_type]='preparacion' OR [activity_type]='cambio_troquel' OR [activity_type]='descanso' OR [activity_type]='espera' OR [activity_type]='formacion' OR [activity_type]='reunion' OR [activity_type]='limpieza' OR [activity_type]='mantenimiento' OR [activity_type]='inspeccion' OR [activity_type]='montaje' OR [activity_type]='afilado' OR [activity_type]='mecanizado' OR [activity_type]='produccion'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[ck_te_activity]') AND parent_object_id = OBJECT_ID(N'[production].[time_entries]'))
ALTER TABLE [production].[time_entries] CHECK CONSTRAINT [ck_te_activity]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_te_chr_snapshot_strict_positive]') AND parent_object_id = OBJECT_ID(N'[production].[time_entries]'))
ALTER TABLE [production].[time_entries]  WITH CHECK ADD  CONSTRAINT [CK_te_chr_snapshot_strict_positive] CHECK  (([chr_snapshot_eur_hour] IS NULL OR [chr_snapshot_eur_hour]>(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_te_chr_snapshot_strict_positive]') AND parent_object_id = OBJECT_ID(N'[production].[time_entries]'))
ALTER TABLE [production].[time_entries] CHECK CONSTRAINT [CK_te_chr_snapshot_strict_positive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[tr_time_entries_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [production].[tr_time_entries_audit] ON [production].[time_entries] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''time_entries'', @op, SYSTEM_USER, ''production'';
END' 
GO
ALTER TABLE [production].[time_entries] ENABLE TRIGGER [tr_time_entries_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[TR_time_entries_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [production].[TR_time_entries_modified_at] ON [production].[time_entries] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [production].[time_entries] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [production].[time_entries] ENABLE TRIGGER [TR_time_entries_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[trg_audit_production_time_entries]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_production_time_entries] ON [production].[time_entries]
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
                    ''production.time_entries'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [production].[time_entries] ENABLE TRIGGER [trg_audit_production_time_entries]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[workcenters]') AND type in (N'U'))
BEGIN
CREATE TABLE [production].[workcenters](
	[id] [uniqueidentifier] NOT NULL,
	[department_id] [uniqueidentifier] NULL,
	[workcenter_code] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[workcenter_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[workcenter_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[machine_id] [uniqueidentifier] NULL,
	[target_oee_pct] [decimal](5, 2) NULL,
	[target_strokes_per_hour] [int] NULL,
	[cost_per_hour_eur] [decimal](10, 4) NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_workcenters] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_wc_code] UNIQUE NONCLUSTERED 
(
	[company_id] ASC,
	[workcenter_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[workcenters]') AND name = N'ix_wc_company')
CREATE NONCLUSTERED INDEX [ix_wc_company] ON [production].[workcenters]
(
	[company_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[workcenters]') AND name = N'ix_wc_machine')
CREATE NONCLUSTERED INDEX [ix_wc_machine] ON [production].[workcenters]
(
	[machine_id] ASC
)
WHERE ([machine_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[workcenters]') AND name = N'ix_wc_type')
CREATE NONCLUSTERED INDEX [ix_wc_type] ON [production].[workcenters]
(
	[workcenter_type] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[workcenters]') AND name = N'IX_workcenters_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_workcenters_created_by_fk] ON [production].[workcenters]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[production].[workcenters]') AND name = N'IX_workcenters_department_id')
CREATE NONCLUSTERED INDEX [IX_workcenters_department_id] ON [production].[workcenters]
(
	[department_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__workcenters__id__21CBDF4D]') AND type = 'D')
BEGIN
ALTER TABLE [production].[workcenters] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__workcente__targe__22C00386]') AND type = 'D')
BEGIN
ALTER TABLE [production].[workcenters] ADD  DEFAULT ((85.00)) FOR [target_oee_pct]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__workcente__statu__23B427BF]') AND type = 'D')
BEGIN
ALTER TABLE [production].[workcenters] ADD  DEFAULT ('activo') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__workcente__creat__24A84BF8]') AND type = 'D')
BEGIN
ALTER TABLE [production].[workcenters] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__workcente__is_ac__259C7031]') AND type = 'D')
BEGIN
ALTER TABLE [production].[workcenters] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__workcente__modif__2747EEDD]') AND type = 'D')
BEGIN
ALTER TABLE [production].[workcenters] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__workcente__modif__0961BAE4]') AND type = 'D')
BEGIN
ALTER TABLE [production].[workcenters] ADD  DEFAULT (suser_sname()) FOR [modified_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[production].[DF__workcente__is_de__5BD25C63]') AND type = 'D')
BEGIN
ALTER TABLE [production].[workcenters] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_production_workcenters_company]') AND parent_object_id = OBJECT_ID(N'[production].[workcenters]'))
ALTER TABLE [production].[workcenters]  WITH CHECK ADD  CONSTRAINT [FK_production_workcenters_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_production_workcenters_company]') AND parent_object_id = OBJECT_ID(N'[production].[workcenters]'))
ALTER TABLE [production].[workcenters] CHECK CONSTRAINT [FK_production_workcenters_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_wc_dept]') AND parent_object_id = OBJECT_ID(N'[production].[workcenters]'))
ALTER TABLE [production].[workcenters]  WITH CHECK ADD  CONSTRAINT [fk_wc_dept] FOREIGN KEY([department_id])
REFERENCES [box00_adn].[departments] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_wc_dept]') AND parent_object_id = OBJECT_ID(N'[production].[workcenters]'))
ALTER TABLE [production].[workcenters] CHECK CONSTRAINT [fk_wc_dept]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_wc_machine]') AND parent_object_id = OBJECT_ID(N'[production].[workcenters]'))
ALTER TABLE [production].[workcenters]  WITH CHECK ADD  CONSTRAINT [fk_wc_machine] FOREIGN KEY([machine_id])
REFERENCES [master].[machines] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[fk_wc_machine]') AND parent_object_id = OBJECT_ID(N'[production].[workcenters]'))
ALTER TABLE [production].[workcenters] CHECK CONSTRAINT [fk_wc_machine]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_workcenters_created_by]') AND parent_object_id = OBJECT_ID(N'[production].[workcenters]'))
ALTER TABLE [production].[workcenters]  WITH CHECK ADD  CONSTRAINT [FK_workcenters_created_by] FOREIGN KEY([created_by])
REFERENCES [dome_iam].[users] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[production].[FK_workcenters_created_by]') AND parent_object_id = OBJECT_ID(N'[production].[workcenters]'))
ALTER TABLE [production].[workcenters] CHECK CONSTRAINT [FK_workcenters_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CHK_production_workcenters_cost_per_hour_eur_nn]') AND parent_object_id = OBJECT_ID(N'[production].[workcenters]'))
ALTER TABLE [production].[workcenters]  WITH CHECK ADD  CONSTRAINT [CHK_production_workcenters_cost_per_hour_eur_nn] CHECK  (([cost_per_hour_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CHK_production_workcenters_cost_per_hour_eur_nn]') AND parent_object_id = OBJECT_ID(N'[production].[workcenters]'))
ALTER TABLE [production].[workcenters] CHECK CONSTRAINT [CHK_production_workcenters_cost_per_hour_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[ck_wc_status]') AND parent_object_id = OBJECT_ID(N'[production].[workcenters]'))
ALTER TABLE [production].[workcenters]  WITH CHECK ADD  CONSTRAINT [ck_wc_status] CHECK  (([status]='mantenimiento' OR [status]='inactivo' OR [status]='activo'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[ck_wc_status]') AND parent_object_id = OBJECT_ID(N'[production].[workcenters]'))
ALTER TABLE [production].[workcenters] CHECK CONSTRAINT [ck_wc_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[ck_wc_type]') AND parent_object_id = OBJECT_ID(N'[production].[workcenters]'))
ALTER TABLE [production].[workcenters]  WITH CHECK ADD  CONSTRAINT [ck_wc_type] CHECK  (([workcenter_type]='otro' OR [workcenter_type]='almacen' OR [workcenter_type]='inspeccion' OR [workcenter_type]='montaje' OR [workcenter_type]='torno' OR [workcenter_type]='rectificadora' OR [workcenter_type]='cnc_penetracion' OR [workcenter_type]='cnc_hilo' OR [workcenter_type]='cnc_fresa' OR [workcenter_type]='prensa_estampacion'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[ck_wc_type]') AND parent_object_id = OBJECT_ID(N'[production].[workcenters]'))
ALTER TABLE [production].[workcenters] CHECK CONSTRAINT [ck_wc_type]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_workcenters_target_oee_pct_pct]') AND parent_object_id = OBJECT_ID(N'[production].[workcenters]'))
ALTER TABLE [production].[workcenters]  WITH CHECK ADD  CONSTRAINT [CK_workcenters_target_oee_pct_pct] CHECK  (([target_oee_pct] IS NULL OR [target_oee_pct]>=(0) AND [target_oee_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[production].[CK_workcenters_target_oee_pct_pct]') AND parent_object_id = OBJECT_ID(N'[production].[workcenters]'))
ALTER TABLE [production].[workcenters] CHECK CONSTRAINT [CK_workcenters_target_oee_pct_pct]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[tr_workcenters_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [production].[tr_workcenters_audit] ON [production].[workcenters] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''workcenters'', @op, SYSTEM_USER, ''production'';
END' 
GO
ALTER TABLE [production].[workcenters] ENABLE TRIGGER [tr_workcenters_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[TR_workcenters_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [production].[TR_workcenters_modified_at] ON [production].[workcenters] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [production].[workcenters] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [production].[workcenters] ENABLE TRIGGER [TR_workcenters_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[production].[trg_audit_production_workcenters]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_production_workcenters] ON [production].[workcenters]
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
                    ''production.workcenters'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [production].[workcenters] ENABLE TRIGGER [trg_audit_production_workcenters]
GO

-- ##### VISTAS (16) — IF NOT EXISTS #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[production].[v_active_incidents]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW production.v_active_incidents AS
SELECT
    i.id,
    i.report_code,
    i.incident_category,
    i.severity,
    i.description,
    i.machine_stopped,
    i.stop_duration_min,
    i.status,
    s.first_name + '' '' + s.last_name AS operator_name,
    m.name AS machine_name,
    i.created_at,
    DATEDIFF(MINUTE, i.created_at, GETUTCDATE()) AS minutes_open
FROM production.incident_quick_report i
LEFT JOIN box00_adn.staff s ON i.operator_id = s.id
LEFT JOIN master.machines m ON i.machine_id = m.id
WHERE i.status NOT IN (''resolved'', ''closed'');
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[production].[v_active_sessions]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW production.v_active_sessions AS
SELECT
    tb.id,
    tb.session_type,
    tb.started_at,
    DATEDIFF(MINUTE, tb.started_at, GETUTCDATE()) AS minutes_active,
    tb.incident_count,
    tb.stop_time_min,
    tb.parts_produced,
    s.first_name + '' '' + s.last_name AS operator_name,
    m.name AS machine_name,
    d.die_number
FROM production.three_button_sessions tb
LEFT JOIN box00_adn.staff s ON tb.operator_id = s.id
LEFT JOIN master.machines m ON tb.machine_id = m.id
LEFT JOIN engineering.dies d ON tb.die_id = d.id
WHERE tb.status = ''active'';
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[production].[v_active_sessions_health]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW production.v_active_sessions_health
AS
/*
  Vista    : production.v_active_sessions_health
  PropÃ³sito: Mostrar en tiempo real el estado de todas las sesiones activas
             (ended_at IS NULL) con su salud de heartbeat.
  Estados:
    HEALTHY â€” sesiÃ³n activa con heartbeat reciente (dentro del umbral)
    STALE   â€” heartbeat retrasado o nunca recibido pero sin superar 2Ã— timeout
    ZOMBIE  â€” ya marcada is_zombie=1 o sin heartbeat > 2Ã— timeout
  Creada en: V231
*/
SELECT
    oms.id                                                                          AS session_id,
    -- ERR-3: box00_adn.staff no tiene full_name â†’ usar first_name + last_name
    s.first_name + N'' '' + s.last_name                                               AS operator_name,
    m.name                                                                          AS machine_name,
    m.asset_code                                                                    AS machine_asset_code,
    oms.started_at,
    oms.last_heartbeat_at,
    oms.heartbeat_timeout_seconds,
    oms.is_zombie,

    -- Segundos transcurridos desde el Ãºltimo heartbeat (NULL si nunca hubo)
    DATEDIFF(SECOND, oms.last_heartbeat_at, SYSUTCDATETIME())                       AS seconds_since_last_heartbeat,

    -- Estado de salud de la sesiÃ³n
    CASE
        WHEN oms.is_zombie = 1
            THEN N''ZOMBIE''
        WHEN oms.last_heartbeat_at IS NULL
            THEN N''STALE''
        WHEN DATEDIFF(SECOND, oms.last_heartbeat_at, SYSUTCDATETIME())
                > (oms.heartbeat_timeout_seconds * 2)
            THEN N''ZOMBIE''
        WHEN DATEDIFF(SECOND, oms.last_heartbeat_at, SYSUTCDATETIME())
                > oms.heartbeat_timeout_seconds
            THEN N''STALE''
        ELSE N''HEALTHY''
    END                                                                             AS health_status,

    -- Minutos totales de sesiÃ³n hasta ahora
    ROUND(
        CAST(DATEDIFF(SECOND, oms.started_at, SYSUTCDATETIME()) AS FLOAT) / 60.0,
        1
    )                                                                               AS total_minutes_open
FROM       production.operator_machine_sessions oms
INNER JOIN box00_adn.staff                      s  ON s.id  = oms.operator_id
INNER JOIN master.machines                      m  ON m.id  = oms.machine_id
WHERE  oms.ended_at IS NULL;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[production].[v_carbon_footprint_input]'))
EXEC dbo.sp_executesql @statement = N'
CREATE   VIEW production.v_carbon_footprint_input
AS
/*
  Vista   : production.v_carbon_footprint_input
  Proposito: Proveer al modulo de sostenibilidad los segundos de actividad
             productiva e inactividad de cada maquina, necesarios para calcular
             la huella de carbono diferenciada (potencia nominal activa vs
             potencia en standby).
  Granularidad: sesion individual. El modulo de sostenibilidad debe agregar
                por maquina/turno/dia segun necesidad.
  Actualizada en: V230 (esquema verificado)
*/
SELECT
    oms.id                                                              AS session_id,
    oms.machine_id,
    m.asset_code                                                        AS machine_code,
    m.name                                                              AS machine_name,
    oms.operator_checkin_at                                             AS session_date_ref,

    -- Segundos con maquina en marcha (consume potencia nominal)
    oms.productive_seconds,

    -- Segundos de espera post-maquina antes de checkout (consume standby)
    oms.idle_seconds,

    -- Segundos de preparacion pre-arranque (consumo tipicamente bajo/standby)
    oms.setup_seconds,

    -- Total segundos de la sesion
    oms.total_session_seconds,

    -- Si la senal es autoritativa (sensor real), la precision del calculo CO2 es mayor
    oms.signal_authoritative,
    oms.plc_signal_source,

    -- Tasa de coste para calculos de coste energetico por hora
    m.machine_rate_eur_hour,

    oms.company_id

FROM       production.operator_machine_sessions oms
INNER JOIN master.machines                      m ON m.id = oms.machine_id;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[production].[v_checkout_reasons_by_category]'))
EXEC dbo.sp_executesql @statement = N'
-- ---- Vista 1: por categoria ----
CREATE   VIEW production.v_checkout_reasons_by_category
AS
/*
  Vista   : production.v_checkout_reasons_by_category
  Scope   : Sesiones cerradas en los ultimos 31 dias (ventana deslizante).
  Uso BI  : Tabla dinamica de paradas por categoria de motivo y severidad.
            Permite identificar que categorias acumulan mas anomalias y ACRs.
  Actualizada en: V233 (esquema verificado)
*/
SELECT
    crc.category,
    crc.severity,
    COUNT(*)                                        AS total_sesiones,
    SUM(CAST(crc.is_anomaly AS INT))                AS total_anomalias,
    SUM(
        CASE
            WHEN crc.requires_root_cause = 1
             AND oms.root_cause_analysis_id IS NULL THEN 1
            ELSE 0
        END
    )                                               AS acr_pendientes,
    SUM(CAST(crc.generates_predictive_signal AS INT))
                                                    AS senales_predictivas
FROM production.operator_machine_sessions oms
INNER JOIN production.checkout_reason_codes crc
        ON crc.id = oms.checkout_reason_id
WHERE oms.ended_at IS NOT NULL
  AND oms.ended_at >= DATEADD(DAY, -31, SYSUTCDATETIME())
GROUP BY crc.category, crc.severity;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[production].[v_checkout_reasons_by_machine]'))
EXEC dbo.sp_executesql @statement = N'
-- ---- Vista 3: por maquina ----
CREATE   VIEW production.v_checkout_reasons_by_machine
AS
/*
  Vista   : production.v_checkout_reasons_by_machine
  Scope   : Sesiones cerradas en los ultimos 31 dias.
  Uso BI  : Resumen de salud por maquina: cierres totales, anomalos, severidad
            maxima y ACRs pendientes. Permite detectar maquinas problematicas.
            Incluye el nombre de maquina para evitar JOINs en el informe BI.
            VERIFICADO: columna name NVARCHAR(300) en master.machines.
  Actualizada en: V233 (esquema verificado)
*/
SELECT
    oms.machine_id,
    m.name                                          AS machine_name,
    m.asset_code                                    AS machine_asset_code,
    COUNT(*)                                        AS total_cierres,
    SUM(CAST(crc.is_anomaly AS INT))                AS cierres_anomalos,
    MAX(crc.severity)                               AS severidad_maxima,
    SUM(
        CASE
            WHEN crc.requires_root_cause = 1
             AND oms.root_cause_analysis_id IS NULL THEN 1
            ELSE 0
        END
    )                                               AS acr_pendientes
FROM production.operator_machine_sessions oms
INNER JOIN production.checkout_reason_codes crc
        ON crc.id = oms.checkout_reason_id
INNER JOIN master.machines m
        ON m.id = oms.machine_id
WHERE oms.ended_at IS NOT NULL
  AND oms.ended_at >= DATEADD(DAY, -31, SYSUTCDATETIME())
GROUP BY oms.machine_id, m.name, m.asset_code;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[production].[v_checkout_reasons_top_anomalies]'))
EXEC dbo.sp_executesql @statement = N'
-- ---- Vista 2: top anomalias ----
CREATE   VIEW production.v_checkout_reasons_top_anomalies
AS
/*
  Vista   : production.v_checkout_reasons_top_anomalies
  Scope   : Sesiones cerradas en los ultimos 31 dias. Solo motivos anormales.
  Uso BI  : Ranking de los 10 motivos de parada anormal ponderados por
            ocurrencias x severidad. Prioriza que problemas atender primero.
  Actualizada en: V233 (esquema verificado)
*/
SELECT TOP 10
    crc.code                                        AS reason_code,
    crc.label                                       AS reason_label,
    crc.category,
    crc.severity,
    COUNT(*)                                        AS ocurrencias,
    COUNT(*) * crc.severity                         AS indice_prioridad,
    SUM(
        CASE
            WHEN crc.requires_root_cause = 1
             AND oms.root_cause_analysis_id IS NULL THEN 1
            ELSE 0
        END
    )                                               AS acr_pendientes,
    ROW_NUMBER() OVER (
        ORDER BY COUNT(*) * crc.severity DESC,
                 COUNT(*) DESC
    )                                               AS ranking
FROM production.operator_machine_sessions oms
INNER JOIN production.checkout_reason_codes crc
        ON crc.id = oms.checkout_reason_id
WHERE oms.ended_at IS NOT NULL
  AND oms.ended_at >= DATEADD(DAY, -31, SYSUTCDATETIME())
  AND crc.is_anomaly = 1
GROUP BY crc.code, crc.label, crc.category, crc.severity;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[production].[v_downtime_pareto]'))
EXEC dbo.sp_executesql @statement = N'
CREATE   VIEW production.v_downtime_pareto AS
WITH raw_data AS (
    SELECT
        ms.stop_category,
        ms.machine_id,
        m.asset_code,
        m.name AS machine_name,
        COUNT(*) AS stop_count,
        SUM(ms.duration_seconds) AS total_seconds,
        SUM(ms.duration_seconds) / 60.0 AS total_minutes
    FROM production.micro_stops ms
    LEFT JOIN master.machines m ON m.id = ms.machine_id
    GROUP BY ms.stop_category, ms.machine_id, m.asset_code, m.name
),
ranked AS (
    SELECT *,
        SUM(total_seconds) OVER (ORDER BY total_seconds DESC) AS cumulative_seconds,
        SUM(total_seconds) OVER () AS grand_total_seconds
    FROM raw_data
)
SELECT
    stop_category,
    machine_id,
    asset_code,
    machine_name,
    stop_count,
    total_seconds,
    CAST(total_minutes AS DECIMAL(12,1)) AS total_minutes,
    CASE WHEN grand_total_seconds > 0
        THEN CAST(100.0 * cumulative_seconds / grand_total_seconds AS DECIMAL(5,2))
        ELSE 0 END AS cumulative_pct
FROM ranked' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[production].[v_machine_operator_status]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW production.v_machine_operator_status AS
  SELECT m.id AS machine_id, m.company_id, m.name AS machine_name, m.machine_category,
    oms.operator_id, s.first_name + N'' '' + s.last_name AS operator_name, oms.role,
    CASE WHEN oms.id IS NULL THEN N''libre'' ELSE N''ocupada'' END AS occupancy_status
  FROM master.machines m
  LEFT JOIN production.operator_machine_sessions oms ON oms.machine_id = m.id AND oms.is_active = 1 AND oms.ended_at IS NULL
  LEFT JOIN box00_adn.staff s ON s.id = oms.operator_id
  WHERE m.is_active = 1' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[production].[v_metrics_clean]'))
EXEC dbo.sp_executesql @statement = N'
-- ============================================================================
-- BLOQUE 5: Vista v_metrics_clean â€” excluye training y disputadas
-- ============================================================================

CREATE   VIEW production.v_metrics_clean
AS
SELECT *
FROM production.operator_machine_sessions
WHERE is_active = 1
  AND is_training_session = 0
  AND is_disputed = 0;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[production].[v_operator_current_assignments]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW production.v_operator_current_assignments AS
  SELECT oms.operator_id, oms.company_id,
    s.first_name + N'' '' + s.last_name AS operator_name,
    COUNT(*) AS machine_count,
    STRING_AGG(m.name, '', '') AS machines_list,
    MAX(CASE WHEN oms.role = ''primary'' THEN m.name END) AS primary_machine,
    SUM(oms.cost_allocation_pct) AS total_allocation_pct
  FROM production.operator_machine_sessions oms
  INNER JOIN box00_adn.staff s ON s.id = oms.operator_id
  INNER JOIN master.machines m ON m.id = oms.machine_id
  WHERE oms.is_active = 1 AND oms.ended_at IS NULL
  GROUP BY oms.operator_id, oms.company_id, s.first_name, s.last_name' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[production].[v_production_dashboard]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW production.v_production_dashboard AS
SELECT
    po.po_number, po.status,
    po.quantity_ordered, po.quantity_produced, po.quantity_scrap, po.quantity_good,
    po.oee_overall_pct, po.cost_per_piece_eur,
    po.planned_start, po.actual_start, po.actual_end,
    d.die_number, p.internal_code AS product_code,
    c.customer_name,
    wc.workcenter_name, wc.workcenter_code,
    sh.shift_name,
    CASE WHEN po.quantity_ordered > 0
        THEN ROUND(CAST(po.quantity_good AS DECIMAL) / po.quantity_ordered * 100, 1)
        ELSE NULL
    END AS completion_pct,
    comp.name AS empresa
FROM production.production_orders po
JOIN engineering.dies d ON d.id = po.die_id
JOIN box00_adn.companies comp ON comp.id = po.company_id
LEFT JOIN engineering.products p ON p.id = po.product_id
LEFT JOIN engineering.customers c ON c.id = po.customer_id
LEFT JOIN production.workcenters wc ON wc.id = po.workcenter_id
LEFT JOIN production.shifts sh ON sh.id = po.shift_id
WHERE po.is_active = 1;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[production].[v_session_continuity]'))
EXEC dbo.sp_executesql @statement = N'
CREATE   VIEW production.v_session_continuity
AS
SELECT
    operator_id,
    prev_session_id,
    session_id,
    prev_ended_at,
    started_at,
    gap_seconds,
    CASE
        WHEN prev_ended_at IS NULL THEN ''first_session''
        WHEN gap_seconds < 0 THEN ''overlap_detected''
        WHEN gap_seconds <= 60 THEN ''continuous_ok''
        WHEN gap_seconds <= 600 THEN ''short_gap''
        ELSE ''long_gap_review''
    END AS continuity_status
FROM (
    SELECT
        operator_id,
        id AS session_id,
        started_at,
        ended_at,
        LAG(ended_at) OVER (PARTITION BY operator_id ORDER BY started_at) AS prev_ended_at,
        LAG(id) OVER (PARTITION BY operator_id ORDER BY started_at) AS prev_session_id,
        DATEDIFF(SECOND,
            LAG(ended_at) OVER (PARTITION BY operator_id ORDER BY started_at),
            started_at) AS gap_seconds
    FROM production.operator_machine_sessions
    WHERE is_active = 1
) o;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[production].[v_session_time_breakdown]'))
EXEC dbo.sp_executesql @statement = N'
CREATE   VIEW production.v_session_time_breakdown
AS
/*
  Vista   : production.v_session_time_breakdown
  Proposito: Desglose temporal de cada sesion operario-maquina en minutos.
             Senal de mejora MTM cuando setup > 10 min (setup_suspicious = 1).
  Actualizada en: V230 (esquema verificado)
  Nota: operator_name usa first_name + '' '' + last_name (sin columna full_name).
*/
SELECT
    oms.id                                                              AS session_id,
    s.employee_code                                                     AS operator_code,
    s.first_name + N'' '' + s.last_name                                  AS operator_name,
    m.asset_code                                                        AS machine_code,
    m.name                                                              AS machine_name,
    oms.operator_checkin_at,
    oms.operator_checkout_at,
    oms.machine_start_at,
    oms.machine_end_at,
    oms.signal_authoritative,
    oms.plc_signal_source,

    -- Minutos redondeados a 2 decimales para legibilidad en reportes BI
    ROUND(CAST(oms.setup_seconds        AS FLOAT) / 60.0, 2)           AS setup_minutes,
    ROUND(CAST(oms.productive_seconds   AS FLOAT) / 60.0, 2)           AS productive_minutes,
    ROUND(CAST(oms.idle_seconds         AS FLOAT) / 60.0, 2)           AS idle_minutes,
    ROUND(CAST(oms.total_session_seconds AS FLOAT) / 60.0, 2)          AS total_minutes,

    -- Sesgo bruto entre fichaje operario y arranque maquina (segundos)
    DATEDIFF(SECOND, oms.operator_checkin_at, oms.machine_start_at)    AS checkin_to_machinestart_seconds,

    -- Flag: setup > 600 s (10 min) => posible oportunidad de mejora MTM
    CASE
        WHEN oms.setup_seconds > 600 THEN CAST(1 AS BIT)
        ELSE                              CAST(0 AS BIT)
    END                                                                 AS setup_suspicious,

    oms.role                                                            AS session_role,
    oms.cost_allocation_pct,
    oms.company_id

FROM       production.operator_machine_sessions oms
INNER JOIN box00_adn.staff                      s  ON s.id = oms.operator_id
INNER JOIN master.machines                      m  ON m.id = oms.machine_id;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[production].[v_staff_time_today]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW production.v_staff_time_today AS
SELECT
    te.staff_id,
    CONCAT(s.first_name, '' '', s.last_name) AS nombre,
    te.activity_type,
    te.activity_description,
    te.start_at,
    te.end_at,
    te.duration_minutes,
    te.auto_closed,
    CASE WHEN te.end_at IS NULL THEN 1 ELSE 0 END AS en_curso,
    wc.workcenter_name,
    comp.name AS empresa
FROM production.time_entries te
JOIN box00_adn.staff s ON s.id = te.staff_id
JOIN box00_adn.companies comp ON comp.id = te.company_id
LEFT JOIN production.workcenters wc ON wc.id = te.workcenter_id
WHERE te.is_active = 1
  AND CAST(te.start_at AS DATE) = CAST(GETDATE() AS DATE);
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[production].[v_time_breakdown_by_category]'))
EXEC dbo.sp_executesql @statement = N'
-- ============================================================================
-- BLOQUE 9: Vista v_session_time_breakdown_by_category
-- ============================================================================

CREATE   VIEW production.v_time_breakdown_by_category
AS
SELECT
    sts.session_id,
    op.first_name + N'' '' + op.last_name AS operario,
    m.asset_code AS maquina,
    sts.time_category,
    SUM(DATEDIFF(SECOND, sts.segment_started_at, ISNULL(sts.segment_ended_at, SYSUTCDATETIME()))) AS total_segundos,
    COUNT(*) AS num_segmentos
FROM production.session_time_segments sts
INNER JOIN production.operator_machine_sessions s ON s.id = sts.session_id
INNER JOIN box00_adn.staff op ON op.id = s.operator_id
INNER JOIN master.machines m ON m.id = s.machine_id
GROUP BY sts.session_id, op.first_name, op.last_name, m.asset_code, sts.time_category;
' 
GO

-- ##### FUNCIONES (0) — IF NOT EXISTS #####
GO

-- ##### PROCEDIMIENTOS (15) — CREATE OR ALTER #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE OR ALTER PROCEDURE production.sp_detect_and_close_zombie_sessions
AS
/*
  Procedimiento: production.sp_detect_and_close_zombie_sessions
  Parametros   : ninguno
  Proposito    : Detectar sesiones "zombie" (abiertas sin heartbeat dentro del
                 umbral configurado por sesion) y cerrarlas en una transaccion
                 atomica. Cada cierre queda auditado en maintenance.audit_ledger.
  Retorna      : resultado SELECT con recuento de sesiones cerradas.
  Uso tipico   : llamar desde SQL Server Agent Job cada 30 segundos
                 (PAVERBD_DETECT_ZOMBIE_SESSIONS).
  Recreado en  : V234 (fix RAISERROR multi-linea)

  ATOMICIDAD:
    SET XACT_ABORT ON garantiza rollback automatico si cualquier sentencia
    falla dentro de la transaccion explicita.

  SEGURIDAD ended_at:
    ended_at = CASE
                 WHEN last_heartbeat_at IS NOT NULL
                  AND last_heartbeat_at >= started_at THEN last_heartbeat_at
                 ELSE @ahora
               END
    Garantiza ended_at >= started_at (respeta CK_oms_checkout_gte_checkin).

  AUDITORIA:
    maintenance.audit_ledger â€” tabla canonica verificada.
    Firma: table_name, record_id, action, new_values, performed_by,
           performed_at, company_id, is_active, created_at, modified_at.
*/
SET NOCOUNT ON;
SET XACT_ABORT ON;

DECLARE @zombies_cerradas   INT             = 0;
DECLARE @zombie_reason_id   UNIQUEIDENTIFIER;
DECLARE @ahora              DATETIME2       = SYSUTCDATETIME();

BEGIN TRY

    -- Obtener ID del motivo ZOMBIE_TIMEOUT (V233 garantiza que existe)
    SELECT @zombie_reason_id = id
    FROM   production.checkout_reason_codes
    WHERE  code = N'ZOMBIE_TIMEOUT';

    IF @zombie_reason_id IS NULL
    BEGIN
        -- FIX: variable declarada antes del RAISERROR
        DECLARE @msg_zombie NVARCHAR(2000) = N'[sp_detect_zombie] Codigo ZOMBIE_TIMEOUT no encontrado en checkout_reason_codes. Asegurese de que V233 esta aplicada antes de ejecutar este SP.';
        RAISERROR(@msg_zombie, 16, 1);
        RETURN;
    END

    -- ----------------------------------------------------------------
    -- PASO 1: Detectar â€” identificar sesiones zombie en tabla temporal
    -- ----------------------------------------------------------------
    CREATE TABLE #zombies_detectadas (
        session_id              UNIQUEIDENTIFIER NOT NULL,
        operator_id             UNIQUEIDENTIFIER NOT NULL,
        machine_id              UNIQUEIDENTIFIER NOT NULL,
        company_id              UNIQUEIDENTIFIER NULL,
        started_at              DATETIME2        NOT NULL,
        last_heartbeat_at       DATETIME2        NULL,
        -- ended_at calculado respetando CK_oms_checkout_gte_checkin
        ended_at_calculado      DATETIME2        NOT NULL
    );

    INSERT INTO #zombies_detectadas (
        session_id, operator_id, machine_id, company_id,
        started_at, last_heartbeat_at, ended_at_calculado
    )
    SELECT
        oms.id,
        oms.operator_id,
        oms.machine_id,
        oms.company_id,
        oms.started_at,
        oms.last_heartbeat_at,
        -- Si last_heartbeat_at es valido y >= started_at â†’ usarlo como ended_at
        -- Si no â†’ usar @ahora
        CASE
            WHEN oms.last_heartbeat_at IS NOT NULL
             AND oms.last_heartbeat_at >= oms.started_at
            THEN oms.last_heartbeat_at
            ELSE @ahora
        END AS ended_at_calculado
    FROM  production.operator_machine_sessions oms
    WHERE oms.ended_at   IS NULL
      AND oms.is_zombie  = 0
      AND (
            -- Caso A: hay heartbeats pero el ultimo supero el timeout
            (    oms.last_heartbeat_at IS NOT NULL
             AND oms.last_heartbeat_at < DATEADD(SECOND, -oms.heartbeat_timeout_seconds, @ahora)
            )
            OR
            -- Caso B: nunca hubo heartbeat y la sesion lleva mas de timeout_seconds abierta
            (    oms.last_heartbeat_at IS NULL
             AND oms.started_at < DATEADD(SECOND, -oms.heartbeat_timeout_seconds, @ahora)
            )
          );

    SET @zombies_cerradas = @@ROWCOUNT;

    IF @zombies_cerradas > 0
    BEGIN

        BEGIN TRANSACTION;

            -- ----------------------------------------------------------------
            -- PASO 2: Cerrar â€” marcar y cerrar las sesiones zombie
            -- ----------------------------------------------------------------
            UPDATE oms
            SET
                oms.is_zombie               = 1,
                oms.zombie_detected_at      = @ahora,
                oms.zombie_closed_by_system = 1,
                oms.ended_at                = z.ended_at_calculado,
                oms.operator_checkout_at    = z.ended_at_calculado,
                oms.checkout_reason_id      = @zombie_reason_id
            FROM  production.operator_machine_sessions oms
            INNER JOIN #zombies_detectadas z ON z.session_id = oms.id;

            -- ----------------------------------------------------------------
            -- PASO 3: Auditar â€” registrar en maintenance.audit_ledger
            -- Firma canonica verificada:
            --   table_name, record_id, action, new_values, performed_by,
            --   performed_at, company_id, is_active, created_at, modified_at
            -- ----------------------------------------------------------------
            INSERT INTO maintenance.audit_ledger (
                table_name,
                record_id,
                action,
                new_values,
                performed_by,
                performed_at,
                company_id,
                is_active,
                created_at,
                modified_at
            )
            SELECT
                N'production.operator_machine_sessions',
                z.session_id,
                N'SESSION_ZOMBIE_CLOSED',
                CONCAT(
                    N'{"session_id":"',           CAST(z.session_id AS NVARCHAR(36)),
                    N'","operator_id":"',          CAST(z.operator_id AS NVARCHAR(36)),
                    N'","machine_id":"',           CAST(z.machine_id  AS NVARCHAR(36)),
                    N'","last_heartbeat_at":"',
                        ISNULL(CONVERT(NVARCHAR(30), z.last_heartbeat_at, 126), N'null'),
                    N'","ended_at_aplicado":"',
                        CONVERT(NVARCHAR(30), z.ended_at_calculado, 126),
                    N'","closed_at":"',            CONVERT(NVARCHAR(30), @ahora, 126),
                    N'"}'
                ),
                ISNULL(CAST(SESSION_CONTEXT(N'user_id') AS UNIQUEIDENTIFIER),
                       '00000000-0000-0000-0000-000000000000'),
                @ahora,
                z.company_id,
                1,
                @ahora,
                @ahora
            FROM #zombies_detectadas z;

        COMMIT TRANSACTION;

    END

    DROP TABLE #zombies_detectadas;

    -- Devolver recuento para que el Agent Job pueda loguearlo
    SELECT @zombies_cerradas AS zombies_cerradas;

    IF @zombies_cerradas > 0
        PRINT '[sp_detect_zombie] Sesiones zombie cerradas: '
              + CAST(@zombies_cerradas AS NVARCHAR(10));
    ELSE
        PRINT '[sp_detect_zombie] Ninguna sesion zombie detectada.';

END TRY
BEGIN CATCH

    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    IF OBJECT_ID('tempdb..#zombies_detectadas') IS NOT NULL
        DROP TABLE #zombies_detectadas;

    PRINT '[ERROR] sp_detect_and_close_zombie_sessions: ' + ERROR_MESSAGE();
    THROW;

END CATCH;

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

-- ============================================================================
-- BLOQUE 3: SP production.sp_dispute_session â€” operario puede disputar
-- Experto 32: derecho de disputa con audit
-- ============================================================================

CREATE OR ALTER PROCEDURE production.sp_dispute_session
    @session_id     UNIQUEIDENTIFIER,
    @operator_id    UNIQUEIDENTIFIER,
    @reason         NVARCHAR(1000)
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        
    SET NOCOUNT ON;

    -- Verificar que el operario disputa SU PROPIA sesion (anti-suplantacion)
    DECLARE @session_owner UNIQUEIDENTIFIER;
    SELECT @session_owner = operator_id FROM production.operator_machine_sessions WHERE id = @session_id;

    IF @session_owner IS NULL
    BEGIN
        DECLARE @msg_no_session NVARCHAR(200) = N'sp_dispute_session: session_id no existe';
        RAISERROR(@msg_no_session, 16, 1);
        RETURN;
    END

    IF @session_owner <> @operator_id
    BEGIN
        DECLARE @msg_not_owner NVARCHAR(300) = N'sp_dispute_session: solo el propio operario puede disputar su sesion';
        RAISERROR(@msg_not_owner, 16, 1);
        RETURN;
    END

    UPDATE production.operator_machine_sessions
    SET is_disputed = 1,
        dispute_reason = @reason,
        disputed_by = @operator_id,
        disputed_at = SYSUTCDATETIME()
    WHERE id = @session_id;

    -- Audit en maintenance.audit_ledger
    DECLARE @company_id UNIQUEIDENTIFIER = (SELECT company_id FROM production.operator_machine_sessions WHERE id = @session_id);
    INSERT INTO maintenance.audit_ledger
        (table_name, record_id, action, new_values, performed_by, performed_at,
         company_id, is_active, created_at, modified_at)
    VALUES
        ('production.operator_machine_sessions', @session_id, 'SESSION_DISPUTED',
         CONCAT(N'{"reason":"', LEFT(@reason, 200), N'"}'),
         @operator_id, SYSUTCDATETIME(), @company_id, 1, SYSUTCDATETIME(), SYSUTCDATETIME());

    SELECT @session_id AS session_id, 1 AS disputed;

    END TRY
    BEGIN CATCH
        INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message)
        VALUES ('production', 'sp_dispute_session', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE());
        THROW;
    END CATCH
END
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

-- ============================================================================
-- BLOQUE 8: SP production.sp_kiosk_change_time_category
-- Operario cambia categoria de tiempo (cierra segmento anterior, abre nuevo)
-- ============================================================================

CREATE OR ALTER PROCEDURE production.sp_kiosk_change_time_category
    @session_id     UNIQUEIDENTIFIER,
    @operator_id    UNIQUEIDENTIFIER,
    @new_category   NVARCHAR(20),
    @notes          NVARCHAR(500) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @owner UNIQUEIDENTIFIER;
    SELECT @owner = operator_id FROM production.operator_machine_sessions WHERE id = @session_id AND ended_at IS NULL;
    IF @owner IS NULL OR @owner <> @operator_id
    BEGIN
        DECLARE @msg NVARCHAR(200) = N'session_id no abierta o no es tuya';
        RAISERROR(@msg, 16, 1);
        RETURN;
    END

    BEGIN TRANSACTION;

    -- Cerrar segmento abierto si existe
    UPDATE production.session_time_segments
    SET segment_ended_at = SYSUTCDATETIME()
    WHERE session_id = @session_id AND segment_ended_at IS NULL;

    -- Abrir nuevo segmento
    INSERT INTO production.session_time_segments
        (session_id, segment_started_at, time_category, notes)
    VALUES
        (@session_id, SYSUTCDATETIME(), @new_category, @notes);

    -- Actualizar primary_time_category de la sesion
    UPDATE production.operator_machine_sessions
    SET primary_time_category = @new_category
    WHERE id = @session_id;

    COMMIT TRANSACTION;

    SELECT @session_id AS session_id, @new_category AS active_category;
END;

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

-- ============================================================================
-- BLOQUE 7: SP dispute_my_session â€” wrapper de sp_dispute_session
-- ============================================================================

CREATE OR ALTER PROCEDURE production.sp_kiosk_dispute_my_session
    @session_id    UNIQUEIDENTIFIER,
    @operator_id   UNIQUEIDENTIFIER,
    @reason        NVARCHAR(1000)
AS
    SET NOCOUNT ON;

BEGIN
    EXEC production.sp_dispute_session @session_id, @operator_id, @reason;
END;

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE OR ALTER PROCEDURE production.sp_kiosk_end_session
    @session_id              UNIQUEIDENTIFIER,
    @operator_id             UNIQUEIDENTIFIER,
    @checkout_reason_code    NVARCHAR(40),
    @checkout_notes          NVARCHAR(500) = NULL,
    @parts_produced          INT           = NULL,
    @parts_scrap             INT           = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        DECLARE @session_owner UNIQUEIDENTIFIER, @already_closed BIT;
        SELECT @session_owner = operator_id,
               @already_closed = CASE WHEN ended_at IS NOT NULL THEN 1 ELSE 0 END
        FROM production.operator_machine_sessions
        WHERE id = @session_id;

        IF @session_owner IS NULL
        BEGIN
            RAISERROR(N'session_id no existe', 16, 1);
            RETURN;
        END

        IF @session_owner <> @operator_id
        BEGIN
            RAISERROR(N'Solo puedes cerrar tu propia sesion', 16, 1);
            RETURN;
        END

        IF @already_closed = 1
        BEGIN
            RAISERROR(N'La sesion ya fue cerrada previamente. Recarga el estado.', 16, 1);
            RETURN;
        END

        DECLARE @checkout_reason_id UNIQUEIDENTIFIER;
        SELECT @checkout_reason_id = id
        FROM production.checkout_reason_codes
        WHERE code = @checkout_reason_code AND is_active = 1;

        IF @checkout_reason_id IS NULL
        BEGIN
            DECLARE @msg_no_reason NVARCHAR(300) = N'checkout_reason_code no valido o inactivo: ' + @checkout_reason_code;
            RAISERROR(@msg_no_reason, 16, 1);
            RETURN;
        END

        UPDATE production.operator_machine_sessions
        SET ended_at             = SYSUTCDATETIME(),
            operator_checkout_at = SYSUTCDATETIME(),
            checkout_reason_id   = @checkout_reason_id,
            checkout_notes       = @checkout_notes,
            parts_produced_count = ISNULL(@parts_produced, parts_produced_count),
            parts_scrap_count    = ISNULL(@parts_scrap, parts_scrap_count)
        WHERE id = @session_id
          AND ended_at IS NULL;

        DECLARE @affected INT = @@ROWCOUNT;

        IF @affected <> 1
        BEGIN
            DECLARE @msg_race NVARCHAR(300) =
                N'La sesion fue cerrada concurrentemente por otro proceso (filas afectadas: '
                + CAST(@affected AS VARCHAR) + N'). Recarga e intenta de nuevo.';
            RAISERROR(@msg_race, 16, 1);
            RETURN;
        END

        SELECT @session_id AS session_id, N'OK: sesion cerrada' AS mensaje;
    END TRY
    BEGIN CATCH
        IF OBJECT_ID('dbo.sp_error_log','U') IS NOT NULL
        BEGIN
            INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message)
            VALUES ('production', 'sp_kiosk_end_session', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE());
        END;
        ;THROW;
    END CATCH;
END;

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

-- ============================================================================
-- BLOQUE 8: SP get_machine_status â€” operario consulta estado de su maquina
-- ============================================================================

CREATE OR ALTER PROCEDURE production.sp_kiosk_get_machine_status
    @machine_id UNIQUEIDENTIFIER
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        m.id,
        m.asset_code,
        m.name,
        m.machine_category,
        m.status,
        m.machine_rate_eur_hour,
        m.target_oee_pct,
        m.last_maintenance_date,
        m.next_maintenance_date,
        DATEDIFF(DAY, GETDATE(), m.next_maintenance_date) AS dias_a_mantenimiento,
        m.is_iot_connected,
        d.department_code,
        d.department_name
    FROM master.machines AS m
    LEFT JOIN master.departments AS d ON d.id = m.department_id
    WHERE m.id = @machine_id;
END;

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

-- ============================================================================
-- BLOQUE 5: SP get_my_efficiency â€” eficiencia del dia
-- Resuelve obsesion Experto 24 (RRHH/Cambio): "el operario debe ver su eficiencia"
-- ============================================================================

CREATE OR ALTER PROCEDURE production.sp_kiosk_get_my_efficiency
    @operator_id UNIQUEIDENTIFIER,
    @days        INT = 1   -- por defecto, hoy
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        op.first_name + N' ' + op.last_name           AS operario,
        COUNT(s.id)                                    AS sesiones_total,
        SUM(ISNULL(s.duration_minutes, 0))             AS minutos_total,
        SUM(ISNULL(s.productive_seconds, 0)) / 60      AS minutos_productivos,
        SUM(ISNULL(s.parts_produced_count, 0))         AS piezas_producidas,
        SUM(ISNULL(s.parts_scrap_count, 0))            AS piezas_scrap,
        CASE WHEN SUM(ISNULL(s.parts_produced_count, 0)) > 0 THEN
            CAST((SUM(ISNULL(s.parts_produced_count, 0)) - SUM(ISNULL(s.parts_scrap_count, 0))) * 100.0 /
                 SUM(s.parts_produced_count) AS DECIMAL(5,2))
        ELSE NULL END                                   AS calidad_pct,
        CASE WHEN SUM(ISNULL(s.duration_minutes, 0)) > 0 THEN
            CAST((SUM(ISNULL(s.productive_seconds, 0)) / 60.0) * 100.0 /
                 SUM(s.duration_minutes) AS DECIMAL(5,2))
        ELSE NULL END                                   AS rendimiento_pct
    FROM production.operator_machine_sessions AS s
    INNER JOIN box00_adn.staff AS op ON op.id = s.operator_id
    WHERE s.operator_id = @operator_id
      AND s.is_training_session = 0
      AND s.is_disputed = 0
      AND s.started_at >= DATEADD(DAY, -@days, SYSUTCDATETIME())
    GROUP BY op.first_name, op.last_name;
END;

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

-- ============================================================================
-- BLOQUE 6: SP get_my_iluo â€” cualificaciones ILUO del operario
-- ============================================================================

CREATE OR ALTER PROCEDURE production.sp_kiosk_get_my_iluo
    @operator_id UNIQUEIDENTIFIER
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        pt.code                              AS phase_code,
        pt.name                              AS phase_name,
        iq.level                             AS nivel_actual,
        dbo.fn_iluo_level_rank(iq.level)     AS rango,
        iq.expiry_date,
        iq.is_active,
        CASE
            WHEN iq.expiry_date IS NULL THEN N'sin caducidad'
            WHEN iq.expiry_date <= SYSUTCDATETIME() THEN N'CADUCADA'
            WHEN iq.expiry_date <= DATEADD(DAY, 30, SYSUTCDATETIME()) THEN N'caduca pronto'
            ELSE N'vigente'
        END                                  AS estado
    FROM rrhh.iluo_qualifications AS iq
    INNER JOIN master.manufacturing_phase_types AS pt ON pt.id = iq.phase_type_id
    WHERE iq.staff_id = @operator_id
    ORDER BY rango DESC, pt.code;
END;

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

-- ============================================================================
-- BLOQUE 10: SP heartbeat â€” operario panel envia heartbeat manual
-- ============================================================================

CREATE OR ALTER PROCEDURE production.sp_kiosk_heartbeat
    @session_id    UNIQUEIDENTIFIER,
    @operator_id   UNIQUEIDENTIFIER
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @owner UNIQUEIDENTIFIER;
    SELECT @owner = operator_id FROM production.operator_machine_sessions WHERE id = @session_id AND ended_at IS NULL;
    IF @owner IS NULL OR @owner <> @operator_id
    BEGIN
        DECLARE @msg NVARCHAR(200) = N'session_id no valida o no es tuya';
        RAISERROR(@msg, 16, 1);
        RETURN;
    END

    EXEC production.sp_session_heartbeat
        @session_id = @session_id,
        @source = N'operator_panel',
        @payload = NULL,
        @quality = N'good';

    SELECT N'OK' AS heartbeat;
END;

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

-- ============================================================================
-- BLOQUE 4: SP record_part â€” registrar pieza producida
-- ============================================================================

CREATE OR ALTER PROCEDURE production.sp_kiosk_record_part
    @session_id    UNIQUEIDENTIFIER,
    @operator_id   UNIQUEIDENTIFIER,
    @count_good    INT = 1,
    @count_scrap   INT = 0
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        
    SET NOCOUNT ON;

    DECLARE @session_owner UNIQUEIDENTIFIER;
    SELECT @session_owner = operator_id FROM production.operator_machine_sessions WHERE id = @session_id AND ended_at IS NULL;

    IF @session_owner IS NULL OR @session_owner <> @operator_id
    BEGIN
        DECLARE @msg_no_session NVARCHAR(300) = N'session_id no abierta o no pertenece al operario';
        RAISERROR(@msg_no_session, 16, 1);
        RETURN;
    END

    UPDATE production.operator_machine_sessions
    SET parts_produced_count = ISNULL(parts_produced_count, 0) + ISNULL(@count_good, 0),
        parts_scrap_count    = ISNULL(parts_scrap_count, 0)    + ISNULL(@count_scrap, 0)
    WHERE id = @session_id;

    SELECT @session_id AS session_id,
           parts_produced_count AS total_produced,
           parts_scrap_count    AS total_scrap
    FROM production.operator_machine_sessions WHERE id = @session_id;

    END TRY
    BEGIN CATCH
        INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message)
        VALUES ('production', 'sp_kiosk_record_part', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE());
        THROW;
    END CATCH
END
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE OR ALTER PROCEDURE production.sp_purge_old_heartbeats
    @dias_retencion INT = 90,
    @batch_size     INT = 10000
AS
/*
  Procedimiento: production.sp_purge_old_heartbeats
  ParÃ¡metros   :
    @dias_retencion : DÃ­as a conservar heartbeats (default 90).
    @batch_size     : Registros eliminados por iteraciÃ³n (default 10 000).
  PropÃ³sito    : Purgar en batches la tabla session_heartbeats para evitar
                 crecimiento indefinido. Elimina registros con
                 heartbeat_at < (hoy UTC - @dias_retencion).
  PolÃ­tica     : RetenciÃ³n 90 dÃ­as segÃºn Biblia Mecanizados.
  Uso tÃ­pico   : Llamar desde SQL Server Agent Job diario a las 04:00 UTC
                 (PAVERBD_PURGE_OLD_HEARTBEATS).
  Creado en    : V231
*/
SET NOCOUNT ON;

DECLARE @corte          DATETIME2 = DATEADD(DAY, -@dias_retencion, SYSUTCDATETIME());
DECLARE @total_purgados INT       = 0;
DECLARE @batch_purgados INT       = 1;

BEGIN TRY

    WHILE @batch_purgados > 0
    BEGIN
        DELETE TOP (@batch_size)
        FROM   production.session_heartbeats
        WHERE  heartbeat_at < @corte;

        SET @batch_purgados = @@ROWCOUNT;
        SET @total_purgados = @total_purgados + @batch_purgados;
    END

    PRINT '[sp_purge_old_heartbeats] Heartbeats purgados: '
          + CAST(@total_purgados AS NVARCHAR(10))
          + ' (corte: ' + CONVERT(NVARCHAR(30), @corte, 126) + ')';

    SELECT @total_purgados AS heartbeats_purgados;

END TRY
BEGIN CATCH
    PRINT '[ERROR] sp_purge_old_heartbeats: ' + ERROR_MESSAGE();
    THROW;
END CATCH;

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE OR ALTER PROCEDURE production.sp_purge_processed_predictive_signals
    @dias_retencion INT  = 30,
    @batch_size     INT  = 5000
AS
/*
  Procedimiento: production.sp_purge_processed_predictive_signals
  Parametros:
    @dias_retencion : Dias a conservar senales procesadas (default 30).
    @batch_size     : Registros eliminados por iteracion (default 5000).
  Proposito: Purgar la tabla predictive_signals_queue eliminando en batches
             los registros is_processed=1 mas antiguos del umbral de retencion,
             para evitar crecimiento indefinido de la tabla.
  Politica : Retencion 30 dias para senales procesadas.
             Senales no procesadas (is_processed=0) NUNCA se purgan aqui.
  Uso tipico: Llamar desde SQL Server Agent Job diario (03:00 UTC).
             EXEC production.sp_purge_processed_predictive_signals;
  Actualizado en: V233 (esquema verificado)
*/
SET NOCOUNT ON;

DECLARE @corte          DATETIME2 = DATEADD(DAY, -@dias_retencion, SYSUTCDATETIME());
DECLARE @total_purgadas INT       = 0;
DECLARE @batch_purgadas INT       = 1;

BEGIN TRY

    WHILE @batch_purgadas > 0
    BEGIN
        DELETE TOP (@batch_size)
        FROM   production.predictive_signals_queue
        WHERE  is_processed = 1
          AND  processed_at < @corte;

        SET @batch_purgadas = @@ROWCOUNT;
        SET @total_purgadas = @total_purgadas + @batch_purgadas;
    END

    PRINT N'[sp_purge_predictive_signals] Senales purgadas: '
          + CAST(@total_purgadas AS NVARCHAR(10))
          + N' (corte: ' + CONVERT(NVARCHAR(30), @corte, 126) + N')';

    SELECT @total_purgadas AS senales_purgadas;

END TRY
BEGIN CATCH
    PRINT N'[ERROR] sp_purge_processed_predictive_signals: ' + ERROR_MESSAGE();
    THROW;
END CATCH;

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE OR ALTER PROCEDURE production.sp_session_heartbeat
    @session_id UNIQUEIDENTIFIER,
    @source     NVARCHAR(30),
    @payload    NVARCHAR(500) = NULL,
    @quality    NVARCHAR(20)  = NULL
AS
/*
  Procedimiento: production.sp_session_heartbeat
  ParÃ¡metros   :
    @session_id : UUID de la sesiÃ³n que emite el heartbeat
    @source     : origen ('plc','operator_panel','iot_sensor','watchdog','manual')
    @payload    : JSON opcional con datos de proceso (RPM, temperatura, etc.)
    @quality    : calidad de seÃ±al ('good','degraded','bad'). Default: 'good'
  PropÃ³sito    : Punto de entrada Ãºnico para insertar heartbeats.
                 Si la sesiÃ³n estaba zombie Y zombie_closed_by_system = 1,
                 revierte el cierre automÃ¡tico y registra SESSION_ZOMBIE_REVIVED
                 en maintenance.audit_ledger.
                 Si zombie_closed_by_system = 0 (cierre manual), NO reabrir.
  Uso tÃ­pico   : Llamado por PLC/SCADA cada heartbeat_timeout_seconds/2.
  Creado en    : V231
*/
SET NOCOUNT ON;

DECLARE @is_zombie              BIT;
DECLARE @zombie_closed_by_sys   BIT;
DECLARE @session_exists         BIT             = 0;
DECLARE @ahora                  DATETIME2       = SYSUTCDATETIME();
DECLARE @session_company_id     UNIQUEIDENTIFIER;

BEGIN TRY

    -- Verificar existencia y estado de la sesiÃ³n; capturar company_id
    SELECT
        @is_zombie            = oms.is_zombie,
        @zombie_closed_by_sys = oms.zombie_closed_by_system,
        @session_company_id   = oms.company_id,
        @session_exists       = 1
    FROM   production.operator_machine_sessions oms
    WHERE  oms.id = @session_id;

    IF @session_exists = 0
    BEGIN
        DECLARE @msg_no_session NVARCHAR(500) = N'[sp_session_heartbeat] session_id ' + CAST(@session_id AS NVARCHAR(36)) + N' no existe en operator_machine_sessions.';
        RAISERROR(@msg_no_session, 16, 1);
        RETURN;
    END

    -- Insertar heartbeat (trg_heartbeat_update_session actualizarÃ¡ last_heartbeat_at)
    INSERT INTO production.session_heartbeats
        (session_id, heartbeat_at, source, signal_payload_json, signal_quality)
    VALUES
        (@session_id, @ahora, @source, @payload, ISNULL(@quality, 'good'));

    -- ----------------------------------------------------------------
    -- Reabrir solo si la sesiÃ³n fue cerrada AUTOMÃTICAMENTE por el sistema
    -- (zombie_closed_by_system = 1). Cierres manuales se respetan.
    -- ----------------------------------------------------------------
    IF @is_zombie = 1 AND @zombie_closed_by_sys = 1
    BEGIN

        UPDATE production.operator_machine_sessions
        SET    is_zombie               = 0,
               zombie_detected_at     = NULL,
               zombie_closed_by_system = 0,
               ended_at               = NULL,
               operator_checkout_at   = NULL,
               checkout_reason_id     = NULL
        WHERE  id = @session_id;

        -- Auditar reapertura en maintenance.audit_ledger (firma canÃ³nica)
        INSERT INTO maintenance.audit_ledger (
            table_name,
            record_id,
            action,
            new_values,
            performed_by,
            performed_at,
            company_id,
            is_active,
            created_at,
            modified_at
        )
        VALUES (
            N'production.operator_machine_sessions',
            @session_id,
            N'SESSION_ZOMBIE_REVIVED',
            CONCAT(
                N'{"session_id":"',     CAST(@session_id AS NVARCHAR(36)),
                N'","source":"',        @source,
                N'","reanimated_at":"', CONVERT(NVARCHAR(30), @ahora, 126),
                N'"}'
            ),
            ISNULL(CAST(SESSION_CONTEXT(N'user_id') AS UNIQUEIDENTIFIER),
                   '00000000-0000-0000-0000-000000000000'),
            @ahora,
            @session_company_id,
            1,
            @ahora,
            @ahora
        );

        PRINT '[sp_session_heartbeat] SesiÃ³n zombie reanimada (cierre automÃ¡tico revertido): '
              + CAST(@session_id AS NVARCHAR(36));

    END
    ELSE IF @is_zombie = 1 AND ISNULL(@zombie_closed_by_sys, 0) = 0
    BEGIN
        -- SesiÃ³n zombie de cierre manual. Registrar heartbeat pero NO reabrir.
        PRINT '[sp_session_heartbeat] AVISO: heartbeat recibido en sesiÃ³n zombie de cierre manual. '
              + 'No se reabre. Session: ' + CAST(@session_id AS NVARCHAR(36));
    END

END TRY
BEGIN CATCH
    PRINT '[ERROR] sp_session_heartbeat: ' + ERROR_MESSAGE();
    THROW;
END CATCH;

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE OR ALTER PROCEDURE production.sp_validate_production_readiness
    @production_order_id UNIQUEIDENTIFIER,
    @result_json         NVARCHAR(MAX) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @die_id UNIQUEIDENTIFIER, @company_id UNIQUEIDENTIFIER;
    DECLARE @die_number VARCHAR(50), @die_status VARCHAR(30);
    DECLARE @die_strokes BIGINT, @strokes_since BIGINT, @sharpen_limit BIGINT;
    DECLARE @last_maint DATE, @days_since_maint INT, @sharpen_pct INT;
    DECLARE @low_stock_count INT, @pending_wo_count INT;
    DECLARE @him_last_result VARCHAR(30), @him_last_number VARCHAR(50);
    DECLARE @raw_mat_available INT;

    DECLARE @blocking_issues  NVARCHAR(MAX) = N'[]';
    DECLARE @warnings         NVARCHAR(MAX) = N'[]';
    DECLARE @proposed_actions NVARCHAR(MAX) = N'[]';
    DECLARE @pending_wo_json  NVARCHAR(MAX) = N'[]';
    DECLARE @ready            BIT = 1;

    SELECT @die_id = po.die_id, @company_id = po.company_id
    FROM production.production_orders po
    WHERE po.id = @production_order_id AND po.is_active = 1;

    IF @die_id IS NULL
    BEGIN SET @result_json = N'{"error":"Orden de produccion no encontrada o sin troquel asignado","ready":false}'; RETURN; END;

    SELECT @die_number = d.die_number, @die_status = d.status,
           @die_strokes = ISNULL(d.total_strokes_lifetime, 0),
           @strokes_since = ISNULL(d.strokes_since_sharpen, 0),
           @sharpen_limit = ISNULL(d.sharpen_limit_strokes, 0),
           @last_maint = d.last_maintenance_date
    FROM engineering.dies d WHERE d.id = @die_id;

    IF @die_number IS NULL
    BEGIN SET @result_json = N'{"error":"Troquel no encontrado","ready":false}'; RETURN; END;

    -- CHECK 1: ESTADO TROQUEL
    IF @die_status = 'maintenance'
    BEGIN SET @blocking_issues = JSON_MODIFY(@blocking_issues, 'append $', JSON_QUERY(N'{"check":"die_status","message":"Troquel en mantenimiento"}')); SET @ready = 0; END;
    IF @die_status = 'scrapped'
    BEGIN SET @blocking_issues = JSON_MODIFY(@blocking_issues, 'append $', JSON_QUERY(N'{"check":"die_status","message":"Troquel desguazado"}')); SET @ready = 0; END;

    -- CHECK 2: AFILADO
    IF @sharpen_limit > 0
    BEGIN
        SET @sharpen_pct = CAST((@strokes_since * 100.0 / @sharpen_limit) AS INT);
        IF @strokes_since > @sharpen_limit
        BEGIN
            SET @blocking_issues = JSON_MODIFY(@blocking_issues, 'append $', JSON_QUERY(N'{"check":"sharpening","message":"Superado limite afilado"}'));
            SET @ready = 0;
            SET @proposed_actions = JSON_MODIFY(@proposed_actions, 'append $', JSON_QUERY(N'{"type":"ot_correctiva","reason":"Afilado superado","priority":"critica","requires_human_approval":true}'));
        END
        ELSE IF @strokes_since > CAST(@sharpen_limit * 0.8 AS BIGINT)
        BEGIN
            SET @warnings = JSON_MODIFY(@warnings, 'append $', JSON_QUERY(N'{"check":"sharpening","message":"Afilado al ' + CAST(@sharpen_pct AS NVARCHAR(10)) + N'%"}'));
            SET @proposed_actions = JSON_MODIFY(@proposed_actions, 'append $', JSON_QUERY(N'{"type":"ot_preventiva","reason":"Afilado al ' + CAST(@sharpen_pct AS NVARCHAR(10)) + N'%","priority":"alta","requires_human_approval":true}'));
        END;
    END ELSE SET @sharpen_pct = 0;

    -- CHECK 3: MANTENIMIENTO
    IF @last_maint IS NULL
    BEGIN SET @warnings = JSON_MODIFY(@warnings, 'append $', JSON_QUERY(N'{"check":"maintenance","message":"Sin registro mantenimiento"}')); SET @days_since_maint = -1; END
    ELSE BEGIN
        SET @days_since_maint = DATEDIFF(DAY, @last_maint, GETDATE());
        IF @days_since_maint > 90
        BEGIN
            SET @warnings = JSON_MODIFY(@warnings, 'append $', JSON_QUERY(N'{"check":"maintenance","message":"Ultimo mantenimiento hace ' + CAST(@days_since_maint AS NVARCHAR(10)) + N' dias"}'));
            SET @proposed_actions = JSON_MODIFY(@proposed_actions, 'append $', JSON_QUERY(N'{"type":"revision_preventiva","reason":"Mas de 90 dias sin mantenimiento","priority":"media","requires_human_approval":true}'));
        END;
    END;

    -- CHECK 4: OTs PENDIENTES
    SELECT @pending_wo_count = COUNT(*) FROM maintenance.work_orders wo
    WHERE wo.die_id = @die_id AND wo.status IN ('pending', 'assigned', 'in_progress') AND wo.is_active = 1;

    IF @pending_wo_count > 0
    BEGIN
        SELECT @pending_wo_json = (
            SELECT wo.wo_number, wo.status, wo.priority, wo.description
            FROM maintenance.work_orders wo
            WHERE wo.die_id = @die_id AND wo.status IN ('pending', 'assigned', 'in_progress') AND wo.is_active = 1
            FOR JSON PATH
        );
        SET @warnings = JSON_MODIFY(@warnings, 'append $', JSON_QUERY(N'{"check":"pending_ots","count":' + CAST(@pending_wo_count AS NVARCHAR(10)) + N',"work_orders":' + ISNULL(@pending_wo_json, N'[]') + N'}'));
    END;

    -- CHECK 5: STOCK COMPONENTES
    SELECT @low_stock_count = COUNT(*)
    FROM engineering.die_components dc
    WHERE dc.die_id = @die_id AND dc.is_active = 1 AND dc.min_stock_level > 0
      AND ISNULL((SELECT TOP 1 sl.available_quantity FROM maintenance.stock_levels sl
          WHERE sl.component_def_id = dc.id AND sl.company_id = @company_id AND sl.is_active = 1), 0) < dc.min_stock_level;

    IF @low_stock_count > 0
    BEGIN
        SET @warnings = JSON_MODIFY(@warnings, 'append $', JSON_QUERY(N'{"check":"components","low_stock":' + CAST(@low_stock_count AS NVARCHAR(10)) + N'}'));
        SET @proposed_actions = JSON_MODIFY(@proposed_actions, 'append $', JSON_QUERY(N'{"type":"solicitud_compra","reason":"' + CAST(@low_stock_count AS NVARCHAR(10)) + N' componente(s) bajo stock","priority":"media","requires_human_approval":true}'));
    END;

    -- CHECK 6: MATERIA PRIMA
    SELECT @raw_mat_available = COUNT(*) FROM engineering.raw_material_lots rml
    WHERE rml.company_id = @company_id AND rml.status = 'available' AND rml.is_active = 1;

    IF @raw_mat_available = 0
    BEGIN
        SET @warnings = JSON_MODIFY(@warnings, 'append $', JSON_QUERY(N'{"check":"raw_material","message":"Sin materia prima disponible"}'));
        SET @proposed_actions = JSON_MODIFY(@proposed_actions, 'append $', JSON_QUERY(N'{"type":"solicitud_aprovisionamiento","reason":"Sin materia prima disponible","priority":"alta","requires_human_approval":true}'));
    END;

    -- CHECK 7: HIM
    SELECT TOP 1 @him_last_result = hi.result, @him_last_number = hi.him_number
    FROM maintenance.him_interventions hi WHERE hi.die_id = @die_id AND hi.is_active = 1
    ORDER BY hi.incident_date DESC, hi.incident_time DESC;

    IF @him_last_result = 'nok'
        SET @warnings = JSON_MODIFY(@warnings, 'append $', JSON_QUERY(N'{"check":"him_history","message":"Ultima HIM no conforme"}'));

    -- RESULTADO
    DECLARE @checks_json NVARCHAR(MAX);
    SET @checks_json = N'{' +
        N'"die_status":{"ok":' + CASE WHEN @die_status NOT IN ('maintenance','scrapped') THEN N'true' ELSE N'false' END +
            N',"status":"' + ISNULL(@die_status, N'unknown') + N'"},' +
        N'"sharpening":{"ok":' + CASE WHEN @sharpen_limit = 0 OR @strokes_since <= @sharpen_limit THEN N'true' ELSE N'false' END +
            N',"pct":' + CAST(ISNULL(@sharpen_pct, 0) AS NVARCHAR(10)) + N'},' +
        N'"maintenance":{"ok":' + CASE WHEN @last_maint IS NOT NULL AND @days_since_maint <= 90 THEN N'true' ELSE N'false' END +
            N',"days_since":' + CAST(ISNULL(@days_since_maint, -1) AS NVARCHAR(10)) + N'},' +
        N'"pending_ots":{"ok":' + CASE WHEN @pending_wo_count = 0 THEN N'true' ELSE N'false' END +
            N',"count":' + CAST(ISNULL(@pending_wo_count, 0) AS NVARCHAR(10)) + N'},' +
        N'"components":{"ok":' + CASE WHEN @low_stock_count = 0 THEN N'true' ELSE N'false' END +
            N',"low_stock":' + CAST(ISNULL(@low_stock_count, 0) AS NVARCHAR(10)) + N'},' +
        N'"raw_material":{"ok":' + CASE WHEN @raw_mat_available > 0 THEN N'true' ELSE N'false' END +
            N',"available_lots":' + CAST(ISNULL(@raw_mat_available, 0) AS NVARCHAR(10)) + N'},' +
        N'"him_history":{"ok":' + CASE WHEN ISNULL(@him_last_result, 'ok') <> 'nok' THEN N'true' ELSE N'false' END +
            N',"last_result":"' + ISNULL(@him_last_result, N'n/a') + N'"}' +
    N'}';

    SET @result_json = N'{' +
        N'"ready":' + CASE WHEN @ready = 1 THEN N'true' ELSE N'false' END + N',' +
        N'"die_number":"' + ISNULL(@die_number, N'') + N'",' +
        N'"die_strokes":' + CAST(ISNULL(@die_strokes, 0) AS NVARCHAR(20)) + N',' +
        N'"requires_human_approval":true,' +
        N'"blocking_issues":' + @blocking_issues + N',' +
        N'"warnings":' + @warnings + N',' +
        N'"proposed_actions":' + @proposed_actions + N',' +
        N'"checks":' + @checks_json +
    N'}';
END;

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE OR ALTER PROCEDURE [production].[sp_validate_production_readiness_batch]
    @order_ids_json NVARCHAR(MAX)  -- '["uuid1","uuid2",...]'
AS
BEGIN
    SET NOCOUNT ON;

    -- Parsear JSON array de UUIDs
    DECLARE @order_ids TABLE (order_id UNIQUEIDENTIFIER);
    INSERT INTO @order_ids (order_id)
    SELECT CAST(value AS UNIQUEIDENTIFIER)
    FROM OPENJSON(@order_ids_json)
    WHERE TRY_CAST(value AS UNIQUEIDENTIFIER) IS NOT NULL;

    -- Resultados acumulados
    DECLARE @results TABLE (
        order_id    UNIQUEIDENTIFIER PRIMARY KEY,
        result_json NVARCHAR(MAX)
    );

    -- Iterar order_ids invocando SP original (1 round-trip Python -> SQL Server total)
    DECLARE @oid UNIQUEIDENTIFIER, @result NVARCHAR(MAX);

    DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
        SELECT order_id FROM @order_ids;

    OPEN cur;
    FETCH NEXT FROM cur INTO @oid;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        SET @result = NULL;
        BEGIN TRY
            EXEC production.sp_validate_production_readiness
                @production_order_id = @oid,
                @result_json         = @result OUTPUT;
        END TRY
        BEGIN CATCH
            -- En caso de fallo individual, devolver JSON con error
            SET @result = N'{"ready":false,"error":"' + REPLACE(ERROR_MESSAGE(), '"', '\"') + N'"}';
        END CATCH

        INSERT INTO @results (order_id, result_json) VALUES (@oid, @result);

        FETCH NEXT FROM cur INTO @oid;
    END
    CLOSE cur; DEALLOCATE cur;

    -- Devolver resultset (order_id, result_json) Ã¢â‚¬â€ el cliente parsea JSON cada fila
    SELECT
        order_id,
        result_json
    FROM @results;
END;


GO

-- ##### POLITICAS RLS (IF NOT EXISTS + EXEC) #####
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='rls_production_readiness_action_approvals')
EXEC('CREATE SECURITY POLICY [dbo].[rls_production_readiness_action_approvals] 
ADD FILTER PREDICATE [dbo].[fn_rls_company_and_demo]([company_id],[is_demo_data]) ON [production].[readiness_action_approvals],
ADD BLOCK PREDICATE [dbo].[fn_rls_company_and_demo]([company_id],[is_demo_data]) ON [production].[readiness_action_approvals] AFTER INSERT,
ADD BLOCK PREDICATE [dbo].[fn_rls_company_and_demo]([company_id],[is_demo_data]) ON [production].[readiness_action_approvals] AFTER UPDATE
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_production_auto_header_config')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_production_auto_header_config] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [production].[auto_header_config]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_production_demand_forecasts')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_production_demand_forecasts] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [production].[demand_forecasts]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_production_downtime_events')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_production_downtime_events] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [production].[downtime_events]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_production_incident_quick_report')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_production_incident_quick_report] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [production].[incident_quick_report]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_production_material_scan_validations')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_production_material_scan_validations] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [production].[material_scan_validations]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_production_micro_stops')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_production_micro_stops] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [production].[micro_stops]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_production_operator_capacity_rules')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_production_operator_capacity_rules] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [production].[operator_capacity_rules]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_production_operator_instructions')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_production_operator_instructions] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [production].[operator_instructions]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_production_operator_machine_sessions')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_production_operator_machine_sessions] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [production].[operator_machine_sessions]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_production_operator_movement_log')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_production_operator_movement_log] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [production].[operator_movement_log]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_production_production_orders')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_production_production_orders] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [production].[production_orders]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_production_production_runs')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_production_production_runs] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [production].[production_runs]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_production_shift_handover_notes')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_production_shift_handover_notes] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [production].[shift_handover_notes]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_production_shifts')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_production_shifts] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [production].[shifts]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_production_smed_changeovers')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_production_smed_changeovers] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [production].[smed_changeovers]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_production_smed_tasks')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_production_smed_tasks] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [production].[smed_tasks]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_production_smed_template_steps')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_production_smed_template_steps] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [production].[smed_template_steps]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_production_smed_templates')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_production_smed_templates] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [production].[smed_templates]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_production_three_button_sessions')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_production_three_button_sessions] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [production].[three_button_sessions]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_production_time_entries')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_production_time_entries] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [production].[time_entries]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_production_workcenters')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_production_workcenters] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [production].[workcenters]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
