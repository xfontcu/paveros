/* ============================================================================
   MODULO: logistics  —  archivo canonico (enjambre mitocondrial: 1 .sql por modulo)
   Generado FIELMENTE desde [PaverBD_STAGING] (la BD es la fuente de verdad) via SMO + RLS.
   Idempotente: tablas/vistas/funcs/triggers IF NOT EXISTS; procs CREATE OR ALTER;
   RLS IF NOT EXISTS + EXEC. APLICAR: sqlcmd -S localhost -E -d [PaverBD_STAGING] -I -f 65001 -b -i <archivo>
   Tras re-aplicar: re-baselinear dome_sentry de los procs cambiados.
   Inventario: 11 tablas, 2 vistas, 0 funcs, 0 procs, 10 RLS.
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
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[container_tracking]') AND type in (N'U'))
BEGIN
CREATE TABLE [logistics].[container_tracking](
	[id] [uniqueidentifier] NOT NULL,
	[container_code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[container_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[current_product_id] [uniqueidentifier] NULL,
	[current_lot] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[location_id] [uniqueidentifier] NULL,
	[assigned_at] [datetime2](3) NULL,
	[cleared_at] [datetime2](3) NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_container_code] UNIQUE NONCLUSTERED 
(
	[container_code] ASC,
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[logistics].[container_tracking]') AND name = N'IX_container_tracking_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_container_tracking_company_id_fk] ON [logistics].[container_tracking]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[logistics].[container_tracking]') AND name = N'IX_container_tracking_current_product_id_fk')
CREATE NONCLUSTERED INDEX [IX_container_tracking_current_product_id_fk] ON [logistics].[container_tracking]
(
	[current_product_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[logistics].[container_tracking]') AND name = N'IX_container_tracking_location_id_fk')
CREATE NONCLUSTERED INDEX [IX_container_tracking_location_id_fk] ON [logistics].[container_tracking]
(
	[location_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__container_tr__id__23BF14B7]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[container_tracking] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__container__conta__24B338F0]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[container_tracking] ADD  DEFAULT ('pallet') FOR [container_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__container__statu__269B8162]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[container_tracking] ADD  DEFAULT ('empty') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__container__is_ac__2977EE0D]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[container_tracking] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__container__creat__2A6C1246]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[container_tracking] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__container__modif__2B60367F]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[container_tracking] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_container_tracking_current_product_id]') AND parent_object_id = OBJECT_ID(N'[logistics].[container_tracking]'))
ALTER TABLE [logistics].[container_tracking]  WITH CHECK ADD  CONSTRAINT [FK_container_tracking_current_product_id] FOREIGN KEY([current_product_id])
REFERENCES [engineering].[products] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_container_tracking_current_product_id]') AND parent_object_id = OBJECT_ID(N'[logistics].[container_tracking]'))
ALTER TABLE [logistics].[container_tracking] CHECK CONSTRAINT [FK_container_tracking_current_product_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_container_tracking_location_id_to_locations]') AND parent_object_id = OBJECT_ID(N'[logistics].[container_tracking]'))
ALTER TABLE [logistics].[container_tracking]  WITH CHECK ADD  CONSTRAINT [FK_container_tracking_location_id_to_locations] FOREIGN KEY([location_id])
REFERENCES [master].[locations] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_container_tracking_location_id_to_locations]') AND parent_object_id = OBJECT_ID(N'[logistics].[container_tracking]'))
ALTER TABLE [logistics].[container_tracking] CHECK CONSTRAINT [FK_container_tracking_location_id_to_locations]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_logistics_container_tracking_company]') AND parent_object_id = OBJECT_ID(N'[logistics].[container_tracking]'))
ALTER TABLE [logistics].[container_tracking]  WITH CHECK ADD  CONSTRAINT [FK_logistics_container_tracking_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_logistics_container_tracking_company]') AND parent_object_id = OBJECT_ID(N'[logistics].[container_tracking]'))
ALTER TABLE [logistics].[container_tracking] CHECK CONSTRAINT [FK_logistics_container_tracking_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CK__container__conta__25A75D29]') AND parent_object_id = OBJECT_ID(N'[logistics].[container_tracking]'))
ALTER TABLE [logistics].[container_tracking]  WITH CHECK ADD CHECK  (([container_type]='gitterbox' OR [container_type]='rack' OR [container_type]='bin' OR [container_type]='box' OR [container_type]='pallet'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CK__container__statu__278FA59B]') AND parent_object_id = OBJECT_ID(N'[logistics].[container_tracking]'))
ALTER TABLE [logistics].[container_tracking]  WITH CHECK ADD CHECK  (([status]='full' OR [status]='in_transit' OR [status]='assigned' OR [status]='empty'))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[logistics].[tr_container_tracking_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_container_tracking_audit] ON [logistics].[container_tracking]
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
        VALUES (''container_tracking'', ''logistics'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [logistics].[container_tracking] ENABLE TRIGGER [tr_container_tracking_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[logistics].[TR_container_tracking_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [logistics].[TR_container_tracking_modified_at] ON [logistics].[container_tracking] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [logistics].[container_tracking] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [logistics].[container_tracking] ENABLE TRIGGER [TR_container_tracking_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[logistics].[trg_audit_logistics_container_tracking]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_logistics_container_tracking] ON [logistics].[container_tracking]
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
                    ''logistics.container_tracking'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [logistics].[container_tracking] ENABLE TRIGGER [trg_audit_logistics_container_tracking]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[delivery_schedules]') AND type in (N'U'))
BEGIN
CREATE TABLE [logistics].[delivery_schedules](
	[id] [uniqueidentifier] NOT NULL,
	[customer_id] [uniqueidentifier] NOT NULL,
	[project_id] [uniqueidentifier] NULL,
	[product_id] [uniqueidentifier] NULL,
	[order_id] [uniqueidentifier] NULL,
	[schedule_type] [varchar](15) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[delivery_date] [date] NOT NULL,
	[quantity] [int] NOT NULL,
	[quantity_shipped] [int] NOT NULL,
	[quantity_remaining]  AS ([quantity]-[quantity_shipped]),
	[status] [varchar](15) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[delivery_note_id] [uniqueidentifier] NULL,
	[notes] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
	[company_id] [uniqueidentifier] NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [pk_delivery_sched] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[logistics].[delivery_schedules]') AND name = N'idx_FK_logistics_delivery_schedules_company')
CREATE NONCLUSTERED INDEX [idx_FK_logistics_delivery_schedules_company] ON [logistics].[delivery_schedules]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[logistics].[delivery_schedules]') AND name = N'IX_delivery_schedules_delivery_note_id_fk')
CREATE NONCLUSTERED INDEX [IX_delivery_schedules_delivery_note_id_fk] ON [logistics].[delivery_schedules]
(
	[delivery_note_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[logistics].[delivery_schedules]') AND name = N'IX_delivery_schedules_product_id_fk')
CREATE NONCLUSTERED INDEX [IX_delivery_schedules_product_id_fk] ON [logistics].[delivery_schedules]
(
	[product_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[logistics].[delivery_schedules]') AND name = N'IX_delivery_schedules_project_id_fk')
CREATE NONCLUSTERED INDEX [IX_delivery_schedules_project_id_fk] ON [logistics].[delivery_schedules]
(
	[project_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[logistics].[delivery_schedules]') AND name = N'ix_ds_customer_date')
CREATE NONCLUSTERED INDEX [ix_ds_customer_date] ON [logistics].[delivery_schedules]
(
	[customer_id] ASC,
	[delivery_date] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__delivery_sch__id__1B9ED002]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[delivery_schedules] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__delivery___sched__1C92F43B]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[delivery_schedules] ADD  DEFAULT ('forecast') FOR [schedule_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__delivery___quant__1D871874]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[delivery_schedules] ADD  DEFAULT ((0)) FOR [quantity_shipped]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__delivery___statu__1E7B3CAD]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[delivery_schedules] ADD  DEFAULT ('planned') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__delivery___creat__1F6F60E6]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[delivery_schedules] ADD  DEFAULT (getutcdate()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__delivery___modif__17118714]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[delivery_schedules] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_delivery_schedules_delivery_note_id]') AND parent_object_id = OBJECT_ID(N'[logistics].[delivery_schedules]'))
ALTER TABLE [logistics].[delivery_schedules]  WITH CHECK ADD  CONSTRAINT [FK_delivery_schedules_delivery_note_id] FOREIGN KEY([delivery_note_id])
REFERENCES [commercial].[delivery_notes] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_delivery_schedules_delivery_note_id]') AND parent_object_id = OBJECT_ID(N'[logistics].[delivery_schedules]'))
ALTER TABLE [logistics].[delivery_schedules] CHECK CONSTRAINT [FK_delivery_schedules_delivery_note_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_delivery_schedules_product_id]') AND parent_object_id = OBJECT_ID(N'[logistics].[delivery_schedules]'))
ALTER TABLE [logistics].[delivery_schedules]  WITH CHECK ADD  CONSTRAINT [FK_delivery_schedules_product_id] FOREIGN KEY([product_id])
REFERENCES [engineering].[products] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_delivery_schedules_product_id]') AND parent_object_id = OBJECT_ID(N'[logistics].[delivery_schedules]'))
ALTER TABLE [logistics].[delivery_schedules] CHECK CONSTRAINT [FK_delivery_schedules_product_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_delivery_schedules_project_id]') AND parent_object_id = OBJECT_ID(N'[logistics].[delivery_schedules]'))
ALTER TABLE [logistics].[delivery_schedules]  WITH CHECK ADD  CONSTRAINT [FK_delivery_schedules_project_id] FOREIGN KEY([project_id])
REFERENCES [engineering].[design_projects] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_delivery_schedules_project_id]') AND parent_object_id = OBJECT_ID(N'[logistics].[delivery_schedules]'))
ALTER TABLE [logistics].[delivery_schedules] CHECK CONSTRAINT [FK_delivery_schedules_project_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[fk_ds_customer]') AND parent_object_id = OBJECT_ID(N'[logistics].[delivery_schedules]'))
ALTER TABLE [logistics].[delivery_schedules]  WITH CHECK ADD  CONSTRAINT [fk_ds_customer] FOREIGN KEY([customer_id])
REFERENCES [engineering].[customers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[fk_ds_customer]') AND parent_object_id = OBJECT_ID(N'[logistics].[delivery_schedules]'))
ALTER TABLE [logistics].[delivery_schedules] CHECK CONSTRAINT [fk_ds_customer]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_logistics_delivery_schedules_company]') AND parent_object_id = OBJECT_ID(N'[logistics].[delivery_schedules]'))
ALTER TABLE [logistics].[delivery_schedules]  WITH CHECK ADD  CONSTRAINT [FK_logistics_delivery_schedules_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_logistics_delivery_schedules_company]') AND parent_object_id = OBJECT_ID(N'[logistics].[delivery_schedules]'))
ALTER TABLE [logistics].[delivery_schedules] CHECK CONSTRAINT [FK_logistics_delivery_schedules_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CHK_logistics_delivery_schedules_quantity_shipped_nn]') AND parent_object_id = OBJECT_ID(N'[logistics].[delivery_schedules]'))
ALTER TABLE [logistics].[delivery_schedules]  WITH CHECK ADD  CONSTRAINT [CHK_logistics_delivery_schedules_quantity_shipped_nn] CHECK  (([quantity_shipped]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CHK_logistics_delivery_schedules_quantity_shipped_nn]') AND parent_object_id = OBJECT_ID(N'[logistics].[delivery_schedules]'))
ALTER TABLE [logistics].[delivery_schedules] CHECK CONSTRAINT [CHK_logistics_delivery_schedules_quantity_shipped_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CK_ds_delivery_date_reasonable]') AND parent_object_id = OBJECT_ID(N'[logistics].[delivery_schedules]'))
ALTER TABLE [logistics].[delivery_schedules]  WITH CHECK ADD  CONSTRAINT [CK_ds_delivery_date_reasonable] CHECK  (([delivery_date]>='2020-01-01'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CK_ds_delivery_date_reasonable]') AND parent_object_id = OBJECT_ID(N'[logistics].[delivery_schedules]'))
ALTER TABLE [logistics].[delivery_schedules] CHECK CONSTRAINT [CK_ds_delivery_date_reasonable]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CK_ds_qty_positive]') AND parent_object_id = OBJECT_ID(N'[logistics].[delivery_schedules]'))
ALTER TABLE [logistics].[delivery_schedules]  WITH CHECK ADD  CONSTRAINT [CK_ds_qty_positive] CHECK  (([quantity]>(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CK_ds_qty_positive]') AND parent_object_id = OBJECT_ID(N'[logistics].[delivery_schedules]'))
ALTER TABLE [logistics].[delivery_schedules] CHECK CONSTRAINT [CK_ds_qty_positive]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[ck_ds_status]') AND parent_object_id = OBJECT_ID(N'[logistics].[delivery_schedules]'))
ALTER TABLE [logistics].[delivery_schedules]  WITH CHECK ADD  CONSTRAINT [ck_ds_status] CHECK  (([status]='delayed' OR [status]='delivered' OR [status]='shipped' OR [status]='ready' OR [status]='in_production' OR [status]='confirmed' OR [status]='planned'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[ck_ds_status]') AND parent_object_id = OBJECT_ID(N'[logistics].[delivery_schedules]'))
ALTER TABLE [logistics].[delivery_schedules] CHECK CONSTRAINT [ck_ds_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[ck_ds_type]') AND parent_object_id = OBJECT_ID(N'[logistics].[delivery_schedules]'))
ALTER TABLE [logistics].[delivery_schedules]  WITH CHECK ADD  CONSTRAINT [ck_ds_type] CHECK  (([schedule_type]='safety_stock' OR [schedule_type]='jit' OR [schedule_type]='kanban' OR [schedule_type]='firm' OR [schedule_type]='forecast'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[ck_ds_type]') AND parent_object_id = OBJECT_ID(N'[logistics].[delivery_schedules]'))
ALTER TABLE [logistics].[delivery_schedules] CHECK CONSTRAINT [ck_ds_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[logistics].[tr_delivery_schedules_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_delivery_schedules_audit] ON [logistics].[delivery_schedules]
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
        VALUES (''delivery_schedules'', ''logistics'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [logistics].[delivery_schedules] ENABLE TRIGGER [tr_delivery_schedules_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[logistics].[TR_delivery_schedules_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [logistics].[TR_delivery_schedules_modified_at] ON [logistics].[delivery_schedules] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [logistics].[delivery_schedules] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [logistics].[delivery_schedules] ENABLE TRIGGER [TR_delivery_schedules_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[logistics].[trg_audit_logistics_delivery_schedules]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_logistics_delivery_schedules] ON [logistics].[delivery_schedules]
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
                    ''logistics.delivery_schedules'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [logistics].[delivery_schedules] ENABLE TRIGGER [trg_audit_logistics_delivery_schedules]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[finished_goods_inventory]') AND type in (N'U'))
BEGIN
CREATE TABLE [logistics].[finished_goods_inventory](
	[id] [uniqueidentifier] NOT NULL,
	[product_id] [uniqueidentifier] NULL,
	[of_id] [uniqueidentifier] NULL,
	[lot_code] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[quantity] [int] NOT NULL,
	[location_code] [varchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[pallet_id] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[quality_approved] [bit] NULL,
	[quality_certificate_id] [uniqueidentifier] NULL,
	[weight_kg] [decimal](10, 2) NULL,
	[boxes_count] [int] NULL,
	[received_at] [datetime2](7) NULL,
	[shipped_at] [datetime2](7) NULL,
	[delivery_note_id] [uniqueidentifier] NULL,
	[created_at] [datetime2](3) NOT NULL,
	[is_active] [bit] NULL,
	[company_id] [uniqueidentifier] NULL,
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
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[logistics].[finished_goods_inventory]') AND name = N'idx_FK_logistics_finished_goods_inventory_compa')
CREATE NONCLUSTERED INDEX [idx_FK_logistics_finished_goods_inventory_compa] ON [logistics].[finished_goods_inventory]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[logistics].[finished_goods_inventory]') AND name = N'IX_fgi_product')
CREATE NONCLUSTERED INDEX [IX_fgi_product] ON [logistics].[finished_goods_inventory]
(
	[product_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[logistics].[finished_goods_inventory]') AND name = N'IX_fgi_status')
CREATE NONCLUSTERED INDEX [IX_fgi_status] ON [logistics].[finished_goods_inventory]
(
	[status] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[logistics].[finished_goods_inventory]') AND name = N'IX_finished_goods_inventory_delivery_note_id_fk')
CREATE NONCLUSTERED INDEX [IX_finished_goods_inventory_delivery_note_id_fk] ON [logistics].[finished_goods_inventory]
(
	[delivery_note_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[logistics].[finished_goods_inventory]') AND name = N'IX_finished_goods_inventory_of_id_fk')
CREATE NONCLUSTERED INDEX [IX_finished_goods_inventory_of_id_fk] ON [logistics].[finished_goods_inventory]
(
	[of_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[logistics].[finished_goods_inventory]') AND name = N'IX_finished_goods_inventory_quality_certificate_id_fk')
CREATE NONCLUSTERED INDEX [IX_finished_goods_inventory_quality_certificate_id_fk] ON [logistics].[finished_goods_inventory]
(
	[quality_certificate_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__finished_goo__id__4BCDD168]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[finished_goods_inventory] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__finished___statu__4EAA3E13]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[finished_goods_inventory] ADD  DEFAULT ('disponible') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__finished___quali__50928685]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[finished_goods_inventory] ADD  DEFAULT ((0)) FOR [quality_approved]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__finished___recei__5186AABE]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[finished_goods_inventory] ADD  DEFAULT (sysutcdatetime()) FOR [received_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__finished___creat__527ACEF7]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[finished_goods_inventory] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__finished___is_ac__536EF330]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[finished_goods_inventory] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__finished___modif__4873D87E]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[finished_goods_inventory] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_finished_goods_inventory_delivery_note_id]') AND parent_object_id = OBJECT_ID(N'[logistics].[finished_goods_inventory]'))
ALTER TABLE [logistics].[finished_goods_inventory]  WITH CHECK ADD  CONSTRAINT [FK_finished_goods_inventory_delivery_note_id] FOREIGN KEY([delivery_note_id])
REFERENCES [commercial].[delivery_notes] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_finished_goods_inventory_delivery_note_id]') AND parent_object_id = OBJECT_ID(N'[logistics].[finished_goods_inventory]'))
ALTER TABLE [logistics].[finished_goods_inventory] CHECK CONSTRAINT [FK_finished_goods_inventory_delivery_note_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_finished_goods_inventory_of_id_to_manufacturing_orders]') AND parent_object_id = OBJECT_ID(N'[logistics].[finished_goods_inventory]'))
ALTER TABLE [logistics].[finished_goods_inventory]  WITH CHECK ADD  CONSTRAINT [FK_finished_goods_inventory_of_id_to_manufacturing_orders] FOREIGN KEY([of_id])
REFERENCES [maintenance].[manufacturing_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_finished_goods_inventory_of_id_to_manufacturing_orders]') AND parent_object_id = OBJECT_ID(N'[logistics].[finished_goods_inventory]'))
ALTER TABLE [logistics].[finished_goods_inventory] CHECK CONSTRAINT [FK_finished_goods_inventory_of_id_to_manufacturing_orders]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_finished_goods_inventory_product_id]') AND parent_object_id = OBJECT_ID(N'[logistics].[finished_goods_inventory]'))
ALTER TABLE [logistics].[finished_goods_inventory]  WITH CHECK ADD  CONSTRAINT [FK_finished_goods_inventory_product_id] FOREIGN KEY([product_id])
REFERENCES [engineering].[products] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_finished_goods_inventory_product_id]') AND parent_object_id = OBJECT_ID(N'[logistics].[finished_goods_inventory]'))
ALTER TABLE [logistics].[finished_goods_inventory] CHECK CONSTRAINT [FK_finished_goods_inventory_product_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_finished_goods_inventory_quality_certificate_id]') AND parent_object_id = OBJECT_ID(N'[logistics].[finished_goods_inventory]'))
ALTER TABLE [logistics].[finished_goods_inventory]  WITH CHECK ADD  CONSTRAINT [FK_finished_goods_inventory_quality_certificate_id] FOREIGN KEY([quality_certificate_id])
REFERENCES [quality].[certificates] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_finished_goods_inventory_quality_certificate_id]') AND parent_object_id = OBJECT_ID(N'[logistics].[finished_goods_inventory]'))
ALTER TABLE [logistics].[finished_goods_inventory] CHECK CONSTRAINT [FK_finished_goods_inventory_quality_certificate_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_logistics_finished_goods_inventory_company]') AND parent_object_id = OBJECT_ID(N'[logistics].[finished_goods_inventory]'))
ALTER TABLE [logistics].[finished_goods_inventory]  WITH CHECK ADD  CONSTRAINT [FK_logistics_finished_goods_inventory_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_logistics_finished_goods_inventory_company]') AND parent_object_id = OBJECT_ID(N'[logistics].[finished_goods_inventory]'))
ALTER TABLE [logistics].[finished_goods_inventory] CHECK CONSTRAINT [FK_logistics_finished_goods_inventory_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CK_fgi_qty_non_negative]') AND parent_object_id = OBJECT_ID(N'[logistics].[finished_goods_inventory]'))
ALTER TABLE [logistics].[finished_goods_inventory]  WITH CHECK ADD  CONSTRAINT [CK_fgi_qty_non_negative] CHECK  (([quantity]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CK_fgi_qty_non_negative]') AND parent_object_id = OBJECT_ID(N'[logistics].[finished_goods_inventory]'))
ALTER TABLE [logistics].[finished_goods_inventory] CHECK CONSTRAINT [CK_fgi_qty_non_negative]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CK_fgi_status]') AND parent_object_id = OBJECT_ID(N'[logistics].[finished_goods_inventory]'))
ALTER TABLE [logistics].[finished_goods_inventory]  WITH CHECK ADD  CONSTRAINT [CK_fgi_status] CHECK  (([status]='bloqueado' OR [status]='devuelto' OR [status]='expedido' OR [status]='reservado' OR [status]='disponible'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CK_fgi_status]') AND parent_object_id = OBJECT_ID(N'[logistics].[finished_goods_inventory]'))
ALTER TABLE [logistics].[finished_goods_inventory] CHECK CONSTRAINT [CK_fgi_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CK_fgi_status_v2]') AND parent_object_id = OBJECT_ID(N'[logistics].[finished_goods_inventory]'))
ALTER TABLE [logistics].[finished_goods_inventory]  WITH CHECK ADD  CONSTRAINT [CK_fgi_status_v2] CHECK  (([status]='bloqueado' OR [status]='devuelto' OR [status]='expedido' OR [status]='reservado' OR [status]='disponible'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CK_fgi_status_v2]') AND parent_object_id = OBJECT_ID(N'[logistics].[finished_goods_inventory]'))
ALTER TABLE [logistics].[finished_goods_inventory] CHECK CONSTRAINT [CK_fgi_status_v2]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CK_finished_goods_inventory_boxes_count_nonneg]') AND parent_object_id = OBJECT_ID(N'[logistics].[finished_goods_inventory]'))
ALTER TABLE [logistics].[finished_goods_inventory]  WITH CHECK ADD  CONSTRAINT [CK_finished_goods_inventory_boxes_count_nonneg] CHECK  (([boxes_count] IS NULL OR [boxes_count]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CK_finished_goods_inventory_boxes_count_nonneg]') AND parent_object_id = OBJECT_ID(N'[logistics].[finished_goods_inventory]'))
ALTER TABLE [logistics].[finished_goods_inventory] CHECK CONSTRAINT [CK_finished_goods_inventory_boxes_count_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CK_finished_goods_inventory_weight_kg_nonneg]') AND parent_object_id = OBJECT_ID(N'[logistics].[finished_goods_inventory]'))
ALTER TABLE [logistics].[finished_goods_inventory]  WITH CHECK ADD  CONSTRAINT [CK_finished_goods_inventory_weight_kg_nonneg] CHECK  (([weight_kg] IS NULL OR [weight_kg]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CK_finished_goods_inventory_weight_kg_nonneg]') AND parent_object_id = OBJECT_ID(N'[logistics].[finished_goods_inventory]'))
ALTER TABLE [logistics].[finished_goods_inventory] CHECK CONSTRAINT [CK_finished_goods_inventory_weight_kg_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[logistics].[tr_finished_goods_inventory_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_finished_goods_inventory_audit] ON [logistics].[finished_goods_inventory]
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
        VALUES (''finished_goods_inventory'', ''logistics'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [logistics].[finished_goods_inventory] ENABLE TRIGGER [tr_finished_goods_inventory_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[logistics].[TR_finished_goods_inventory_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [logistics].[TR_finished_goods_inventory_modified_at] ON [logistics].[finished_goods_inventory] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [logistics].[finished_goods_inventory] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [logistics].[finished_goods_inventory] ENABLE TRIGGER [TR_finished_goods_inventory_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[logistics].[trg_audit_logistics_finished_goods_inventory]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_logistics_finished_goods_inventory] ON [logistics].[finished_goods_inventory]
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
                    ''logistics.finished_goods_inventory'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [logistics].[finished_goods_inventory] ENABLE TRIGGER [trg_audit_logistics_finished_goods_inventory]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[packing_lists]') AND type in (N'U'))
BEGIN
CREATE TABLE [logistics].[packing_lists](
	[id] [uniqueidentifier] NOT NULL,
	[packing_code]  AS ('PKL-'+right('000000'+CONVERT([varchar](6),[packing_seq]),(6))) PERSISTED,
	[packing_seq] [int] IDENTITY(1,1) NOT NULL,
	[delivery_note_id] [uniqueidentifier] NULL,
	[customer_id] [uniqueidentifier] NOT NULL,
	[product_id] [uniqueidentifier] NULL,
	[quantity] [int] NOT NULL,
	[packaging_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[container_count] [int] NOT NULL,
	[gross_weight_kg] [decimal](10, 2) NULL,
	[net_weight_kg] [decimal](10, 2) NULL,
	[lot_number] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[manufacturing_order_id] [uniqueidentifier] NULL,
	[label_printed] [bit] NOT NULL,
	[barcode] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[customer_label_format] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
	[company_id] [uniqueidentifier] NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [pk_packing_lists] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[logistics].[packing_lists]') AND name = N'idx_FK_logistics_packing_lists_company')
CREATE NONCLUSTERED INDEX [idx_FK_logistics_packing_lists_company] ON [logistics].[packing_lists]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[logistics].[packing_lists]') AND name = N'idx_FK_pl_customer')
CREATE NONCLUSTERED INDEX [idx_FK_pl_customer] ON [logistics].[packing_lists]
(
	[customer_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[logistics].[packing_lists]') AND name = N'IX_packing_lists_delivery_note_id_fk')
CREATE NONCLUSTERED INDEX [IX_packing_lists_delivery_note_id_fk] ON [logistics].[packing_lists]
(
	[delivery_note_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[logistics].[packing_lists]') AND name = N'IX_packing_lists_manufacturing_order_id_fk')
CREATE NONCLUSTERED INDEX [IX_packing_lists_manufacturing_order_id_fk] ON [logistics].[packing_lists]
(
	[manufacturing_order_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[logistics].[packing_lists]') AND name = N'IX_packing_lists_product_id_fk')
CREATE NONCLUSTERED INDEX [IX_packing_lists_product_id_fk] ON [logistics].[packing_lists]
(
	[product_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__packing_list__id__25283A3C]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[packing_lists] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__packing_l__conta__261C5E75]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[packing_lists] ADD  DEFAULT ((1)) FOR [container_count]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__packing_l__label__271082AE]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[packing_lists] ADD  DEFAULT ((0)) FOR [label_printed]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__packing_l__creat__2804A6E7]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[packing_lists] ADD  DEFAULT (getutcdate()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__packing_l__modif__3E2B5435]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[packing_lists] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_logistics_packing_lists_company]') AND parent_object_id = OBJECT_ID(N'[logistics].[packing_lists]'))
ALTER TABLE [logistics].[packing_lists]  WITH CHECK ADD  CONSTRAINT [FK_logistics_packing_lists_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_logistics_packing_lists_company]') AND parent_object_id = OBJECT_ID(N'[logistics].[packing_lists]'))
ALTER TABLE [logistics].[packing_lists] CHECK CONSTRAINT [FK_logistics_packing_lists_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_packing_lists_delivery_note_id]') AND parent_object_id = OBJECT_ID(N'[logistics].[packing_lists]'))
ALTER TABLE [logistics].[packing_lists]  WITH CHECK ADD  CONSTRAINT [FK_packing_lists_delivery_note_id] FOREIGN KEY([delivery_note_id])
REFERENCES [commercial].[delivery_notes] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_packing_lists_delivery_note_id]') AND parent_object_id = OBJECT_ID(N'[logistics].[packing_lists]'))
ALTER TABLE [logistics].[packing_lists] CHECK CONSTRAINT [FK_packing_lists_delivery_note_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_packing_lists_manufacturing_order_id_to_manufacturing_orders]') AND parent_object_id = OBJECT_ID(N'[logistics].[packing_lists]'))
ALTER TABLE [logistics].[packing_lists]  WITH CHECK ADD  CONSTRAINT [FK_packing_lists_manufacturing_order_id_to_manufacturing_orders] FOREIGN KEY([manufacturing_order_id])
REFERENCES [maintenance].[manufacturing_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_packing_lists_manufacturing_order_id_to_manufacturing_orders]') AND parent_object_id = OBJECT_ID(N'[logistics].[packing_lists]'))
ALTER TABLE [logistics].[packing_lists] CHECK CONSTRAINT [FK_packing_lists_manufacturing_order_id_to_manufacturing_orders]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_packing_lists_product_id]') AND parent_object_id = OBJECT_ID(N'[logistics].[packing_lists]'))
ALTER TABLE [logistics].[packing_lists]  WITH CHECK ADD  CONSTRAINT [FK_packing_lists_product_id] FOREIGN KEY([product_id])
REFERENCES [engineering].[products] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_packing_lists_product_id]') AND parent_object_id = OBJECT_ID(N'[logistics].[packing_lists]'))
ALTER TABLE [logistics].[packing_lists] CHECK CONSTRAINT [FK_packing_lists_product_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[fk_pl_customer]') AND parent_object_id = OBJECT_ID(N'[logistics].[packing_lists]'))
ALTER TABLE [logistics].[packing_lists]  WITH CHECK ADD  CONSTRAINT [fk_pl_customer] FOREIGN KEY([customer_id])
REFERENCES [engineering].[customers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[fk_pl_customer]') AND parent_object_id = OBJECT_ID(N'[logistics].[packing_lists]'))
ALTER TABLE [logistics].[packing_lists] CHECK CONSTRAINT [fk_pl_customer]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CHK_logistics_packing_lists_quantity_nn]') AND parent_object_id = OBJECT_ID(N'[logistics].[packing_lists]'))
ALTER TABLE [logistics].[packing_lists]  WITH CHECK ADD  CONSTRAINT [CHK_logistics_packing_lists_quantity_nn] CHECK  (([quantity]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CHK_logistics_packing_lists_quantity_nn]') AND parent_object_id = OBJECT_ID(N'[logistics].[packing_lists]'))
ALTER TABLE [logistics].[packing_lists] CHECK CONSTRAINT [CHK_logistics_packing_lists_quantity_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CK_packing_lists_container_count_nonneg]') AND parent_object_id = OBJECT_ID(N'[logistics].[packing_lists]'))
ALTER TABLE [logistics].[packing_lists]  WITH CHECK ADD  CONSTRAINT [CK_packing_lists_container_count_nonneg] CHECK  (([container_count] IS NULL OR [container_count]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CK_packing_lists_container_count_nonneg]') AND parent_object_id = OBJECT_ID(N'[logistics].[packing_lists]'))
ALTER TABLE [logistics].[packing_lists] CHECK CONSTRAINT [CK_packing_lists_container_count_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CK_packing_lists_gross_weight_kg_nonneg]') AND parent_object_id = OBJECT_ID(N'[logistics].[packing_lists]'))
ALTER TABLE [logistics].[packing_lists]  WITH CHECK ADD  CONSTRAINT [CK_packing_lists_gross_weight_kg_nonneg] CHECK  (([gross_weight_kg] IS NULL OR [gross_weight_kg]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CK_packing_lists_gross_weight_kg_nonneg]') AND parent_object_id = OBJECT_ID(N'[logistics].[packing_lists]'))
ALTER TABLE [logistics].[packing_lists] CHECK CONSTRAINT [CK_packing_lists_gross_weight_kg_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CK_packing_lists_net_weight_kg_nonneg]') AND parent_object_id = OBJECT_ID(N'[logistics].[packing_lists]'))
ALTER TABLE [logistics].[packing_lists]  WITH CHECK ADD  CONSTRAINT [CK_packing_lists_net_weight_kg_nonneg] CHECK  (([net_weight_kg] IS NULL OR [net_weight_kg]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CK_packing_lists_net_weight_kg_nonneg]') AND parent_object_id = OBJECT_ID(N'[logistics].[packing_lists]'))
ALTER TABLE [logistics].[packing_lists] CHECK CONSTRAINT [CK_packing_lists_net_weight_kg_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[ck_pl_packaging]') AND parent_object_id = OBJECT_ID(N'[logistics].[packing_lists]'))
ALTER TABLE [logistics].[packing_lists]  WITH CHECK ADD  CONSTRAINT [ck_pl_packaging] CHECK  (([packaging_type]='returnable' OR [packaging_type]='custom' OR [packaging_type]='rack' OR [packaging_type]='bag' OR [packaging_type]='container' OR [packaging_type]='pallet' OR [packaging_type]='box'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[ck_pl_packaging]') AND parent_object_id = OBJECT_ID(N'[logistics].[packing_lists]'))
ALTER TABLE [logistics].[packing_lists] CHECK CONSTRAINT [ck_pl_packaging]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[logistics].[tr_packing_lists_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_packing_lists_audit] ON [logistics].[packing_lists]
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
        VALUES (''packing_lists'', ''logistics'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [logistics].[packing_lists] ENABLE TRIGGER [tr_packing_lists_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[logistics].[TR_packing_lists_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [logistics].[TR_packing_lists_modified_at] ON [logistics].[packing_lists] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [logistics].[packing_lists] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [logistics].[packing_lists] ENABLE TRIGGER [TR_packing_lists_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[logistics].[trg_audit_logistics_packing_lists]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_logistics_packing_lists] ON [logistics].[packing_lists]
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
                    ''logistics.packing_lists'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [logistics].[packing_lists] ENABLE TRIGGER [trg_audit_logistics_packing_lists]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[picking_orders]') AND type in (N'U'))
BEGIN
CREATE TABLE [logistics].[picking_orders](
	[id] [uniqueidentifier] NOT NULL,
	[picking_code] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[order_id] [uniqueidentifier] NULL,
	[delivery_note_id] [uniqueidentifier] NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[items_count] [int] NULL,
	[total_boxes] [int] NULL,
	[total_weight_kg] [decimal](10, 2) NULL,
	[assigned_to] [uniqueidentifier] NULL,
	[started_at] [datetime2](7) NULL,
	[completed_at] [datetime2](7) NULL,
	[shipped_at] [datetime2](7) NULL,
	[carrier] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[tracking_number] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](3) NOT NULL,
	[is_active] [bit] NULL,
	[company_id] [uniqueidentifier] NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[picking_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[logistics].[picking_orders]') AND name = N'idx_FK_logistics_picking_orders_company')
CREATE NONCLUSTERED INDEX [idx_FK_logistics_picking_orders_company] ON [logistics].[picking_orders]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[logistics].[picking_orders]') AND name = N'IX_picking_orders_assigned_to_fk')
CREATE NONCLUSTERED INDEX [IX_picking_orders_assigned_to_fk] ON [logistics].[picking_orders]
(
	[assigned_to] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[logistics].[picking_orders]') AND name = N'IX_picking_orders_delivery_note_id_fk')
CREATE NONCLUSTERED INDEX [IX_picking_orders_delivery_note_id_fk] ON [logistics].[picking_orders]
(
	[delivery_note_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[logistics].[picking_orders]') AND name = N'IX_po_status')
CREATE NONCLUSTERED INDEX [IX_po_status] ON [logistics].[picking_orders]
(
	[status] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__picking_orde__id__573F8414]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[picking_orders] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__picking_o__statu__5927CC86]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[picking_orders] ADD  DEFAULT ('pendiente') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__picking_o__items__5B1014F8]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[picking_orders] ADD  DEFAULT ((0)) FOR [items_count]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__picking_o__total__5C043931]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[picking_orders] ADD  DEFAULT ((0)) FOR [total_boxes]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__picking_o__total__5CF85D6A]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[picking_orders] ADD  DEFAULT ((0)) FOR [total_weight_kg]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__picking_o__creat__5DEC81A3]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[picking_orders] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__picking_o__is_ac__5EE0A5DC]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[picking_orders] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__picking_o__modif__74525ABC]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[picking_orders] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_logistics_picking_orders_company]') AND parent_object_id = OBJECT_ID(N'[logistics].[picking_orders]'))
ALTER TABLE [logistics].[picking_orders]  WITH CHECK ADD  CONSTRAINT [FK_logistics_picking_orders_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_logistics_picking_orders_company]') AND parent_object_id = OBJECT_ID(N'[logistics].[picking_orders]'))
ALTER TABLE [logistics].[picking_orders] CHECK CONSTRAINT [FK_logistics_picking_orders_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_picking_orders_assigned_to]') AND parent_object_id = OBJECT_ID(N'[logistics].[picking_orders]'))
ALTER TABLE [logistics].[picking_orders]  WITH CHECK ADD  CONSTRAINT [FK_picking_orders_assigned_to] FOREIGN KEY([assigned_to])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_picking_orders_assigned_to]') AND parent_object_id = OBJECT_ID(N'[logistics].[picking_orders]'))
ALTER TABLE [logistics].[picking_orders] CHECK CONSTRAINT [FK_picking_orders_assigned_to]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_picking_orders_delivery_note_id]') AND parent_object_id = OBJECT_ID(N'[logistics].[picking_orders]'))
ALTER TABLE [logistics].[picking_orders]  WITH CHECK ADD  CONSTRAINT [FK_picking_orders_delivery_note_id] FOREIGN KEY([delivery_note_id])
REFERENCES [commercial].[delivery_notes] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_picking_orders_delivery_note_id]') AND parent_object_id = OBJECT_ID(N'[logistics].[picking_orders]'))
ALTER TABLE [logistics].[picking_orders] CHECK CONSTRAINT [FK_picking_orders_delivery_note_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CHK_logistics_picking_orders_total_boxes_nn]') AND parent_object_id = OBJECT_ID(N'[logistics].[picking_orders]'))
ALTER TABLE [logistics].[picking_orders]  WITH CHECK ADD  CONSTRAINT [CHK_logistics_picking_orders_total_boxes_nn] CHECK  (([total_boxes]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CHK_logistics_picking_orders_total_boxes_nn]') AND parent_object_id = OBJECT_ID(N'[logistics].[picking_orders]'))
ALTER TABLE [logistics].[picking_orders] CHECK CONSTRAINT [CHK_logistics_picking_orders_total_boxes_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CHK_logistics_picking_orders_total_weight_kg_nn]') AND parent_object_id = OBJECT_ID(N'[logistics].[picking_orders]'))
ALTER TABLE [logistics].[picking_orders]  WITH CHECK ADD  CONSTRAINT [CHK_logistics_picking_orders_total_weight_kg_nn] CHECK  (([total_weight_kg]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CHK_logistics_picking_orders_total_weight_kg_nn]') AND parent_object_id = OBJECT_ID(N'[logistics].[picking_orders]'))
ALTER TABLE [logistics].[picking_orders] CHECK CONSTRAINT [CHK_logistics_picking_orders_total_weight_kg_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CK_picking_orders_items_count_nonneg]') AND parent_object_id = OBJECT_ID(N'[logistics].[picking_orders]'))
ALTER TABLE [logistics].[picking_orders]  WITH CHECK ADD  CONSTRAINT [CK_picking_orders_items_count_nonneg] CHECK  (([items_count] IS NULL OR [items_count]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CK_picking_orders_items_count_nonneg]') AND parent_object_id = OBJECT_ID(N'[logistics].[picking_orders]'))
ALTER TABLE [logistics].[picking_orders] CHECK CONSTRAINT [CK_picking_orders_items_count_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CK_po_status]') AND parent_object_id = OBJECT_ID(N'[logistics].[picking_orders]'))
ALTER TABLE [logistics].[picking_orders]  WITH CHECK ADD  CONSTRAINT [CK_po_status] CHECK  (([status]='expedido' OR [status]='preparado' OR [status]='en_preparacion' OR [status]='pendiente'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CK_po_status]') AND parent_object_id = OBJECT_ID(N'[logistics].[picking_orders]'))
ALTER TABLE [logistics].[picking_orders] CHECK CONSTRAINT [CK_po_status]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[logistics].[tr_picking_orders_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_picking_orders_audit] ON [logistics].[picking_orders]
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
        VALUES (''picking_orders'', ''logistics'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [logistics].[picking_orders] ENABLE TRIGGER [tr_picking_orders_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[logistics].[TR_picking_orders_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [logistics].[TR_picking_orders_modified_at] ON [logistics].[picking_orders] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [logistics].[picking_orders] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [logistics].[picking_orders] ENABLE TRIGGER [TR_picking_orders_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[logistics].[trg_audit_logistics_picking_orders]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_logistics_picking_orders] ON [logistics].[picking_orders]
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
                    ''logistics.picking_orders'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [logistics].[picking_orders] ENABLE TRIGGER [trg_audit_logistics_picking_orders]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[returns]') AND type in (N'U'))
BEGIN
CREATE TABLE [logistics].[returns](
	[id] [uniqueidentifier] NOT NULL,
	[return_number] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[delivery_note_id] [uniqueidentifier] NOT NULL,
	[customer_id] [uniqueidentifier] NOT NULL,
	[reason] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[quantity_returned] [int] NOT NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[ncr_id] [uniqueidentifier] NULL,
	[return_date] [date] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[modified_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
 CONSTRAINT [PK_returns] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_return_number] UNIQUE NONCLUSTERED 
(
	[company_id] ASC,
	[return_number] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[logistics].[returns]') AND name = N'IX_returns_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_returns_created_by_fk] ON [logistics].[returns]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[logistics].[returns]') AND name = N'IX_returns_customer_id')
CREATE NONCLUSTERED INDEX [IX_returns_customer_id] ON [logistics].[returns]
(
	[customer_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[logistics].[returns]') AND name = N'IX_returns_delivery_note_id')
CREATE NONCLUSTERED INDEX [IX_returns_delivery_note_id] ON [logistics].[returns]
(
	[delivery_note_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[logistics].[returns]') AND name = N'IX_returns_ncr_id')
CREATE NONCLUSTERED INDEX [IX_returns_ncr_id] ON [logistics].[returns]
(
	[ncr_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__returns__id__3BABACE1]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[returns] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__returns__quantit__3D93F553]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[returns] ADD  DEFAULT ((1)) FOR [quantity_returned]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__returns__status__3E88198C]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[returns] ADD  DEFAULT ('pendiente') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__returns__return___407061FE]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[returns] ADD  DEFAULT (CONVERT([date],sysdatetime())) FOR [return_date]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__returns__created__41648637]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[returns] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__returns__modifie__4258AA70]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[returns] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__returns__is_acti__434CCEA9]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[returns] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_logistics_returns_company]') AND parent_object_id = OBJECT_ID(N'[logistics].[returns]'))
ALTER TABLE [logistics].[returns]  WITH CHECK ADD  CONSTRAINT [FK_logistics_returns_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_logistics_returns_company]') AND parent_object_id = OBJECT_ID(N'[logistics].[returns]'))
ALTER TABLE [logistics].[returns] CHECK CONSTRAINT [FK_logistics_returns_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_return_customer]') AND parent_object_id = OBJECT_ID(N'[logistics].[returns]'))
ALTER TABLE [logistics].[returns]  WITH CHECK ADD  CONSTRAINT [FK_return_customer] FOREIGN KEY([customer_id])
REFERENCES [engineering].[customers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_return_customer]') AND parent_object_id = OBJECT_ID(N'[logistics].[returns]'))
ALTER TABLE [logistics].[returns] CHECK CONSTRAINT [FK_return_customer]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_return_ncr]') AND parent_object_id = OBJECT_ID(N'[logistics].[returns]'))
ALTER TABLE [logistics].[returns]  WITH CHECK ADD  CONSTRAINT [FK_return_ncr] FOREIGN KEY([ncr_id])
REFERENCES [quality].[non_conformances] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_return_ncr]') AND parent_object_id = OBJECT_ID(N'[logistics].[returns]'))
ALTER TABLE [logistics].[returns] CHECK CONSTRAINT [FK_return_ncr]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_returns_created_by]') AND parent_object_id = OBJECT_ID(N'[logistics].[returns]'))
ALTER TABLE [logistics].[returns]  WITH CHECK ADD  CONSTRAINT [FK_returns_created_by] FOREIGN KEY([created_by])
REFERENCES [dome_iam].[users] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_returns_created_by]') AND parent_object_id = OBJECT_ID(N'[logistics].[returns]'))
ALTER TABLE [logistics].[returns] CHECK CONSTRAINT [FK_returns_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CHK_logistics_returns_quantity_returned_nn]') AND parent_object_id = OBJECT_ID(N'[logistics].[returns]'))
ALTER TABLE [logistics].[returns]  WITH CHECK ADD  CONSTRAINT [CHK_logistics_returns_quantity_returned_nn] CHECK  (([quantity_returned]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CHK_logistics_returns_quantity_returned_nn]') AND parent_object_id = OBJECT_ID(N'[logistics].[returns]'))
ALTER TABLE [logistics].[returns] CHECK CONSTRAINT [CHK_logistics_returns_quantity_returned_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CK_return_status]') AND parent_object_id = OBJECT_ID(N'[logistics].[returns]'))
ALTER TABLE [logistics].[returns]  WITH CHECK ADD  CONSTRAINT [CK_return_status] CHECK  (([status]='cerrado' OR [status]='rechazado' OR [status]='aceptado' OR [status]='inspeccionado' OR [status]='recibido' OR [status]='pendiente'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CK_return_status]') AND parent_object_id = OBJECT_ID(N'[logistics].[returns]'))
ALTER TABLE [logistics].[returns] CHECK CONSTRAINT [CK_return_status]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[logistics].[tr_returns_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_returns_audit] ON [logistics].[returns]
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
        VALUES (''returns'', ''logistics'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [logistics].[returns] ENABLE TRIGGER [tr_returns_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[logistics].[TR_returns_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [logistics].[TR_returns_modified_at] ON [logistics].[returns] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [logistics].[returns] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [logistics].[returns] ENABLE TRIGGER [TR_returns_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[logistics].[trg_audit_logistics_returns]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_logistics_returns] ON [logistics].[returns]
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
                    ''logistics.returns'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [logistics].[returns] ENABLE TRIGGER [trg_audit_logistics_returns]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[shipment_lines]') AND type in (N'U'))
BEGIN
CREATE TABLE [logistics].[shipment_lines](
	[id] [uniqueidentifier] NOT NULL,
	[shipment_id] [uniqueidentifier] NOT NULL,
	[product_id] [uniqueidentifier] NULL,
	[die_id] [uniqueidentifier] NULL,
	[quantity] [int] NOT NULL,
	[description] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[packaging_type] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[weight_kg] [decimal](10, 3) NULL,
	[dimensions_json] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [PK_shipment_lines] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[logistics].[shipment_lines]') AND name = N'IX_shipment_lines_die_id')
CREATE NONCLUSTERED INDEX [IX_shipment_lines_die_id] ON [logistics].[shipment_lines]
(
	[die_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[logistics].[shipment_lines]') AND name = N'IX_shipment_lines_product_id')
CREATE NONCLUSTERED INDEX [IX_shipment_lines_product_id] ON [logistics].[shipment_lines]
(
	[product_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[logistics].[shipment_lines]') AND name = N'IX_shipment_lines_shipment_id')
CREATE NONCLUSTERED INDEX [IX_shipment_lines_shipment_id] ON [logistics].[shipment_lines]
(
	[shipment_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__shipment_lin__id__26B08FFB]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[shipment_lines] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__shipment___quant__27A4B434]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[shipment_lines] ADD  DEFAULT ((1)) FOR [quantity]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__shipment___creat__2898D86D]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[shipment_lines] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__shipment___is_ac__298CFCA6]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[shipment_lines] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__shipment___modif__4107C0E0]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[shipment_lines] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_shipline_die]') AND parent_object_id = OBJECT_ID(N'[logistics].[shipment_lines]'))
ALTER TABLE [logistics].[shipment_lines]  WITH CHECK ADD  CONSTRAINT [FK_shipline_die] FOREIGN KEY([die_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_shipline_die]') AND parent_object_id = OBJECT_ID(N'[logistics].[shipment_lines]'))
ALTER TABLE [logistics].[shipment_lines] CHECK CONSTRAINT [FK_shipline_die]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_shipline_product]') AND parent_object_id = OBJECT_ID(N'[logistics].[shipment_lines]'))
ALTER TABLE [logistics].[shipment_lines]  WITH CHECK ADD  CONSTRAINT [FK_shipline_product] FOREIGN KEY([product_id])
REFERENCES [engineering].[products] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_shipline_product]') AND parent_object_id = OBJECT_ID(N'[logistics].[shipment_lines]'))
ALTER TABLE [logistics].[shipment_lines] CHECK CONSTRAINT [FK_shipline_product]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_shipline_shipment]') AND parent_object_id = OBJECT_ID(N'[logistics].[shipment_lines]'))
ALTER TABLE [logistics].[shipment_lines]  WITH CHECK ADD  CONSTRAINT [FK_shipline_shipment] FOREIGN KEY([shipment_id])
REFERENCES [logistics].[shipment_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_shipline_shipment]') AND parent_object_id = OBJECT_ID(N'[logistics].[shipment_lines]'))
ALTER TABLE [logistics].[shipment_lines] CHECK CONSTRAINT [FK_shipline_shipment]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CHK_logistics_shipment_lines_quantity_nn]') AND parent_object_id = OBJECT_ID(N'[logistics].[shipment_lines]'))
ALTER TABLE [logistics].[shipment_lines]  WITH CHECK ADD  CONSTRAINT [CHK_logistics_shipment_lines_quantity_nn] CHECK  (([quantity]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CHK_logistics_shipment_lines_quantity_nn]') AND parent_object_id = OBJECT_ID(N'[logistics].[shipment_lines]'))
ALTER TABLE [logistics].[shipment_lines] CHECK CONSTRAINT [CHK_logistics_shipment_lines_quantity_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CK_shipment_lines_weight_kg_nonneg]') AND parent_object_id = OBJECT_ID(N'[logistics].[shipment_lines]'))
ALTER TABLE [logistics].[shipment_lines]  WITH CHECK ADD  CONSTRAINT [CK_shipment_lines_weight_kg_nonneg] CHECK  (([weight_kg] IS NULL OR [weight_kg]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CK_shipment_lines_weight_kg_nonneg]') AND parent_object_id = OBJECT_ID(N'[logistics].[shipment_lines]'))
ALTER TABLE [logistics].[shipment_lines] CHECK CONSTRAINT [CK_shipment_lines_weight_kg_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[logistics].[tr_shipment_lines_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_shipment_lines_audit] ON [logistics].[shipment_lines]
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
        VALUES (''shipment_lines'', ''logistics'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [logistics].[shipment_lines] ENABLE TRIGGER [tr_shipment_lines_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[logistics].[TR_shipment_lines_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [logistics].[TR_shipment_lines_modified_at] ON [logistics].[shipment_lines] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [logistics].[shipment_lines] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [logistics].[shipment_lines] ENABLE TRIGGER [TR_shipment_lines_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[logistics].[trg_audit_logistics_shipment_lines]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_logistics_shipment_lines] ON [logistics].[shipment_lines]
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
                    ''logistics.shipment_lines'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [logistics].[shipment_lines] ENABLE TRIGGER [trg_audit_logistics_shipment_lines]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[shipment_orders]') AND type in (N'U'))
BEGIN
CREATE TABLE [logistics].[shipment_orders](
	[id] [uniqueidentifier] NOT NULL,
	[shipment_number] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[customer_id] [uniqueidentifier] NOT NULL,
	[order_id] [uniqueidentifier] NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[carrier] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[tracking_number] [varchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[estimated_delivery] [date] NULL,
	[actual_delivery] [date] NULL,
	[shipping_cost_eur] [decimal](10, 2) NULL,
	[notes] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[modified_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
 CONSTRAINT [PK_shipment_orders] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_shipment_number] UNIQUE NONCLUSTERED 
(
	[company_id] ASC,
	[shipment_number] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[logistics].[shipment_orders]') AND name = N'IX_shipment_orders_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_shipment_orders_created_by_fk] ON [logistics].[shipment_orders]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[logistics].[shipment_orders]') AND name = N'IX_shipment_orders_customer_id')
CREATE NONCLUSTERED INDEX [IX_shipment_orders_customer_id] ON [logistics].[shipment_orders]
(
	[customer_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[logistics].[shipment_orders]') AND name = N'IX_shipment_orders_order_id')
CREATE NONCLUSTERED INDEX [IX_shipment_orders_order_id] ON [logistics].[shipment_orders]
(
	[order_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__shipment_ord__id__1C330188]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[shipment_orders] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__shipment___statu__1E1B49FA]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[shipment_orders] ADD  DEFAULT ('preparando') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__shipment___creat__2003926C]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[shipment_orders] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__shipment___modif__20F7B6A5]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[shipment_orders] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__shipment___is_ac__21EBDADE]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[shipment_orders] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_logistics_shipment_orders_company]') AND parent_object_id = OBJECT_ID(N'[logistics].[shipment_orders]'))
ALTER TABLE [logistics].[shipment_orders]  WITH CHECK ADD  CONSTRAINT [FK_logistics_shipment_orders_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_logistics_shipment_orders_company]') AND parent_object_id = OBJECT_ID(N'[logistics].[shipment_orders]'))
ALTER TABLE [logistics].[shipment_orders] CHECK CONSTRAINT [FK_logistics_shipment_orders_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_shipment_customer]') AND parent_object_id = OBJECT_ID(N'[logistics].[shipment_orders]'))
ALTER TABLE [logistics].[shipment_orders]  WITH CHECK ADD  CONSTRAINT [FK_shipment_customer] FOREIGN KEY([customer_id])
REFERENCES [engineering].[customers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_shipment_customer]') AND parent_object_id = OBJECT_ID(N'[logistics].[shipment_orders]'))
ALTER TABLE [logistics].[shipment_orders] CHECK CONSTRAINT [FK_shipment_customer]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_shipment_order]') AND parent_object_id = OBJECT_ID(N'[logistics].[shipment_orders]'))
ALTER TABLE [logistics].[shipment_orders]  WITH CHECK ADD  CONSTRAINT [FK_shipment_order] FOREIGN KEY([order_id])
REFERENCES [commercial].[orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_shipment_order]') AND parent_object_id = OBJECT_ID(N'[logistics].[shipment_orders]'))
ALTER TABLE [logistics].[shipment_orders] CHECK CONSTRAINT [FK_shipment_order]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_shipment_orders_created_by]') AND parent_object_id = OBJECT_ID(N'[logistics].[shipment_orders]'))
ALTER TABLE [logistics].[shipment_orders]  WITH CHECK ADD  CONSTRAINT [FK_shipment_orders_created_by] FOREIGN KEY([created_by])
REFERENCES [dome_iam].[users] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_shipment_orders_created_by]') AND parent_object_id = OBJECT_ID(N'[logistics].[shipment_orders]'))
ALTER TABLE [logistics].[shipment_orders] CHECK CONSTRAINT [FK_shipment_orders_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CHK_logistics_shipment_orders_shipping_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[logistics].[shipment_orders]'))
ALTER TABLE [logistics].[shipment_orders]  WITH CHECK ADD  CONSTRAINT [CHK_logistics_shipment_orders_shipping_cost_eur_nn] CHECK  (([shipping_cost_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CHK_logistics_shipment_orders_shipping_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[logistics].[shipment_orders]'))
ALTER TABLE [logistics].[shipment_orders] CHECK CONSTRAINT [CHK_logistics_shipment_orders_shipping_cost_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CK_shipment_status]') AND parent_object_id = OBJECT_ID(N'[logistics].[shipment_orders]'))
ALTER TABLE [logistics].[shipment_orders]  WITH CHECK ADD  CONSTRAINT [CK_shipment_status] CHECK  (([status]='cancelado' OR [status]='entregado' OR [status]='en_transito' OR [status]='expedido' OR [status]='empaquetado' OR [status]='preparando'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CK_shipment_status]') AND parent_object_id = OBJECT_ID(N'[logistics].[shipment_orders]'))
ALTER TABLE [logistics].[shipment_orders] CHECK CONSTRAINT [CK_shipment_status]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[logistics].[tr_shipment_orders_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_shipment_orders_audit] ON [logistics].[shipment_orders]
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
        VALUES (''shipment_orders'', ''logistics'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [logistics].[shipment_orders] ENABLE TRIGGER [tr_shipment_orders_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[logistics].[TR_shipment_orders_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [logistics].[TR_shipment_orders_modified_at] ON [logistics].[shipment_orders] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [logistics].[shipment_orders] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [logistics].[shipment_orders] ENABLE TRIGGER [TR_shipment_orders_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[logistics].[trg_audit_logistics_shipment_orders]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_logistics_shipment_orders] ON [logistics].[shipment_orders]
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
                    ''logistics.shipment_orders'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [logistics].[shipment_orders] ENABLE TRIGGER [trg_audit_logistics_shipment_orders]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[shipments_v2]') AND type in (N'U'))
BEGIN
CREATE TABLE [logistics].[shipments_v2](
	[id] [uniqueidentifier] NOT NULL,
	[shipment_code] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[delivery_note_id] [uniqueidentifier] NULL,
	[order_id] [uniqueidentifier] NULL,
	[customer_id] [uniqueidentifier] NULL,
	[carrier_name] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[carrier_phone] [varchar](20) COLLATE Modern_Spanish_CI_AS MASKED WITH (FUNCTION = 'partial(2, "****", 2)') NULL,
	[tracking_number] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[vehicle_plate] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[total_pallets] [int] NULL,
	[total_boxes] [int] NULL,
	[total_weight_kg] [decimal](10, 2) NULL,
	[pickup_date] [datetime2](7) NULL,
	[estimated_delivery] [date] NULL,
	[actual_delivery] [date] NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[delivery_confirmed] [bit] NULL,
	[delivery_signed_by] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](3) NOT NULL,
	[is_active] [bit] NULL,
	[company_id] [uniqueidentifier] NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[shipment_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[logistics].[shipments_v2]') AND name = N'idx_FK_logistics_shipments_v2_company')
CREATE NONCLUSTERED INDEX [idx_FK_logistics_shipments_v2_company] ON [logistics].[shipments_v2]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[logistics].[shipments_v2]') AND name = N'IX_shipments_v2_customer_id_fk')
CREATE NONCLUSTERED INDEX [IX_shipments_v2_customer_id_fk] ON [logistics].[shipments_v2]
(
	[customer_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[logistics].[shipments_v2]') AND name = N'IX_shipments_v2_delivery_note_id_fk')
CREATE NONCLUSTERED INDEX [IX_shipments_v2_delivery_note_id_fk] ON [logistics].[shipments_v2]
(
	[delivery_note_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__shipments_v2__id__4AA4A305]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[shipments_v2] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__shipments__total__4C8CEB77]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[shipments_v2] ADD  DEFAULT ((0)) FOR [total_pallets]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__shipments__total__4E7533E9]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[shipments_v2] ADD  DEFAULT ((0)) FOR [total_boxes]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__shipments__total__505D7C5B]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[shipments_v2] ADD  DEFAULT ((0)) FOR [total_weight_kg]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__shipments__statu__5245C4CD]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[shipments_v2] ADD  DEFAULT ('preparando') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__shipments__deliv__542E0D3F]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[shipments_v2] ADD  DEFAULT ((0)) FOR [delivery_confirmed]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__shipments__creat__55223178]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[shipments_v2] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__shipments__is_ac__561655B1]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[shipments_v2] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__shipments__modif__41C6DAEF]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[shipments_v2] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_logistics_shipments_v2_company]') AND parent_object_id = OBJECT_ID(N'[logistics].[shipments_v2]'))
ALTER TABLE [logistics].[shipments_v2]  WITH CHECK ADD  CONSTRAINT [FK_logistics_shipments_v2_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_logistics_shipments_v2_company]') AND parent_object_id = OBJECT_ID(N'[logistics].[shipments_v2]'))
ALTER TABLE [logistics].[shipments_v2] CHECK CONSTRAINT [FK_logistics_shipments_v2_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_shipments_v2_customer_id]') AND parent_object_id = OBJECT_ID(N'[logistics].[shipments_v2]'))
ALTER TABLE [logistics].[shipments_v2]  WITH CHECK ADD  CONSTRAINT [FK_shipments_v2_customer_id] FOREIGN KEY([customer_id])
REFERENCES [engineering].[customers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_shipments_v2_customer_id]') AND parent_object_id = OBJECT_ID(N'[logistics].[shipments_v2]'))
ALTER TABLE [logistics].[shipments_v2] CHECK CONSTRAINT [FK_shipments_v2_customer_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_shipments_v2_delivery_note_id]') AND parent_object_id = OBJECT_ID(N'[logistics].[shipments_v2]'))
ALTER TABLE [logistics].[shipments_v2]  WITH CHECK ADD  CONSTRAINT [FK_shipments_v2_delivery_note_id] FOREIGN KEY([delivery_note_id])
REFERENCES [commercial].[delivery_notes] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_shipments_v2_delivery_note_id]') AND parent_object_id = OBJECT_ID(N'[logistics].[shipments_v2]'))
ALTER TABLE [logistics].[shipments_v2] CHECK CONSTRAINT [FK_shipments_v2_delivery_note_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CK_sv2_boxes]') AND parent_object_id = OBJECT_ID(N'[logistics].[shipments_v2]'))
ALTER TABLE [logistics].[shipments_v2]  WITH CHECK ADD  CONSTRAINT [CK_sv2_boxes] CHECK  (([total_boxes]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CK_sv2_boxes]') AND parent_object_id = OBJECT_ID(N'[logistics].[shipments_v2]'))
ALTER TABLE [logistics].[shipments_v2] CHECK CONSTRAINT [CK_sv2_boxes]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CK_sv2_pallets]') AND parent_object_id = OBJECT_ID(N'[logistics].[shipments_v2]'))
ALTER TABLE [logistics].[shipments_v2]  WITH CHECK ADD  CONSTRAINT [CK_sv2_pallets] CHECK  (([total_pallets]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CK_sv2_pallets]') AND parent_object_id = OBJECT_ID(N'[logistics].[shipments_v2]'))
ALTER TABLE [logistics].[shipments_v2] CHECK CONSTRAINT [CK_sv2_pallets]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CK_sv2_status]') AND parent_object_id = OBJECT_ID(N'[logistics].[shipments_v2]'))
ALTER TABLE [logistics].[shipments_v2]  WITH CHECK ADD  CONSTRAINT [CK_sv2_status] CHECK  (([status]='incidencia' OR [status]='entregado' OR [status]='en_transito' OR [status]='cargado' OR [status]='preparando'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CK_sv2_status]') AND parent_object_id = OBJECT_ID(N'[logistics].[shipments_v2]'))
ALTER TABLE [logistics].[shipments_v2] CHECK CONSTRAINT [CK_sv2_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CK_sv2_weight]') AND parent_object_id = OBJECT_ID(N'[logistics].[shipments_v2]'))
ALTER TABLE [logistics].[shipments_v2]  WITH CHECK ADD  CONSTRAINT [CK_sv2_weight] CHECK  (([total_weight_kg]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CK_sv2_weight]') AND parent_object_id = OBJECT_ID(N'[logistics].[shipments_v2]'))
ALTER TABLE [logistics].[shipments_v2] CHECK CONSTRAINT [CK_sv2_weight]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[logistics].[tr_shipments_v2_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_shipments_v2_audit] ON [logistics].[shipments_v2]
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
        VALUES (''shipments_v2'', ''logistics'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [logistics].[shipments_v2] ENABLE TRIGGER [tr_shipments_v2_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[logistics].[TR_shipments_v2_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [logistics].[TR_shipments_v2_modified_at] ON [logistics].[shipments_v2] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [logistics].[shipments_v2] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [logistics].[shipments_v2] ENABLE TRIGGER [TR_shipments_v2_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[logistics].[trg_audit_logistics_shipments_v2]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_logistics_shipments_v2] ON [logistics].[shipments_v2]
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
                    ''logistics.shipments_v2'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [logistics].[shipments_v2] ENABLE TRIGGER [trg_audit_logistics_shipments_v2]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[stock_inventory]') AND type in (N'U'))
BEGIN
CREATE TABLE [logistics].[stock_inventory](
	[id] [uniqueidentifier] NOT NULL,
	[product_id] [uniqueidentifier] NULL,
	[material_id] [uniqueidentifier] NULL,
	[location_id] [uniqueidentifier] NOT NULL,
	[lot_number] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[quantity] [decimal](12, 2) NOT NULL,
	[unit] [varchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[status] [varchar](15) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[last_count_date] [date] NULL,
	[last_movement_at] [datetime2](7) NULL,
	[created_at] [datetime2](7) NOT NULL,
	[company_id] [uniqueidentifier] NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [pk_stock_inventory] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[logistics].[stock_inventory]') AND name = N'idx_FK_logistics_stock_inventory_company')
CREATE NONCLUSTERED INDEX [idx_FK_logistics_stock_inventory_company] ON [logistics].[stock_inventory]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[logistics].[stock_inventory]') AND name = N'ix_si_location')
CREATE NONCLUSTERED INDEX [ix_si_location] ON [logistics].[stock_inventory]
(
	[location_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[logistics].[stock_inventory]') AND name = N'ix_si_product')
CREATE NONCLUSTERED INDEX [ix_si_product] ON [logistics].[stock_inventory]
(
	[product_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[logistics].[stock_inventory]') AND name = N'IX_stock_inventory_material_id_fk')
CREATE NONCLUSTERED INDEX [IX_stock_inventory_material_id_fk] ON [logistics].[stock_inventory]
(
	[material_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__stock_invent__id__2CC95C04]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[stock_inventory] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__stock_inv__quant__2DBD803D]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[stock_inventory] ADD  DEFAULT ((0)) FOR [quantity]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__stock_inve__unit__2EB1A476]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[stock_inventory] ADD  DEFAULT ('pcs') FOR [unit]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__stock_inv__statu__2FA5C8AF]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[stock_inventory] ADD  DEFAULT ('available') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__stock_inv__creat__5C39435B]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[stock_inventory] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__stock_inv__modif__5326711B]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[stock_inventory] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_logistics_stock_inventory_company]') AND parent_object_id = OBJECT_ID(N'[logistics].[stock_inventory]'))
ALTER TABLE [logistics].[stock_inventory]  WITH CHECK ADD  CONSTRAINT [FK_logistics_stock_inventory_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_logistics_stock_inventory_company]') AND parent_object_id = OBJECT_ID(N'[logistics].[stock_inventory]'))
ALTER TABLE [logistics].[stock_inventory] CHECK CONSTRAINT [FK_logistics_stock_inventory_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[fk_si_location]') AND parent_object_id = OBJECT_ID(N'[logistics].[stock_inventory]'))
ALTER TABLE [logistics].[stock_inventory]  WITH CHECK ADD  CONSTRAINT [fk_si_location] FOREIGN KEY([location_id])
REFERENCES [logistics].[warehouse_locations] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[fk_si_location]') AND parent_object_id = OBJECT_ID(N'[logistics].[stock_inventory]'))
ALTER TABLE [logistics].[stock_inventory] CHECK CONSTRAINT [fk_si_location]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_stock_inventory_material_id_to_materials]') AND parent_object_id = OBJECT_ID(N'[logistics].[stock_inventory]'))
ALTER TABLE [logistics].[stock_inventory]  WITH CHECK ADD  CONSTRAINT [FK_stock_inventory_material_id_to_materials] FOREIGN KEY([material_id])
REFERENCES [master].[materials] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_stock_inventory_material_id_to_materials]') AND parent_object_id = OBJECT_ID(N'[logistics].[stock_inventory]'))
ALTER TABLE [logistics].[stock_inventory] CHECK CONSTRAINT [FK_stock_inventory_material_id_to_materials]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_stock_inventory_product_id]') AND parent_object_id = OBJECT_ID(N'[logistics].[stock_inventory]'))
ALTER TABLE [logistics].[stock_inventory]  WITH CHECK ADD  CONSTRAINT [FK_stock_inventory_product_id] FOREIGN KEY([product_id])
REFERENCES [engineering].[products] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_stock_inventory_product_id]') AND parent_object_id = OBJECT_ID(N'[logistics].[stock_inventory]'))
ALTER TABLE [logistics].[stock_inventory] CHECK CONSTRAINT [FK_stock_inventory_product_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[ck_si_status]') AND parent_object_id = OBJECT_ID(N'[logistics].[stock_inventory]'))
ALTER TABLE [logistics].[stock_inventory]  WITH CHECK ADD  CONSTRAINT [ck_si_status] CHECK  (([status]='in_transit' OR [status]='blocked' OR [status]='quarantine' OR [status]='reserved' OR [status]='available'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[ck_si_status]') AND parent_object_id = OBJECT_ID(N'[logistics].[stock_inventory]'))
ALTER TABLE [logistics].[stock_inventory] CHECK CONSTRAINT [ck_si_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CK_stock_inv_qty_non_negative]') AND parent_object_id = OBJECT_ID(N'[logistics].[stock_inventory]'))
ALTER TABLE [logistics].[stock_inventory]  WITH CHECK ADD  CONSTRAINT [CK_stock_inv_qty_non_negative] CHECK  (([quantity]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CK_stock_inv_qty_non_negative]') AND parent_object_id = OBJECT_ID(N'[logistics].[stock_inventory]'))
ALTER TABLE [logistics].[stock_inventory] CHECK CONSTRAINT [CK_stock_inv_qty_non_negative]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[logistics].[tr_stock_inventory_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_stock_inventory_audit] ON [logistics].[stock_inventory]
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
        VALUES (''stock_inventory'', ''logistics'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [logistics].[stock_inventory] ENABLE TRIGGER [tr_stock_inventory_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[logistics].[TR_stock_inventory_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [logistics].[TR_stock_inventory_modified_at] ON [logistics].[stock_inventory] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [logistics].[stock_inventory] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [logistics].[stock_inventory] ENABLE TRIGGER [TR_stock_inventory_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[logistics].[trg_audit_logistics_stock_inventory]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_logistics_stock_inventory] ON [logistics].[stock_inventory]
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
                    ''logistics.stock_inventory'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [logistics].[stock_inventory] ENABLE TRIGGER [trg_audit_logistics_stock_inventory]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[warehouse_locations]') AND type in (N'U'))
BEGIN
CREATE TABLE [logistics].[warehouse_locations](
	[id] [uniqueidentifier] NOT NULL,
	[location_code] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[warehouse_zone] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[aisle] [nvarchar](5) COLLATE Modern_Spanish_CI_AS NULL,
	[rack] [nvarchar](5) COLLATE Modern_Spanish_CI_AS NULL,
	[shelf] [nvarchar](5) COLLATE Modern_Spanish_CI_AS NULL,
	[position] [nvarchar](5) COLLATE Modern_Spanish_CI_AS NULL,
	[location_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[max_weight_kg] [decimal](10, 2) NULL,
	[max_pallets] [int] NULL,
	[is_temperature_controlled] [bit] NOT NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[company_id] [uniqueidentifier] NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [pk_warehouse_loc] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_location_code] UNIQUE NONCLUSTERED 
(
	[company_id] ASC,
	[location_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__warehouse_lo__id__13FDAE3A]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[warehouse_locations] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__warehouse__locat__14F1D273]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[warehouse_locations] ADD  DEFAULT ('storage') FOR [location_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__warehouse__is_te__15E5F6AC]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[warehouse_locations] ADD  DEFAULT ((0)) FOR [is_temperature_controlled]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__warehouse__is_ac__16DA1AE5]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[warehouse_locations] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__warehouse__creat__5D2D6794]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[warehouse_locations] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[logistics].[DF__warehouse__modif__7798DBBB]') AND type = 'D')
BEGIN
ALTER TABLE [logistics].[warehouse_locations] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_logistics_warehouse_locations_company]') AND parent_object_id = OBJECT_ID(N'[logistics].[warehouse_locations]'))
ALTER TABLE [logistics].[warehouse_locations]  WITH CHECK ADD  CONSTRAINT [FK_logistics_warehouse_locations_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[logistics].[FK_logistics_warehouse_locations_company]') AND parent_object_id = OBJECT_ID(N'[logistics].[warehouse_locations]'))
ALTER TABLE [logistics].[warehouse_locations] CHECK CONSTRAINT [FK_logistics_warehouse_locations_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CK_warehouse_locations_max_weight_kg_nonneg]') AND parent_object_id = OBJECT_ID(N'[logistics].[warehouse_locations]'))
ALTER TABLE [logistics].[warehouse_locations]  WITH CHECK ADD  CONSTRAINT [CK_warehouse_locations_max_weight_kg_nonneg] CHECK  (([max_weight_kg] IS NULL OR [max_weight_kg]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[CK_warehouse_locations_max_weight_kg_nonneg]') AND parent_object_id = OBJECT_ID(N'[logistics].[warehouse_locations]'))
ALTER TABLE [logistics].[warehouse_locations] CHECK CONSTRAINT [CK_warehouse_locations_max_weight_kg_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[ck_wl_type]') AND parent_object_id = OBJECT_ID(N'[logistics].[warehouse_locations]'))
ALTER TABLE [logistics].[warehouse_locations]  WITH CHECK ADD  CONSTRAINT [ck_wl_type] CHECK  (([location_type]='quarantine' OR [location_type]='inspection' OR [location_type]='dock' OR [location_type]='staging' OR [location_type]='floor' OR [location_type]='storage'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[ck_wl_type]') AND parent_object_id = OBJECT_ID(N'[logistics].[warehouse_locations]'))
ALTER TABLE [logistics].[warehouse_locations] CHECK CONSTRAINT [ck_wl_type]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[ck_wl_zone]') AND parent_object_id = OBJECT_ID(N'[logistics].[warehouse_locations]'))
ALTER TABLE [logistics].[warehouse_locations]  WITH CHECK ADD  CONSTRAINT [ck_wl_zone] CHECK  (([warehouse_zone]='maintenance_parts' OR [warehouse_zone]='tools' OR [warehouse_zone]='dies' OR [warehouse_zone]='returns' OR [warehouse_zone]='receiving' OR [warehouse_zone]='shipping' OR [warehouse_zone]='quarantine' OR [warehouse_zone]='finished_goods' OR [warehouse_zone]='wip' OR [warehouse_zone]='raw_material'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[logistics].[ck_wl_zone]') AND parent_object_id = OBJECT_ID(N'[logistics].[warehouse_locations]'))
ALTER TABLE [logistics].[warehouse_locations] CHECK CONSTRAINT [ck_wl_zone]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[logistics].[tr_warehouse_locations_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_warehouse_locations_audit] ON [logistics].[warehouse_locations]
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
        VALUES (''warehouse_locations'', ''logistics'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [logistics].[warehouse_locations] ENABLE TRIGGER [tr_warehouse_locations_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[logistics].[TR_warehouse_locations_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [logistics].[TR_warehouse_locations_modified_at] ON [logistics].[warehouse_locations] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [logistics].[warehouse_locations] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [logistics].[warehouse_locations] ENABLE TRIGGER [TR_warehouse_locations_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[logistics].[trg_audit_logistics_warehouse_locations]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_logistics_warehouse_locations] ON [logistics].[warehouse_locations]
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
                    ''logistics.warehouse_locations'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [logistics].[warehouse_locations] ENABLE TRIGGER [trg_audit_logistics_warehouse_locations]
GO

-- ##### VISTAS (2) — IF NOT EXISTS #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[logistics].[v_finished_goods_stock]'))
EXEC dbo.sp_executesql @statement = N'
-- 4) Vista stock resumen
CREATE VIEW logistics.v_finished_goods_stock AS
SELECT
    fgi.product_id,
    SUM(CASE WHEN fgi.status = ''disponible'' THEN fgi.quantity ELSE 0 END) AS qty_available,
    SUM(CASE WHEN fgi.status = ''reservado'' THEN fgi.quantity ELSE 0 END) AS qty_reserved,
    SUM(CASE WHEN fgi.status = ''bloqueado'' THEN fgi.quantity ELSE 0 END) AS qty_blocked,
    SUM(fgi.quantity) AS qty_total,
    COUNT(DISTINCT fgi.lot_code) AS lot_count,
    SUM(ISNULL(fgi.weight_kg, 0)) AS total_weight_kg
FROM logistics.finished_goods_inventory fgi
WHERE fgi.is_active = 1 AND fgi.status NOT IN (''expedido'')
GROUP BY fgi.product_id;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[logistics].[v_shipping_dashboard]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW logistics.v_shipping_dashboard AS
  SELECT *, CASE WHEN actual_delivery IS NOT NULL AND estimated_delivery IS NOT NULL AND actual_delivery <= estimated_delivery THEN 1 ELSE 0 END AS on_time
  FROM logistics.shipments_v2 WHERE is_active = 1' 
GO

-- ##### FUNCIONES (0) — IF NOT EXISTS #####
GO

-- ##### PROCEDIMIENTOS (0) — CREATE OR ALTER #####
GO

-- ##### POLITICAS RLS (IF NOT EXISTS + EXEC) #####
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_logistics_container_tracking')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_logistics_container_tracking] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [logistics].[container_tracking]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_logistics_delivery_schedules')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_logistics_delivery_schedules] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [logistics].[delivery_schedules]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_logistics_finished_goods_inventory')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_logistics_finished_goods_inventory] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [logistics].[finished_goods_inventory]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_logistics_packing_lists')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_logistics_packing_lists] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [logistics].[packing_lists]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_logistics_picking_orders')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_logistics_picking_orders] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [logistics].[picking_orders]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_logistics_returns')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_logistics_returns] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [logistics].[returns]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_logistics_shipment_orders')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_logistics_shipment_orders] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [logistics].[shipment_orders]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_logistics_shipments_v2')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_logistics_shipments_v2] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [logistics].[shipments_v2]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_logistics_stock_inventory')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_logistics_stock_inventory] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [logistics].[stock_inventory]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_logistics_warehouse_locations')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_logistics_warehouse_locations] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [logistics].[warehouse_locations]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
