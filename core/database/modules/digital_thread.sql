/* ============================================================================
   MODULO: digital_thread  —  archivo canonico (enjambre mitocondrial: 1 .sql por modulo)
   Generado FIELMENTE desde [PaverBD_STAGING] (la BD es la fuente de verdad) via SMO + RLS.
   Idempotente: tablas/vistas/funcs/triggers IF NOT EXISTS; procs CREATE OR ALTER;
   RLS IF NOT EXISTS + EXEC. APLICAR: sqlcmd -S localhost -E -d [PaverBD_STAGING] -I -f 65001 -b -i <archivo>
   Tras re-aplicar: re-baselinear dome_sentry de los procs cambiados.
   Inventario: 5 tablas, 1 vistas, 0 funcs, 3 procs, 5 RLS.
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
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[digital_thread].[machine_capabilities]') AND type in (N'U'))
BEGIN
CREATE TABLE [digital_thread].[machine_capabilities](
	[capability_id] [int] IDENTITY(1,1) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[machine_id] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[product_id] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[die_id] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[capability_type] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[max_strokes_per_hour] [int] NULL,
	[cycle_time_seconds] [decimal](8, 2) NULL,
	[scrap_rate_percent] [decimal](5, 2) NULL,
	[oee_baseline] [decimal](5, 2) NULL,
	[operator_skill_required] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[training_required] [bit] NULL,
	[certified_date] [date] NULL,
	[expiry_date] [date] NULL,
	[is_active] [bit] NOT NULL,
	[created_date] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_date] [datetime2](7) NULL,
	[modified_by] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
PRIMARY KEY CLUSTERED 
(
	[capability_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[digital_thread].[machine_capabilities]') AND name = N'IDX_machine_capabilities_machine')
CREATE NONCLUSTERED INDEX [IDX_machine_capabilities_machine] ON [digital_thread].[machine_capabilities]
(
	[machine_id] ASC,
	[capability_type] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[digital_thread].[machine_capabilities]') AND name = N'IX_machine_capabilities_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_machine_capabilities_company_id_fk] ON [digital_thread].[machine_capabilities]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[digital_thread].[DF__machine_c__train__6288B03C]') AND type = 'D')
BEGIN
ALTER TABLE [digital_thread].[machine_capabilities] ADD  DEFAULT ((0)) FOR [training_required]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[digital_thread].[DF__machine_c__is_ac__637CD475]') AND type = 'D')
BEGIN
ALTER TABLE [digital_thread].[machine_capabilities] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[digital_thread].[DF__machine_c__creat__6470F8AE]') AND type = 'D')
BEGIN
ALTER TABLE [digital_thread].[machine_capabilities] ADD  DEFAULT (getutcdate()) FOR [created_date]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[digital_thread].[FK_machcap_company]') AND parent_object_id = OBJECT_ID(N'[digital_thread].[machine_capabilities]'))
ALTER TABLE [digital_thread].[machine_capabilities]  WITH CHECK ADD  CONSTRAINT [FK_machcap_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[digital_thread].[FK_machcap_company]') AND parent_object_id = OBJECT_ID(N'[digital_thread].[machine_capabilities]'))
ALTER TABLE [digital_thread].[machine_capabilities] CHECK CONSTRAINT [FK_machcap_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[digital_thread].[CK_capability_type]') AND parent_object_id = OBJECT_ID(N'[digital_thread].[machine_capabilities]'))
ALTER TABLE [digital_thread].[machine_capabilities]  WITH CHECK ADD  CONSTRAINT [CK_capability_type] CHECK  (([capability_type]='PROHIBITED' OR [capability_type]='RESTRICTED' OR [capability_type]='CERTIFIED' OR [capability_type]='PREFERRED' OR [capability_type]='CAN_PRODUCE'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[digital_thread].[CK_capability_type]') AND parent_object_id = OBJECT_ID(N'[digital_thread].[machine_capabilities]'))
ALTER TABLE [digital_thread].[machine_capabilities] CHECK CONSTRAINT [CK_capability_type]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[digital_thread].[CK_machine_capabilities_cycle_time_seconds_nonneg]') AND parent_object_id = OBJECT_ID(N'[digital_thread].[machine_capabilities]'))
ALTER TABLE [digital_thread].[machine_capabilities]  WITH CHECK ADD  CONSTRAINT [CK_machine_capabilities_cycle_time_seconds_nonneg] CHECK  (([cycle_time_seconds] IS NULL OR [cycle_time_seconds]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[digital_thread].[CK_machine_capabilities_cycle_time_seconds_nonneg]') AND parent_object_id = OBJECT_ID(N'[digital_thread].[machine_capabilities]'))
ALTER TABLE [digital_thread].[machine_capabilities] CHECK CONSTRAINT [CK_machine_capabilities_cycle_time_seconds_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[digital_thread].[CK_machine_capabilities_scrap_rate_percent_pct]') AND parent_object_id = OBJECT_ID(N'[digital_thread].[machine_capabilities]'))
ALTER TABLE [digital_thread].[machine_capabilities]  WITH CHECK ADD  CONSTRAINT [CK_machine_capabilities_scrap_rate_percent_pct] CHECK  (([scrap_rate_percent] IS NULL OR [scrap_rate_percent]>=(0) AND [scrap_rate_percent]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[digital_thread].[CK_machine_capabilities_scrap_rate_percent_pct]') AND parent_object_id = OBJECT_ID(N'[digital_thread].[machine_capabilities]'))
ALTER TABLE [digital_thread].[machine_capabilities] CHECK CONSTRAINT [CK_machine_capabilities_scrap_rate_percent_pct]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[digital_thread].[CK_oee_baseline]') AND parent_object_id = OBJECT_ID(N'[digital_thread].[machine_capabilities]'))
ALTER TABLE [digital_thread].[machine_capabilities]  WITH CHECK ADD  CONSTRAINT [CK_oee_baseline] CHECK  (([oee_baseline]>=(0) AND [oee_baseline]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[digital_thread].[CK_oee_baseline]') AND parent_object_id = OBJECT_ID(N'[digital_thread].[machine_capabilities]'))
ALTER TABLE [digital_thread].[machine_capabilities] CHECK CONSTRAINT [CK_oee_baseline]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[digital_thread].[trg_audit_digital_thread_machine_capabilities]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [digital_thread].[trg_audit_digital_thread_machine_capabilities] ON [digital_thread].[machine_capabilities]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''digital_thread.machine_capabilities'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [digital_thread].[machine_capabilities] ENABLE TRIGGER [trg_audit_digital_thread_machine_capabilities]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[digital_thread].[performance_baselines]') AND type in (N'U'))
BEGIN
CREATE TABLE [digital_thread].[performance_baselines](
	[baseline_id] [int] IDENTITY(1,1) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[machine_id] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[product_id] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[metric_name] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[baseline_value] [decimal](12, 4) NOT NULL,
	[min_acceptable] [decimal](12, 4) NULL,
	[max_acceptable] [decimal](12, 4) NULL,
	[improvement_target] [decimal](12, 4) NULL,
	[baseline_date] [date] NOT NULL,
	[effective_from] [date] NULL,
	[effective_to] [date] NULL,
	[calculation_method] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_date] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
PRIMARY KEY CLUSTERED 
(
	[baseline_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[digital_thread].[performance_baselines]') AND name = N'IDX_perf_baseline_machine')
CREATE NONCLUSTERED INDEX [IDX_perf_baseline_machine] ON [digital_thread].[performance_baselines]
(
	[machine_id] ASC,
	[baseline_date] DESC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[digital_thread].[performance_baselines]') AND name = N'IX_performance_baselines_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_performance_baselines_company_id_fk] ON [digital_thread].[performance_baselines]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[digital_thread].[DF__performan__is_ac__73B33C3E]') AND type = 'D')
BEGIN
ALTER TABLE [digital_thread].[performance_baselines] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[digital_thread].[DF__performan__creat__74A76077]') AND type = 'D')
BEGIN
ALTER TABLE [digital_thread].[performance_baselines] ADD  DEFAULT (getutcdate()) FOR [created_date]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[digital_thread].[FK_perfbaseline_company]') AND parent_object_id = OBJECT_ID(N'[digital_thread].[performance_baselines]'))
ALTER TABLE [digital_thread].[performance_baselines]  WITH CHECK ADD  CONSTRAINT [FK_perfbaseline_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[digital_thread].[FK_perfbaseline_company]') AND parent_object_id = OBJECT_ID(N'[digital_thread].[performance_baselines]'))
ALTER TABLE [digital_thread].[performance_baselines] CHECK CONSTRAINT [FK_perfbaseline_company]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[digital_thread].[trg_audit_digital_thread_performance_baselines]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [digital_thread].[trg_audit_digital_thread_performance_baselines] ON [digital_thread].[performance_baselines]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''digital_thread.performance_baselines'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [digital_thread].[performance_baselines] ENABLE TRIGGER [trg_audit_digital_thread_performance_baselines]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[digital_thread].[process_parameters]') AND type in (N'U'))
BEGIN
CREATE TABLE [digital_thread].[process_parameters](
	[param_id] [int] IDENTITY(1,1) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[machine_id] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[param_name] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[param_unit] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[category] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[nominal_value] [decimal](12, 4) NOT NULL,
	[tolerance_plus] [decimal](12, 4) NOT NULL,
	[tolerance_minus] [decimal](12, 4) NOT NULL,
	[min_value] [decimal](12, 4) NULL,
	[max_value] [decimal](12, 4) NULL,
	[is_critical] [bit] NULL,
	[is_monitored] [bit] NULL,
	[monitoring_frequency_sec] [int] NULL,
	[is_active] [bit] NOT NULL,
	[created_date] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_date] [datetime2](7) NULL,
	[modified_by] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
PRIMARY KEY CLUSTERED 
(
	[param_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[digital_thread].[process_parameters]') AND name = N'IDX_process_params_machine')
CREATE NONCLUSTERED INDEX [IDX_process_params_machine] ON [digital_thread].[process_parameters]
(
	[machine_id] ASC,
	[is_critical] DESC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[digital_thread].[process_parameters]') AND name = N'IX_process_parameters_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_process_parameters_company_id_fk] ON [digital_thread].[process_parameters]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[digital_thread].[DF__process_p__is_cr__6A29D204]') AND type = 'D')
BEGIN
ALTER TABLE [digital_thread].[process_parameters] ADD  DEFAULT ((0)) FOR [is_critical]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[digital_thread].[DF__process_p__is_mo__6B1DF63D]') AND type = 'D')
BEGIN
ALTER TABLE [digital_thread].[process_parameters] ADD  DEFAULT ((1)) FOR [is_monitored]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[digital_thread].[DF__process_p__is_ac__6C121A76]') AND type = 'D')
BEGIN
ALTER TABLE [digital_thread].[process_parameters] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[digital_thread].[DF__process_p__creat__6D063EAF]') AND type = 'D')
BEGIN
ALTER TABLE [digital_thread].[process_parameters] ADD  DEFAULT (getutcdate()) FOR [created_date]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[digital_thread].[FK_procparam_company]') AND parent_object_id = OBJECT_ID(N'[digital_thread].[process_parameters]'))
ALTER TABLE [digital_thread].[process_parameters]  WITH CHECK ADD  CONSTRAINT [FK_procparam_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[digital_thread].[FK_procparam_company]') AND parent_object_id = OBJECT_ID(N'[digital_thread].[process_parameters]'))
ALTER TABLE [digital_thread].[process_parameters] CHECK CONSTRAINT [FK_procparam_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[digital_thread].[CK_min_max]') AND parent_object_id = OBJECT_ID(N'[digital_thread].[process_parameters]'))
ALTER TABLE [digital_thread].[process_parameters]  WITH CHECK ADD  CONSTRAINT [CK_min_max] CHECK  (([min_value]<=[max_value]))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[digital_thread].[CK_min_max]') AND parent_object_id = OBJECT_ID(N'[digital_thread].[process_parameters]'))
ALTER TABLE [digital_thread].[process_parameters] CHECK CONSTRAINT [CK_min_max]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[digital_thread].[CK_tolerance_minus]') AND parent_object_id = OBJECT_ID(N'[digital_thread].[process_parameters]'))
ALTER TABLE [digital_thread].[process_parameters]  WITH CHECK ADD  CONSTRAINT [CK_tolerance_minus] CHECK  (([tolerance_minus]>(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[digital_thread].[CK_tolerance_minus]') AND parent_object_id = OBJECT_ID(N'[digital_thread].[process_parameters]'))
ALTER TABLE [digital_thread].[process_parameters] CHECK CONSTRAINT [CK_tolerance_minus]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[digital_thread].[CK_tolerance_plus]') AND parent_object_id = OBJECT_ID(N'[digital_thread].[process_parameters]'))
ALTER TABLE [digital_thread].[process_parameters]  WITH CHECK ADD  CONSTRAINT [CK_tolerance_plus] CHECK  (([tolerance_plus]>(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[digital_thread].[CK_tolerance_plus]') AND parent_object_id = OBJECT_ID(N'[digital_thread].[process_parameters]'))
ALTER TABLE [digital_thread].[process_parameters] CHECK CONSTRAINT [CK_tolerance_plus]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[digital_thread].[trg_audit_digital_thread_process_parameters]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [digital_thread].[trg_audit_digital_thread_process_parameters] ON [digital_thread].[process_parameters]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''digital_thread.process_parameters'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [digital_thread].[process_parameters] ENABLE TRIGGER [trg_audit_digital_thread_process_parameters]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[digital_thread].[shift_handovers]') AND type in (N'U'))
BEGIN
CREATE TABLE [digital_thread].[shift_handovers](
	[handover_id] [int] IDENTITY(1,1) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[handover_date] [date] NOT NULL,
	[from_shift] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[to_shift] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[area_name] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[machines_running] [int] NULL,
	[machines_down] [int] NULL,
	[open_incidents] [int] NULL,
	[quality_issues] [int] NULL,
	[safety_issues] [int] NULL,
	[production_summary] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[issues_notes] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[maintenance_notes] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[recommendations] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[acknowledged] [bit] NULL,
	[acknowledged_by] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[acknowledged_date] [datetime2](7) NULL,
	[created_by] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[created_date] [datetime2](7) NOT NULL,
	[modified_date] [datetime2](7) NULL,
	[modified_by] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
PRIMARY KEY CLUSTERED 
(
	[handover_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[digital_thread].[shift_handovers]') AND name = N'IDX_shift_handovers_company_date')
CREATE NONCLUSTERED INDEX [IDX_shift_handovers_company_date] ON [digital_thread].[shift_handovers]
(
	[company_id] ASC,
	[handover_date] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[digital_thread].[DF__shift_han__machi__58FF4602]') AND type = 'D')
BEGIN
ALTER TABLE [digital_thread].[shift_handovers] ADD  DEFAULT ((0)) FOR [machines_running]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[digital_thread].[DF__shift_han__machi__59F36A3B]') AND type = 'D')
BEGIN
ALTER TABLE [digital_thread].[shift_handovers] ADD  DEFAULT ((0)) FOR [machines_down]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[digital_thread].[DF__shift_han__open___5AE78E74]') AND type = 'D')
BEGIN
ALTER TABLE [digital_thread].[shift_handovers] ADD  DEFAULT ((0)) FOR [open_incidents]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[digital_thread].[DF__shift_han__quali__5BDBB2AD]') AND type = 'D')
BEGIN
ALTER TABLE [digital_thread].[shift_handovers] ADD  DEFAULT ((0)) FOR [quality_issues]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[digital_thread].[DF__shift_han__safet__5CCFD6E6]') AND type = 'D')
BEGIN
ALTER TABLE [digital_thread].[shift_handovers] ADD  DEFAULT ((0)) FOR [safety_issues]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[digital_thread].[DF__shift_han__ackno__5DC3FB1F]') AND type = 'D')
BEGIN
ALTER TABLE [digital_thread].[shift_handovers] ADD  DEFAULT ((0)) FOR [acknowledged]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[digital_thread].[DF__shift_han__creat__5EB81F58]') AND type = 'D')
BEGIN
ALTER TABLE [digital_thread].[shift_handovers] ADD  DEFAULT (getutcdate()) FOR [created_date]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[digital_thread].[FK_handovers_company]') AND parent_object_id = OBJECT_ID(N'[digital_thread].[shift_handovers]'))
ALTER TABLE [digital_thread].[shift_handovers]  WITH CHECK ADD  CONSTRAINT [FK_handovers_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[digital_thread].[FK_handovers_company]') AND parent_object_id = OBJECT_ID(N'[digital_thread].[shift_handovers]'))
ALTER TABLE [digital_thread].[shift_handovers] CHECK CONSTRAINT [FK_handovers_company]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[digital_thread].[TR_handover_auto_ack]'))
EXEC dbo.sp_executesql @statement = N'
CREATE TRIGGER [digital_thread].[TR_handover_auto_ack]
    ON [digital_thread].[shift_handovers]
    AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON

    -- Auto-acknowledge handovers older than 24h if still pending
    UPDATE digital_thread.shift_handovers
    SET acknowledged = 1,
        acknowledged_by = ''SYSTEM_AUTO_ACK'',
        acknowledged_date = GETUTCDATE()
    WHERE handover_id IN (SELECT handover_id FROM inserted)
    AND DATEDIFF(HOUR, created_date, GETUTCDATE()) > 24
    AND acknowledged = 0

END
' 
GO
ALTER TABLE [digital_thread].[shift_handovers] ENABLE TRIGGER [TR_handover_auto_ack]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[digital_thread].[trg_audit_digital_thread_shift_handovers]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [digital_thread].[trg_audit_digital_thread_shift_handovers] ON [digital_thread].[shift_handovers]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''digital_thread.shift_handovers'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [digital_thread].[shift_handovers] ENABLE TRIGGER [trg_audit_digital_thread_shift_handovers]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[digital_thread].[thread_links]') AND type in (N'U'))
BEGIN
CREATE TABLE [digital_thread].[thread_links](
	[link_id] [int] IDENTITY(1,1) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[source_entity_type] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[source_entity_id] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[source_entity_name] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NULL,
	[target_entity_type] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[target_entity_id] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[target_entity_name] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NULL,
	[link_type] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[link_strength] [decimal](4, 2) NULL,
	[is_bidirectional] [bit] NULL,
	[created_date] [datetime2](7) NOT NULL,
	[last_executed] [datetime2](7) NULL,
	[execution_count] [int] NULL,
	[is_active] [bit] NOT NULL,
	[is_critical] [bit] NULL,
	[created_by] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_date] [datetime2](7) NULL,
	[modified_by] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
PRIMARY KEY CLUSTERED 
(
	[link_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[digital_thread].[thread_links]') AND name = N'IDX_thread_links_company')
CREATE NONCLUSTERED INDEX [IDX_thread_links_company] ON [digital_thread].[thread_links]
(
	[company_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[digital_thread].[thread_links]') AND name = N'IDX_thread_links_source_target')
CREATE NONCLUSTERED INDEX [IDX_thread_links_source_target] ON [digital_thread].[thread_links]
(
	[source_entity_type] ASC,
	[source_entity_id] ASC,
	[target_entity_type] ASC,
	[target_entity_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[digital_thread].[thread_links]') AND name = N'IDX_thread_links_type_strength')
CREATE NONCLUSTERED INDEX [IDX_thread_links_type_strength] ON [digital_thread].[thread_links]
(
	[link_type] ASC,
	[link_strength] DESC
)
WHERE ([is_active]=(1) AND [is_critical]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[digital_thread].[DF__thread_li__link___4E81B78F]') AND type = 'D')
BEGIN
ALTER TABLE [digital_thread].[thread_links] ADD  DEFAULT ((1.0)) FOR [link_strength]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[digital_thread].[DF__thread_li__is_bi__4F75DBC8]') AND type = 'D')
BEGIN
ALTER TABLE [digital_thread].[thread_links] ADD  DEFAULT ((0)) FOR [is_bidirectional]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[digital_thread].[DF__thread_li__creat__506A0001]') AND type = 'D')
BEGIN
ALTER TABLE [digital_thread].[thread_links] ADD  DEFAULT (getutcdate()) FOR [created_date]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[digital_thread].[DF__thread_li__execu__515E243A]') AND type = 'D')
BEGIN
ALTER TABLE [digital_thread].[thread_links] ADD  DEFAULT ((0)) FOR [execution_count]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[digital_thread].[DF__thread_li__is_ac__52524873]') AND type = 'D')
BEGIN
ALTER TABLE [digital_thread].[thread_links] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[digital_thread].[DF__thread_li__is_cr__53466CAC]') AND type = 'D')
BEGIN
ALTER TABLE [digital_thread].[thread_links] ADD  DEFAULT ((0)) FOR [is_critical]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[digital_thread].[FK_threadlinks_company]') AND parent_object_id = OBJECT_ID(N'[digital_thread].[thread_links]'))
ALTER TABLE [digital_thread].[thread_links]  WITH CHECK ADD  CONSTRAINT [FK_threadlinks_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[digital_thread].[FK_threadlinks_company]') AND parent_object_id = OBJECT_ID(N'[digital_thread].[thread_links]'))
ALTER TABLE [digital_thread].[thread_links] CHECK CONSTRAINT [FK_threadlinks_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[digital_thread].[CK_link_strength]') AND parent_object_id = OBJECT_ID(N'[digital_thread].[thread_links]'))
ALTER TABLE [digital_thread].[thread_links]  WITH CHECK ADD  CONSTRAINT [CK_link_strength] CHECK  (([link_strength]>=(0.0) AND [link_strength]<=(1.0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[digital_thread].[CK_link_strength]') AND parent_object_id = OBJECT_ID(N'[digital_thread].[thread_links]'))
ALTER TABLE [digital_thread].[thread_links] CHECK CONSTRAINT [CK_link_strength]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[digital_thread].[CK_link_type]') AND parent_object_id = OBJECT_ID(N'[digital_thread].[thread_links]'))
ALTER TABLE [digital_thread].[thread_links]  WITH CHECK ADD  CONSTRAINT [CK_link_type] CHECK  (([link_type]='CONTAINS' OR [link_type]='MONITORS' OR [link_type]='DEPENDS_ON' OR [link_type]='FEEDS' OR [link_type]='REQUIRES' OR [link_type]='PRODUCES'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[digital_thread].[CK_link_type]') AND parent_object_id = OBJECT_ID(N'[digital_thread].[thread_links]'))
ALTER TABLE [digital_thread].[thread_links] CHECK CONSTRAINT [CK_link_type]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[digital_thread].[CK_thread_links_execution_count_nonneg]') AND parent_object_id = OBJECT_ID(N'[digital_thread].[thread_links]'))
ALTER TABLE [digital_thread].[thread_links]  WITH CHECK ADD  CONSTRAINT [CK_thread_links_execution_count_nonneg] CHECK  (([execution_count] IS NULL OR [execution_count]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[digital_thread].[CK_thread_links_execution_count_nonneg]') AND parent_object_id = OBJECT_ID(N'[digital_thread].[thread_links]'))
ALTER TABLE [digital_thread].[thread_links] CHECK CONSTRAINT [CK_thread_links_execution_count_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[digital_thread].[trg_audit_digital_thread_thread_links]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [digital_thread].[trg_audit_digital_thread_thread_links] ON [digital_thread].[thread_links]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''digital_thread.thread_links'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [digital_thread].[thread_links] ENABLE TRIGGER [trg_audit_digital_thread_thread_links]
GO

-- ##### VISTAS (1) — IF NOT EXISTS #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[digital_thread].[v_thread_graph]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW digital_thread.v_thread_graph
AS
SELECT
    link_type,
    source_entity_type + '': '' + source_entity_name AS source_entity,
    target_entity_type + '': '' + target_entity_name AS target_entity,
    COUNT(*) AS link_count,
    AVG(link_strength) AS avg_strength,
    SUM(CASE WHEN is_critical = 1 THEN 1 ELSE 0 END) AS critical_links
FROM digital_thread.thread_links
WHERE is_active = 1
GROUP BY link_type, source_entity_type, source_entity_name, target_entity_type, target_entity_name
' 
GO

-- ##### FUNCIONES (0) — IF NOT EXISTS #####
GO

-- ##### PROCEDIMIENTOS (3) — CREATE OR ALTER #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE OR ALTER PROCEDURE digital_thread.sp_create_thread_link
    @company_id UNIQUEIDENTIFIER,
    @source_entity_type NVARCHAR(50),
    @source_entity_id NVARCHAR(100),
    @source_entity_name NVARCHAR(255),
    @target_entity_type NVARCHAR(50),
    @target_entity_id NVARCHAR(100),
    @target_entity_name NVARCHAR(255),
    @link_type NVARCHAR(50),
    @link_strength DECIMAL(4,2) = 1.0,
    @is_critical BIT = 0,
    @link_id INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON
    BEGIN TRY
        -- Validate link type
        IF @link_type NOT IN ('PRODUCES', 'REQUIRES', 'FEEDS', 'DEPENDS_ON', 'MONITORS', 'CONTAINS')
            RAISERROR('Invalid link_type', 16, 1)

        -- Check for duplicate
        IF EXISTS (SELECT 1 FROM digital_thread.thread_links
                   WHERE company_id = @company_id
                   AND source_entity_id = @source_entity_id
                   AND target_entity_id = @target_entity_id
                   AND link_type = @link_type
                   AND is_active = 1)
            RAISERROR('Link already exists', 16, 1)

        -- Insert link
        INSERT INTO digital_thread.thread_links
        (company_id, source_entity_type, source_entity_id, source_entity_name,
         target_entity_type, target_entity_id, target_entity_name,
         link_type, link_strength, is_critical, created_by)
        VALUES
        (@company_id, @source_entity_type, @source_entity_id, @source_entity_name,
         @target_entity_type, @target_entity_id, @target_entity_name,
         @link_type, @link_strength, @is_critical, SYSTEM_USER)

        SET @link_id = SCOPE_IDENTITY()

    END TRY
    BEGIN CATCH
        DECLARE @ErrorMsg NVARCHAR(4000) = ERROR_MESSAGE()
        RAISERROR(@ErrorMsg, 16, 1)
    END CATCH
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE OR ALTER PROCEDURE digital_thread.sp_get_thread_graph
    @company_id UNIQUEIDENTIFIER,
    @link_type NVARCHAR(50) = NULL
AS
BEGIN
    SET NOCOUNT ON
    BEGIN TRY
        SELECT
            link_id,
            source_entity_type,
            source_entity_id,
            source_entity_name,
            target_entity_type,
            target_entity_id,
            target_entity_name,
            link_type,
            link_strength,
            is_critical,
            execution_count,
            last_executed
        FROM digital_thread.thread_links
        WHERE company_id = @company_id
        AND is_active = 1
        AND (@link_type IS NULL OR link_type = @link_type)
        ORDER BY link_strength DESC, execution_count DESC

    END TRY
    BEGIN CATCH
        DECLARE @ErrorMsg NVARCHAR(4000) = ERROR_MESSAGE()
        RAISERROR(@ErrorMsg, 16, 1)
    END CATCH
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE OR ALTER PROCEDURE digital_thread.sp_record_shift_handover
    @company_id UNIQUEIDENTIFIER,
    @handover_date DATE,
    @from_shift NVARCHAR(50),
    @to_shift NVARCHAR(50),
    @area_name NVARCHAR(100),
    @machines_running INT,
    @machines_down INT,
    @open_incidents INT,
    @production_summary NVARCHAR(MAX) = NULL,
    @issues_notes NVARCHAR(MAX) = NULL,
    @handover_id INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON
    BEGIN TRY
        INSERT INTO digital_thread.shift_handovers
        (company_id, handover_date, from_shift, to_shift, area_name,
         machines_running, machines_down, open_incidents, production_summary, issues_notes, created_by)
        VALUES
        (@company_id, @handover_date, @from_shift, @to_shift, @area_name,
         @machines_running, @machines_down, @open_incidents, @production_summary, @issues_notes, SYSTEM_USER)

        SET @handover_id = SCOPE_IDENTITY()

    END TRY
    BEGIN CATCH
        DECLARE @ErrorMsg NVARCHAR(4000) = ERROR_MESSAGE()
        RAISERROR(@ErrorMsg, 16, 1)
    END CATCH
END

GO

-- ##### POLITICAS RLS (IF NOT EXISTS + EXEC) #####
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_digital_thread_machine_capabilities')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_digital_thread_machine_capabilities] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [digital_thread].[machine_capabilities]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_digital_thread_performance_baselines')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_digital_thread_performance_baselines] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [digital_thread].[performance_baselines]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_digital_thread_process_parameters')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_digital_thread_process_parameters] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [digital_thread].[process_parameters]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_digital_thread_shift_handovers')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_digital_thread_shift_handovers] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [digital_thread].[shift_handovers]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_digital_thread_thread_links')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_digital_thread_thread_links] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [digital_thread].[thread_links]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
