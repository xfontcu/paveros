/* ============================================================================
   MODULO: manufacturing  —  archivo canonico (enjambre mitocondrial: 1 .sql por modulo)
   Generado FIELMENTE desde [PaverBD_STAGING] (la BD es la fuente de verdad) via SMO + RLS.
   Idempotente: tablas/vistas/funcs/triggers IF NOT EXISTS; procs CREATE OR ALTER;
   RLS IF NOT EXISTS + EXEC. APLICAR: sqlcmd -S localhost -E -d [PaverBD_STAGING] -I -f 65001 -b -i <archivo>
   Tras re-aplicar: re-baselinear dome_sentry de los procs cambiados.
   Inventario: 5 tablas, 0 vistas, 0 funcs, 0 procs, 3 RLS.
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
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[manufacturing].[cnc_run_disputes_outbox]') AND type in (N'U'))
BEGIN
CREATE TABLE [manufacturing].[cnc_run_disputes_outbox](
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[dispute_uuid] [uniqueidentifier] NOT NULL,
	[cnc_run_id] [bigint] NOT NULL,
	[disputed_by] [uniqueidentifier] NOT NULL,
	[dispute_reason] [nvarchar](2000) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[disputed_at_caja_utc] [datetime2](7) NOT NULL,
	[caja_id] [uniqueidentifier] NOT NULL,
	[cosign_signature] [varbinary](max) NOT NULL,
	[sync_status] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[synced_at_hub_utc] [datetime2](7) NULL,
	[hub_cnc_run_id] [bigint] NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[is_demo_data] [bit] NOT NULL,
	[created_at_utc] [datetime2](7) NOT NULL,
 CONSTRAINT [PK_cnc_run_disputes_outbox] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_cnc_run_disputes_outbox_uuid] UNIQUE NONCLUSTERED 
(
	[dispute_uuid] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[manufacturing].[cnc_run_disputes_outbox]') AND name = N'IX_cnc_run_disputes_outbox_entity')
CREATE NONCLUSTERED INDEX [IX_cnc_run_disputes_outbox_entity] ON [manufacturing].[cnc_run_disputes_outbox]
(
	[cnc_run_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[manufacturing].[cnc_run_disputes_outbox]') AND name = N'IX_cnc_run_disputes_outbox_status_ts')
CREATE NONCLUSTERED INDEX [IX_cnc_run_disputes_outbox_status_ts] ON [manufacturing].[cnc_run_disputes_outbox]
(
	[sync_status] ASC,
	[disputed_at_caja_utc] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[manufacturing].[DF_cnc_run_disputes_outbox_status]') AND type = 'D')
BEGIN
ALTER TABLE [manufacturing].[cnc_run_disputes_outbox] ADD  CONSTRAINT [DF_cnc_run_disputes_outbox_status]  DEFAULT (N'PENDING') FOR [sync_status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[manufacturing].[DF_cnc_run_disputes_outbox_is_demo]') AND type = 'D')
BEGIN
ALTER TABLE [manufacturing].[cnc_run_disputes_outbox] ADD  CONSTRAINT [DF_cnc_run_disputes_outbox_is_demo]  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[manufacturing].[DF_cnc_run_disputes_outbox_created_at]') AND type = 'D')
BEGIN
ALTER TABLE [manufacturing].[cnc_run_disputes_outbox] ADD  CONSTRAINT [DF_cnc_run_disputes_outbox_created_at]  DEFAULT (sysutcdatetime()) FOR [created_at_utc]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[manufacturing].[FK_cnc_run_disputes_outbox_box]') AND parent_object_id = OBJECT_ID(N'[manufacturing].[cnc_run_disputes_outbox]'))
ALTER TABLE [manufacturing].[cnc_run_disputes_outbox]  WITH CHECK ADD  CONSTRAINT [FK_cnc_run_disputes_outbox_box] FOREIGN KEY([caja_id])
REFERENCES [nexus].[boxes] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[manufacturing].[FK_cnc_run_disputes_outbox_box]') AND parent_object_id = OBJECT_ID(N'[manufacturing].[cnc_run_disputes_outbox]'))
ALTER TABLE [manufacturing].[cnc_run_disputes_outbox] CHECK CONSTRAINT [FK_cnc_run_disputes_outbox_box]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[manufacturing].[CK_cnc_run_disputes_outbox_status]') AND parent_object_id = OBJECT_ID(N'[manufacturing].[cnc_run_disputes_outbox]'))
ALTER TABLE [manufacturing].[cnc_run_disputes_outbox]  WITH CHECK ADD  CONSTRAINT [CK_cnc_run_disputes_outbox_status] CHECK  (([sync_status]=N'CONFLICT_REVIEW' OR [sync_status]=N'REJECTED' OR [sync_status]=N'SYNCED' OR [sync_status]=N'PENDING'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[manufacturing].[CK_cnc_run_disputes_outbox_status]') AND parent_object_id = OBJECT_ID(N'[manufacturing].[cnc_run_disputes_outbox]'))
ALTER TABLE [manufacturing].[cnc_run_disputes_outbox] CHECK CONSTRAINT [CK_cnc_run_disputes_outbox_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[manufacturing].[CK_cnc_run_disputes_outbox_synced_coherence]') AND parent_object_id = OBJECT_ID(N'[manufacturing].[cnc_run_disputes_outbox]'))
ALTER TABLE [manufacturing].[cnc_run_disputes_outbox]  WITH CHECK ADD  CONSTRAINT [CK_cnc_run_disputes_outbox_synced_coherence] CHECK  (([sync_status]=N'SYNCED' AND [synced_at_hub_utc] IS NOT NULL AND [hub_cnc_run_id] IS NOT NULL OR [sync_status]<>N'SYNCED'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[manufacturing].[CK_cnc_run_disputes_outbox_synced_coherence]') AND parent_object_id = OBJECT_ID(N'[manufacturing].[cnc_run_disputes_outbox]'))
ALTER TABLE [manufacturing].[cnc_run_disputes_outbox] CHECK CONSTRAINT [CK_cnc_run_disputes_outbox_synced_coherence]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[manufacturing].[trg_audit_manufacturing_cnc_run_disputes_outbox]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [manufacturing].[trg_audit_manufacturing_cnc_run_disputes_outbox] ON [manufacturing].[cnc_run_disputes_outbox]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''manufacturing.cnc_run_disputes_outbox'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [manufacturing].[cnc_run_disputes_outbox] ENABLE TRIGGER [trg_audit_manufacturing_cnc_run_disputes_outbox]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[manufacturing].[machine_product_performance]') AND type in (N'U'))
BEGIN
CREATE TABLE [manufacturing].[machine_product_performance](
	[id] [int] IDENTITY(1,1) NOT NULL,
	[machine_id] [uniqueidentifier] NULL,
	[product_id] [uniqueidentifier] NULL,
	[die_id] [uniqueidentifier] NULL,
	[period_year] [int] NOT NULL,
	[period_month] [int] NOT NULL,
	[planned_qty] [int] NULL,
	[actual_qty] [int] NULL,
	[good_qty] [int] NULL,
	[rejected_qty] [int] NULL,
	[avg_cycle_sec] [float] NULL,
	[oee_pct] [float] NULL,
	[notes] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[manufacturing].[DF__machine_p__creat__12244B73]') AND type = 'D')
BEGIN
ALTER TABLE [manufacturing].[machine_product_performance] ADD  DEFAULT (getdate()) FOR [created_at]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[manufacturing].[process_parameters]') AND type in (N'U'))
BEGIN
CREATE TABLE [manufacturing].[process_parameters](
	[id] [int] IDENTITY(1,1) NOT NULL,
	[machine_id] [uniqueidentifier] NULL,
	[die_id] [uniqueidentifier] NULL,
	[category] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[param_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[param_value] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[min_value] [float] NULL,
	[max_value] [float] NULL,
	[target_value] [float] NULL,
	[unit] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[notes] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[updated_at] [datetime2](7) NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[manufacturing].[DF__process_p__is_ac__18D14902]') AND type = 'D')
BEGIN
ALTER TABLE [manufacturing].[process_parameters] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[manufacturing].[DF__process_p__creat__19C56D3B]') AND type = 'D')
BEGIN
ALTER TABLE [manufacturing].[process_parameters] ADD  DEFAULT (getdate()) FOR [created_at]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[manufacturing].[production_capabilities]') AND type in (N'U'))
BEGIN
CREATE TABLE [manufacturing].[production_capabilities](
	[id] [int] IDENTITY(1,1) NOT NULL,
	[machine_id] [uniqueidentifier] NULL,
	[capability_type] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[capability_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[min_value] [float] NULL,
	[max_value] [float] NULL,
	[unit] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NULL,
	[notes] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[updated_at] [datetime2](7) NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[manufacturing].[DF__productio__is_ac__0E53BA8F]') AND type = 'D')
BEGIN
ALTER TABLE [manufacturing].[production_capabilities] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[manufacturing].[DF__productio__creat__0F47DEC8]') AND type = 'D')
BEGIN
ALTER TABLE [manufacturing].[production_capabilities] ADD  DEFAULT (getdate()) FOR [created_at]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[manufacturing].[trg_audit_manufacturing_production_capabilities]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [manufacturing].[trg_audit_manufacturing_production_capabilities] ON [manufacturing].[production_capabilities]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''manufacturing.production_capabilities'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [manufacturing].[production_capabilities] ENABLE TRIGGER [trg_audit_manufacturing_production_capabilities]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[manufacturing].[shift_handovers]') AND type in (N'U'))
BEGIN
CREATE TABLE [manufacturing].[shift_handovers](
	[id] [int] IDENTITY(1,1) NOT NULL,
	[handover_date] [date] NOT NULL,
	[shift_from] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[shift_to] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[area_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NULL,
	[operator_from] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[operator_to] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[pending_issues] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[completed_tasks] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[safety_notes] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[quality_notes] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[notes] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[acknowledged] [bit] NOT NULL,
	[acknowledged_at] [datetime2](7) NULL,
	[created_at] [datetime2](7) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[manufacturing].[DF__shift_han__ackno__1500B81E]') AND type = 'D')
BEGIN
ALTER TABLE [manufacturing].[shift_handovers] ADD  DEFAULT ((0)) FOR [acknowledged]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[manufacturing].[DF__shift_han__creat__15F4DC57]') AND type = 'D')
BEGIN
ALTER TABLE [manufacturing].[shift_handovers] ADD  DEFAULT (getdate()) FOR [created_at]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[manufacturing].[trg_audit_manufacturing_shift_handovers]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [manufacturing].[trg_audit_manufacturing_shift_handovers] ON [manufacturing].[shift_handovers]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''manufacturing.shift_handovers'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [manufacturing].[shift_handovers] ENABLE TRIGGER [trg_audit_manufacturing_shift_handovers]
GO

-- ##### VISTAS (0) — IF NOT EXISTS #####
GO

-- ##### FUNCIONES (0) — IF NOT EXISTS #####
GO

-- ##### PROCEDIMIENTOS (0) — CREATE OR ALTER #####
GO

-- ##### POLITICAS RLS (IF NOT EXISTS + EXEC) #####
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='rls_manufacturing_cnc_run_disputes_outbox')
EXEC('CREATE SECURITY POLICY [dbo].[rls_manufacturing_cnc_run_disputes_outbox] 
ADD FILTER PREDICATE [dbo].[fn_rls_company_and_demo]([company_id],[is_demo_data]) ON [manufacturing].[cnc_run_disputes_outbox],
ADD BLOCK PREDICATE [dbo].[fn_rls_company_and_demo]([company_id],[is_demo_data]) ON [manufacturing].[cnc_run_disputes_outbox] AFTER INSERT,
ADD BLOCK PREDICATE [dbo].[fn_rls_company_and_demo]([company_id],[is_demo_data]) ON [manufacturing].[cnc_run_disputes_outbox] AFTER UPDATE
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_manufacturing_production_capabilities')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_manufacturing_production_capabilities] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [manufacturing].[production_capabilities],
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [manufacturing].[production_capabilities] AFTER INSERT,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [manufacturing].[production_capabilities] AFTER UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [manufacturing].[production_capabilities] BEFORE UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [manufacturing].[production_capabilities] BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_manufacturing_shift_handovers')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_manufacturing_shift_handovers] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [manufacturing].[shift_handovers],
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [manufacturing].[shift_handovers] AFTER INSERT,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [manufacturing].[shift_handovers] AFTER UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [manufacturing].[shift_handovers] BEFORE UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [manufacturing].[shift_handovers] BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
