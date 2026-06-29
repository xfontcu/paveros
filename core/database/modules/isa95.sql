/* ============================================================================
   MODULO: isa95  —  archivo canonico (enjambre mitocondrial: 1 .sql por modulo)
   Generado FIELMENTE desde [PaverBD_STAGING] (la BD es la fuente de verdad) via SMO + RLS.
   Idempotente: tablas/vistas/funcs/triggers IF NOT EXISTS; procs CREATE OR ALTER;
   RLS IF NOT EXISTS + EXEC. APLICAR: sqlcmd -S localhost -E -d [PaverBD_STAGING] -I -f 65001 -b -i <archivo>
   Tras re-aplicar: re-baselinear dome_sentry de los procs cambiados.
   Inventario: 6 tablas, 1 vistas, 0 funcs, 0 procs, 5 RLS.
   Dependencias cruzadas (otros modulos) NO se crean aqui. Histórico = migration_history.
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO
-- ##### TABLAS (6) — IF NOT EXISTS + DRI/indices/triggers #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[isa95].[equipment_hierarchy]') AND type in (N'U'))
BEGIN
CREATE TABLE [isa95].[equipment_hierarchy](
	[id] [int] IDENTITY(1,1) NOT NULL,
	[parent_id] [int] NULL,
	[level] [int] NOT NULL,
	[level_name]  AS (case [level] when (0) then 'Enterprise' when (1) then 'Site' when (2) then 'Area' when (3) then 'WorkCenter' when (4) then 'WorkUnit'  end),
	[code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[linked_machine_id] [uniqueidentifier] NULL,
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
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[isa95].[equipment_hierarchy]') AND name = N'idx_FK__equipment__paren__1C69A260')
CREATE NONCLUSTERED INDEX [idx_FK__equipment__paren__1C69A260] ON [isa95].[equipment_hierarchy]
(
	[parent_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[isa95].[DF__equipment__is_ac__1E51EAD2]') AND type = 'D')
BEGIN
ALTER TABLE [isa95].[equipment_hierarchy] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[isa95].[DF__equipment__creat__1F460F0B]') AND type = 'D')
BEGIN
ALTER TABLE [isa95].[equipment_hierarchy] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[isa95].[DF__equipment__modif__1DBE84A3]') AND type = 'D')
BEGIN
ALTER TABLE [isa95].[equipment_hierarchy] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[isa95].[FK__equipment__paren__1C69A260]') AND parent_object_id = OBJECT_ID(N'[isa95].[equipment_hierarchy]'))
ALTER TABLE [isa95].[equipment_hierarchy]  WITH CHECK ADD FOREIGN KEY([parent_id])
REFERENCES [isa95].[equipment_hierarchy] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[isa95].[CK__equipment__level__1D5DC699]') AND parent_object_id = OBJECT_ID(N'[isa95].[equipment_hierarchy]'))
ALTER TABLE [isa95].[equipment_hierarchy]  WITH CHECK ADD CHECK  (([level]>=(0) AND [level]<=(4)))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[isa95].[tr_equipment_hierarchy_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_equipment_hierarchy_audit] ON [isa95].[equipment_hierarchy]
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
        VALUES (''equipment_hierarchy'', ''isa95'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [isa95].[equipment_hierarchy] ENABLE TRIGGER [tr_equipment_hierarchy_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[isa95].[TR_equipment_hierarchy_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [isa95].[TR_equipment_hierarchy_modified_at] ON [isa95].[equipment_hierarchy] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [isa95].[equipment_hierarchy] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [isa95].[equipment_hierarchy] ENABLE TRIGGER [TR_equipment_hierarchy_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[isa95].[trg_audit_isa95_equipment_hierarchy]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_isa95_equipment_hierarchy] ON [isa95].[equipment_hierarchy]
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
                    ''isa95.equipment_hierarchy'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [isa95].[equipment_hierarchy] ENABLE TRIGGER [trg_audit_isa95_equipment_hierarchy]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[isa95].[l0_physical_devices]') AND type in (N'U'))
BEGIN
CREATE TABLE [isa95].[l0_physical_devices](
	[id] [uniqueidentifier] NOT NULL,
	[device_code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[device_type] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[equipment_id] [uniqueidentifier] NOT NULL,
	[manufacturer] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[model] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[serial_number] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[installation_date] [date] NULL,
	[calibration_due] [date] NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[is_active] [bit] NOT NULL,
 CONSTRAINT [PK_l0_physical] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_l0_physical_code] UNIQUE NONCLUSTERED 
(
	[device_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[isa95].[l0_physical_devices]') AND name = N'IX_l0_physical_devices_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_l0_physical_devices_company_id_fk] ON [isa95].[l0_physical_devices]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[isa95].[DF__l0_physical___id__5C30B868]') AND type = 'D')
BEGIN
ALTER TABLE [isa95].[l0_physical_devices] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[isa95].[DF__l0_physic__is_ac__5D24DCA1]') AND type = 'D')
BEGIN
ALTER TABLE [isa95].[l0_physical_devices] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[isa95].[FK_l0_physical_devices_company_id]') AND parent_object_id = OBJECT_ID(N'[isa95].[l0_physical_devices]'))
ALTER TABLE [isa95].[l0_physical_devices]  WITH CHECK ADD  CONSTRAINT [FK_l0_physical_devices_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[isa95].[FK_l0_physical_devices_company_id]') AND parent_object_id = OBJECT_ID(N'[isa95].[l0_physical_devices]'))
ALTER TABLE [isa95].[l0_physical_devices] CHECK CONSTRAINT [FK_l0_physical_devices_company_id]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[isa95].[trg_audit_isa95_l0_physical_devices]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [isa95].[trg_audit_isa95_l0_physical_devices] ON [isa95].[l0_physical_devices]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''isa95.l0_physical_devices'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [isa95].[l0_physical_devices] ENABLE TRIGGER [trg_audit_isa95_l0_physical_devices]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[isa95].[l1_io_signals]') AND type in (N'U'))
BEGIN
CREATE TABLE [isa95].[l1_io_signals](
	[id] [uniqueidentifier] NOT NULL,
	[signal_code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[equipment_id] [uniqueidentifier] NOT NULL,
	[signal_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[opc_ua_node_id] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[modbus_register] [int] NULL,
	[unit_of_measure] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[min_value] [decimal](18, 4) NULL,
	[max_value] [decimal](18, 4) NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[is_active] [bit] NOT NULL,
 CONSTRAINT [PK_l1_io_signals] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_l1_io_code] UNIQUE NONCLUSTERED 
(
	[signal_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[isa95].[l1_io_signals]') AND name = N'IX_l1_io_signals_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_l1_io_signals_company_id_fk] ON [isa95].[l1_io_signals]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[isa95].[DF__l1_io_signal__id__5677DF12]') AND type = 'D')
BEGIN
ALTER TABLE [isa95].[l1_io_signals] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[isa95].[DF__l1_io_sig__is_ac__576C034B]') AND type = 'D')
BEGIN
ALTER TABLE [isa95].[l1_io_signals] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[isa95].[FK_l1_io_signals_company_id]') AND parent_object_id = OBJECT_ID(N'[isa95].[l1_io_signals]'))
ALTER TABLE [isa95].[l1_io_signals]  WITH CHECK ADD  CONSTRAINT [FK_l1_io_signals_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[isa95].[FK_l1_io_signals_company_id]') AND parent_object_id = OBJECT_ID(N'[isa95].[l1_io_signals]'))
ALTER TABLE [isa95].[l1_io_signals] CHECK CONSTRAINT [FK_l1_io_signals_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[isa95].[CK_l1_io_type]') AND parent_object_id = OBJECT_ID(N'[isa95].[l1_io_signals]'))
ALTER TABLE [isa95].[l1_io_signals]  WITH CHECK ADD  CONSTRAINT [CK_l1_io_type] CHECK  (([signal_type]='digital_out' OR [signal_type]='digital_in' OR [signal_type]='analog_out' OR [signal_type]='analog_in'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[isa95].[CK_l1_io_type]') AND parent_object_id = OBJECT_ID(N'[isa95].[l1_io_signals]'))
ALTER TABLE [isa95].[l1_io_signals] CHECK CONSTRAINT [CK_l1_io_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[isa95].[trg_audit_isa95_l1_io_signals]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [isa95].[trg_audit_isa95_l1_io_signals] ON [isa95].[l1_io_signals]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''isa95.l1_io_signals'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [isa95].[l1_io_signals] ENABLE TRIGGER [trg_audit_isa95_l1_io_signals]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[isa95].[l2_control_loops]') AND type in (N'U'))
BEGIN
CREATE TABLE [isa95].[l2_control_loops](
	[id] [uniqueidentifier] NOT NULL,
	[loop_code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[equipment_id] [uniqueidentifier] NOT NULL,
	[setpoint_value] [decimal](18, 4) NULL,
	[process_variable] [decimal](18, 4) NULL,
	[control_mode] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[last_reading_at] [datetime2](7) NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[is_active] [bit] NOT NULL,
 CONSTRAINT [PK_l2_control] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_l2_control_code] UNIQUE NONCLUSTERED 
(
	[loop_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[isa95].[l2_control_loops]') AND name = N'IX_l2_control_loops_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_l2_control_loops_company_id_fk] ON [isa95].[l2_control_loops]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[isa95].[DF__l2_control_l__id__51B329F5]') AND type = 'D')
BEGIN
ALTER TABLE [isa95].[l2_control_loops] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[isa95].[DF__l2_contro__is_ac__52A74E2E]') AND type = 'D')
BEGIN
ALTER TABLE [isa95].[l2_control_loops] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[isa95].[FK_l2_control_loops_company_id]') AND parent_object_id = OBJECT_ID(N'[isa95].[l2_control_loops]'))
ALTER TABLE [isa95].[l2_control_loops]  WITH CHECK ADD  CONSTRAINT [FK_l2_control_loops_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[isa95].[FK_l2_control_loops_company_id]') AND parent_object_id = OBJECT_ID(N'[isa95].[l2_control_loops]'))
ALTER TABLE [isa95].[l2_control_loops] CHECK CONSTRAINT [FK_l2_control_loops_company_id]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[isa95].[trg_audit_isa95_l2_control_loops]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [isa95].[trg_audit_isa95_l2_control_loops] ON [isa95].[l2_control_loops]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''isa95.l2_control_loops'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [isa95].[l2_control_loops] ENABLE TRIGGER [trg_audit_isa95_l2_control_loops]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[isa95].[l3_operations_definition]') AND type in (N'U'))
BEGIN
CREATE TABLE [isa95].[l3_operations_definition](
	[id] [uniqueidentifier] NOT NULL,
	[operation_code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[operation_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[l4_order_id] [uniqueidentifier] NULL,
	[manufacturing_order_id] [uniqueidentifier] NULL,
	[equipment_id] [uniqueidentifier] NULL,
	[scheduled_start] [datetime2](7) NULL,
	[scheduled_end] [datetime2](7) NULL,
	[actual_start] [datetime2](7) NULL,
	[actual_end] [datetime2](7) NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
 CONSTRAINT [PK_l3_operations] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_l3_operations_code] UNIQUE NONCLUSTERED 
(
	[operation_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[isa95].[l3_operations_definition]') AND name = N'IX_l3_operations_definition_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_l3_operations_definition_company_id_fk] ON [isa95].[l3_operations_definition]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[isa95].[l3_operations_definition]') AND name = N'IX_l3_operations_definition_manufacturing_order_id_fk')
CREATE NONCLUSTERED INDEX [IX_l3_operations_definition_manufacturing_order_id_fk] ON [isa95].[l3_operations_definition]
(
	[manufacturing_order_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[isa95].[DF__l3_operation__id__4BFA509F]') AND type = 'D')
BEGIN
ALTER TABLE [isa95].[l3_operations_definition] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[isa95].[DF__l3_operat__statu__4CEE74D8]') AND type = 'D')
BEGIN
ALTER TABLE [isa95].[l3_operations_definition] ADD  DEFAULT ('planned') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[isa95].[FK_l3_operations_definition_company_id]') AND parent_object_id = OBJECT_ID(N'[isa95].[l3_operations_definition]'))
ALTER TABLE [isa95].[l3_operations_definition]  WITH CHECK ADD  CONSTRAINT [FK_l3_operations_definition_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[isa95].[FK_l3_operations_definition_company_id]') AND parent_object_id = OBJECT_ID(N'[isa95].[l3_operations_definition]'))
ALTER TABLE [isa95].[l3_operations_definition] CHECK CONSTRAINT [FK_l3_operations_definition_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[isa95].[FK_l3_operations_definition_manufacturing_order_id_to_manufacturing_orders]') AND parent_object_id = OBJECT_ID(N'[isa95].[l3_operations_definition]'))
ALTER TABLE [isa95].[l3_operations_definition]  WITH CHECK ADD  CONSTRAINT [FK_l3_operations_definition_manufacturing_order_id_to_manufacturing_orders] FOREIGN KEY([manufacturing_order_id])
REFERENCES [maintenance].[manufacturing_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[isa95].[FK_l3_operations_definition_manufacturing_order_id_to_manufacturing_orders]') AND parent_object_id = OBJECT_ID(N'[isa95].[l3_operations_definition]'))
ALTER TABLE [isa95].[l3_operations_definition] CHECK CONSTRAINT [FK_l3_operations_definition_manufacturing_order_id_to_manufacturing_orders]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[isa95].[CK_l3_operations_type]') AND parent_object_id = OBJECT_ID(N'[isa95].[l3_operations_definition]'))
ALTER TABLE [isa95].[l3_operations_definition]  WITH CHECK ADD  CONSTRAINT [CK_l3_operations_type] CHECK  (([operation_type]='inventory' OR [operation_type]='maintenance' OR [operation_type]='quality' OR [operation_type]='production'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[isa95].[CK_l3_operations_type]') AND parent_object_id = OBJECT_ID(N'[isa95].[l3_operations_definition]'))
ALTER TABLE [isa95].[l3_operations_definition] CHECK CONSTRAINT [CK_l3_operations_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[isa95].[trg_audit_isa95_l3_operations_definition]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [isa95].[trg_audit_isa95_l3_operations_definition] ON [isa95].[l3_operations_definition]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''isa95.l3_operations_definition'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [isa95].[l3_operations_definition] ENABLE TRIGGER [trg_audit_isa95_l3_operations_definition]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[isa95].[l4_business_orders]') AND type in (N'U'))
BEGIN
CREATE TABLE [isa95].[l4_business_orders](
	[id] [uniqueidentifier] NOT NULL,
	[l4_order_code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[order_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[customer_id] [uniqueidentifier] NULL,
	[external_ref] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[priority] [int] NOT NULL,
	[promised_date] [date] NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
 CONSTRAINT [PK_l4_business_orders] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_l4_business_orders_code] UNIQUE NONCLUSTERED 
(
	[l4_order_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[isa95].[l4_business_orders]') AND name = N'IX_l4_business_orders_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_l4_business_orders_company_id_fk] ON [isa95].[l4_business_orders]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[isa95].[l4_business_orders]') AND name = N'IX_l4_business_orders_customer_id_fk')
CREATE NONCLUSTERED INDEX [IX_l4_business_orders_customer_id_fk] ON [isa95].[l4_business_orders]
(
	[customer_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[isa95].[DF__l4_business___id__43650A9E]') AND type = 'D')
BEGIN
ALTER TABLE [isa95].[l4_business_orders] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[isa95].[DF__l4_busine__prior__44592ED7]') AND type = 'D')
BEGIN
ALTER TABLE [isa95].[l4_business_orders] ADD  DEFAULT ((5)) FOR [priority]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[isa95].[DF__l4_busine__statu__454D5310]') AND type = 'D')
BEGIN
ALTER TABLE [isa95].[l4_business_orders] ADD  DEFAULT ('planned') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[isa95].[DF__l4_busine__creat__46417749]') AND type = 'D')
BEGIN
ALTER TABLE [isa95].[l4_business_orders] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[isa95].[FK_l4_business_orders_company_id]') AND parent_object_id = OBJECT_ID(N'[isa95].[l4_business_orders]'))
ALTER TABLE [isa95].[l4_business_orders]  WITH CHECK ADD  CONSTRAINT [FK_l4_business_orders_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[isa95].[FK_l4_business_orders_company_id]') AND parent_object_id = OBJECT_ID(N'[isa95].[l4_business_orders]'))
ALTER TABLE [isa95].[l4_business_orders] CHECK CONSTRAINT [FK_l4_business_orders_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[isa95].[FK_l4_business_orders_customer_id]') AND parent_object_id = OBJECT_ID(N'[isa95].[l4_business_orders]'))
ALTER TABLE [isa95].[l4_business_orders]  WITH CHECK ADD  CONSTRAINT [FK_l4_business_orders_customer_id] FOREIGN KEY([customer_id])
REFERENCES [engineering].[customers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[isa95].[FK_l4_business_orders_customer_id]') AND parent_object_id = OBJECT_ID(N'[isa95].[l4_business_orders]'))
ALTER TABLE [isa95].[l4_business_orders] CHECK CONSTRAINT [FK_l4_business_orders_customer_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[isa95].[CK_l4_business_orders_status]') AND parent_object_id = OBJECT_ID(N'[isa95].[l4_business_orders]'))
ALTER TABLE [isa95].[l4_business_orders]  WITH CHECK ADD  CONSTRAINT [CK_l4_business_orders_status] CHECK  (([status]='cancelled' OR [status]='completed' OR [status]='in_progress' OR [status]='released' OR [status]='planned'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[isa95].[CK_l4_business_orders_status]') AND parent_object_id = OBJECT_ID(N'[isa95].[l4_business_orders]'))
ALTER TABLE [isa95].[l4_business_orders] CHECK CONSTRAINT [CK_l4_business_orders_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[isa95].[CK_l4_business_orders_type]') AND parent_object_id = OBJECT_ID(N'[isa95].[l4_business_orders]'))
ALTER TABLE [isa95].[l4_business_orders]  WITH CHECK ADD  CONSTRAINT [CK_l4_business_orders_type] CHECK  (([order_type]='commercial' OR [order_type]='engineering' OR [order_type]='maintenance' OR [order_type]='manufacturing'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[isa95].[CK_l4_business_orders_type]') AND parent_object_id = OBJECT_ID(N'[isa95].[l4_business_orders]'))
ALTER TABLE [isa95].[l4_business_orders] CHECK CONSTRAINT [CK_l4_business_orders_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[isa95].[trg_audit_isa95_l4_business_orders]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [isa95].[trg_audit_isa95_l4_business_orders] ON [isa95].[l4_business_orders]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''isa95.l4_business_orders'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [isa95].[l4_business_orders] ENABLE TRIGGER [trg_audit_isa95_l4_business_orders]
GO

-- ##### VISTAS (1) — IF NOT EXISTS #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[isa95].[v_equipment_master]'))
EXEC dbo.sp_executesql @statement = N'
CREATE   VIEW isa95.v_equipment_master AS
SELECT
    m.id AS equipment_id,
    m.asset_code AS equipment_code,
    m.name AS equipment_name,
    m.machine_category AS equipment_category,
    m.status AS equipment_status,
    m.max_spindle_rpm,
    m.positioning_accuracy_mm,
    m.machine_rate_eur_hour,
    m.maintenance_interval_hours,
    m.company_id,
    m.is_active
FROM master.machines m
' 
GO

-- ##### FUNCIONES (0) — IF NOT EXISTS #####
GO

-- ##### PROCEDIMIENTOS (0) — CREATE OR ALTER #####
GO

-- ##### POLITICAS RLS (IF NOT EXISTS + EXEC) #####
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_isa95_l0_physical_devices')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_isa95_l0_physical_devices] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [isa95].[l0_physical_devices]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_isa95_l1_io_signals')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_isa95_l1_io_signals] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [isa95].[l1_io_signals]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_isa95_l2_control_loops')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_isa95_l2_control_loops] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [isa95].[l2_control_loops]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_isa95_l3_operations_definition')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_isa95_l3_operations_definition] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [isa95].[l3_operations_definition]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_isa95_l4_business_orders')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_isa95_l4_business_orders] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [isa95].[l4_business_orders]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
