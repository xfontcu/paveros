/* ============================================================================
   MODULO: oee  —  archivo canonico (enjambre mitocondrial: 1 .sql por modulo)
   Generado FIELMENTE desde [PaverBD_STAGING] (la BD es la fuente de verdad) via SMO + RLS.
   Idempotente: tablas/vistas/funcs/triggers IF NOT EXISTS; procs CREATE OR ALTER;
   RLS IF NOT EXISTS + EXEC. APLICAR: sqlcmd -S localhost -E -d [PaverBD_STAGING] -I -f 65001 -b -i <archivo>
   Tras re-aplicar: re-baselinear dome_sentry de los procs cambiados.
   Inventario: 4 tablas, 2 vistas, 0 funcs, 1 procs, 4 RLS.
   Dependencias cruzadas (otros modulos) NO se crean aqui. Histórico = migration_history.
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO
-- ##### TABLAS (4) — IF NOT EXISTS + DRI/indices/triggers #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[oee].[downtime_events]') AND type in (N'U'))
BEGIN
CREATE TABLE [oee].[downtime_events](
	[event_id] [int] IDENTITY(1,1) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[machine_id] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[area_name] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[shift_name] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[event_start] [datetime2](7) NOT NULL,
	[event_end] [datetime2](7) NULL,
	[duration_minutes] [int] NULL,
	[downtime_category] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[downtime_reason] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NULL,
	[root_cause_description] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[severity_level] [int] NULL,
	[is_scheduled] [bit] NULL,
	[estimated_loss_units] [int] NULL,
	[resolution_notes] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[resolved_date] [datetime2](7) NULL,
	[resolved_by] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[needs_action] [bit] NULL,
	[created_by] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[created_date] [datetime2](7) NOT NULL,
	[modified_date] [datetime2](7) NULL,
	[modified_by] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
PRIMARY KEY CLUSTERED 
(
	[event_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[oee].[downtime_events]') AND name = N'IDX_downtime_category_severity')
CREATE NONCLUSTERED INDEX [IDX_downtime_category_severity] ON [oee].[downtime_events]
(
	[downtime_category] ASC,
	[severity_level] DESC,
	[event_start] DESC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[oee].[downtime_events]') AND name = N'IDX_downtime_events_machine_date')
CREATE NONCLUSTERED INDEX [IDX_downtime_events_machine_date] ON [oee].[downtime_events]
(
	[machine_id] ASC,
	[event_start] DESC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[oee].[downtime_events]') AND name = N'IX_downtime_events_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_downtime_events_company_id_fk] ON [oee].[downtime_events]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[oee].[DF__downtime___compa__07BA34EB]') AND type = 'D')
BEGIN
ALTER TABLE [oee].[downtime_events] ADD  DEFAULT (newid()) FOR [company_id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[oee].[DF__downtime___sever__08AE5924]') AND type = 'D')
BEGIN
ALTER TABLE [oee].[downtime_events] ADD  DEFAULT ((1)) FOR [severity_level]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[oee].[DF__downtime___is_sc__09A27D5D]') AND type = 'D')
BEGIN
ALTER TABLE [oee].[downtime_events] ADD  DEFAULT ((0)) FOR [is_scheduled]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[oee].[DF__downtime___is_ac__0A96A196]') AND type = 'D')
BEGIN
ALTER TABLE [oee].[downtime_events] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[oee].[DF__downtime___needs__0B8AC5CF]') AND type = 'D')
BEGIN
ALTER TABLE [oee].[downtime_events] ADD  DEFAULT ((0)) FOR [needs_action]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[oee].[DF__downtime___creat__0C7EEA08]') AND type = 'D')
BEGIN
ALTER TABLE [oee].[downtime_events] ADD  DEFAULT (getutcdate()) FOR [created_date]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[oee].[FK_downtime_company]') AND parent_object_id = OBJECT_ID(N'[oee].[downtime_events]'))
ALTER TABLE [oee].[downtime_events]  WITH CHECK ADD  CONSTRAINT [FK_downtime_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[oee].[FK_downtime_company]') AND parent_object_id = OBJECT_ID(N'[oee].[downtime_events]'))
ALTER TABLE [oee].[downtime_events] CHECK CONSTRAINT [FK_downtime_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[oee].[CK_downtime_cat]') AND parent_object_id = OBJECT_ID(N'[oee].[downtime_events]'))
ALTER TABLE [oee].[downtime_events]  WITH CHECK ADD  CONSTRAINT [CK_downtime_cat] CHECK  (([downtime_category]='OTHER' OR [downtime_category]='MATERIAL' OR [downtime_category]='HUMAN' OR [downtime_category]='SOFTWARE' OR [downtime_category]='ELECTRICAL' OR [downtime_category]='MECHANICAL'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[oee].[CK_downtime_cat]') AND parent_object_id = OBJECT_ID(N'[oee].[downtime_events]'))
ALTER TABLE [oee].[downtime_events] CHECK CONSTRAINT [CK_downtime_cat]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[oee].[CK_downtime_events_duration_minutes_nonneg]') AND parent_object_id = OBJECT_ID(N'[oee].[downtime_events]'))
ALTER TABLE [oee].[downtime_events]  WITH CHECK ADD  CONSTRAINT [CK_downtime_events_duration_minutes_nonneg] CHECK  (([duration_minutes] IS NULL OR [duration_minutes]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[oee].[CK_downtime_events_duration_minutes_nonneg]') AND parent_object_id = OBJECT_ID(N'[oee].[downtime_events]'))
ALTER TABLE [oee].[downtime_events] CHECK CONSTRAINT [CK_downtime_events_duration_minutes_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[oee].[CK_severity]') AND parent_object_id = OBJECT_ID(N'[oee].[downtime_events]'))
ALTER TABLE [oee].[downtime_events]  WITH CHECK ADD  CONSTRAINT [CK_severity] CHECK  (([severity_level]>=(1) AND [severity_level]<=(5)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[oee].[CK_severity]') AND parent_object_id = OBJECT_ID(N'[oee].[downtime_events]'))
ALTER TABLE [oee].[downtime_events] CHECK CONSTRAINT [CK_severity]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[oee].[TR_update_oee_on_downtime]'))
EXEC dbo.sp_executesql @statement = N'
CREATE TRIGGER [oee].[TR_update_oee_on_downtime]
    ON [oee].[downtime_events]
    AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON

    -- Mark affected OEE metrics for recalculation
    UPDATE oee.oee_metrics
    SET needs_review = 1
    WHERE machine_id IN (SELECT DISTINCT machine_id FROM inserted)
    AND CAST(created_date AS DATE) = CAST(GETUTCDATE() AS DATE)
    AND is_complete = 1

END
' 
GO
ALTER TABLE [oee].[downtime_events] ENABLE TRIGGER [TR_update_oee_on_downtime]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[oee].[trg_audit_oee_downtime_events]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [oee].[trg_audit_oee_downtime_events] ON [oee].[downtime_events]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''oee.downtime_events'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [oee].[downtime_events] ENABLE TRIGGER [trg_audit_oee_downtime_events]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[oee].[oee_metrics]') AND type in (N'U'))
BEGIN
CREATE TABLE [oee].[oee_metrics](
	[metric_id] [int] IDENTITY(1,1) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[machine_id] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[product_id] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[metric_date] [date] NOT NULL,
	[metric_hour] [int] NULL,
	[shift_name] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[period_type] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[planned_operating_minutes] [int] NULL,
	[planned_output_units] [int] NULL,
	[actual_operating_minutes] [int] NULL,
	[downtime_minutes] [int] NULL,
	[actual_output_units] [int] NULL,
	[good_output_units] [int] NULL,
	[scrap_units] [int] NULL,
	[availability_percent] [decimal](5, 2) NULL,
	[performance_percent] [decimal](5, 2) NULL,
	[quality_percent] [decimal](5, 2) NULL,
	[oee_percent] [decimal](5, 2) NULL,
	[is_complete] [bit] NULL,
	[needs_review] [bit] NULL,
	[created_date] [datetime2](7) NOT NULL,
	[modified_date] [datetime2](7) NULL,
	[calculated_by] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
PRIMARY KEY CLUSTERED 
(
	[metric_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[oee].[oee_metrics]') AND name = N'IDX_oee_metrics_machine_date')
CREATE NONCLUSTERED INDEX [IDX_oee_metrics_machine_date] ON [oee].[oee_metrics]
(
	[company_id] ASC,
	[machine_id] ASC,
	[metric_date] DESC
)
WHERE ([is_complete]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[oee].[oee_metrics]') AND name = N'IDX_oee_metrics_period')
CREATE NONCLUSTERED INDEX [IDX_oee_metrics_period] ON [oee].[oee_metrics]
(
	[machine_id] ASC,
	[period_type] ASC,
	[metric_date] DESC,
	[metric_hour] ASC
)
INCLUDE([oee_percent],[availability_percent],[performance_percent],[quality_percent]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[oee].[DF__oee_metri__compa__7D3CA678]') AND type = 'D')
BEGIN
ALTER TABLE [oee].[oee_metrics] ADD  DEFAULT (newid()) FOR [company_id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[oee].[DF__oee_metri__downt__7E30CAB1]') AND type = 'D')
BEGIN
ALTER TABLE [oee].[oee_metrics] ADD  DEFAULT ((0)) FOR [downtime_minutes]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[oee].[DF__oee_metri__scrap__7F24EEEA]') AND type = 'D')
BEGIN
ALTER TABLE [oee].[oee_metrics] ADD  DEFAULT ((0)) FOR [scrap_units]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[oee].[DF__oee_metri__is_co__00191323]') AND type = 'D')
BEGIN
ALTER TABLE [oee].[oee_metrics] ADD  DEFAULT ((0)) FOR [is_complete]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[oee].[DF__oee_metri__needs__010D375C]') AND type = 'D')
BEGIN
ALTER TABLE [oee].[oee_metrics] ADD  DEFAULT ((0)) FOR [needs_review]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[oee].[DF__oee_metri__creat__02015B95]') AND type = 'D')
BEGIN
ALTER TABLE [oee].[oee_metrics] ADD  DEFAULT (getutcdate()) FOR [created_date]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[oee].[FK_oee_company]') AND parent_object_id = OBJECT_ID(N'[oee].[oee_metrics]'))
ALTER TABLE [oee].[oee_metrics]  WITH CHECK ADD  CONSTRAINT [FK_oee_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[oee].[FK_oee_company]') AND parent_object_id = OBJECT_ID(N'[oee].[oee_metrics]'))
ALTER TABLE [oee].[oee_metrics] CHECK CONSTRAINT [FK_oee_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[oee].[CK_oee_metrics_actual_operating_minutes_nonneg]') AND parent_object_id = OBJECT_ID(N'[oee].[oee_metrics]'))
ALTER TABLE [oee].[oee_metrics]  WITH CHECK ADD  CONSTRAINT [CK_oee_metrics_actual_operating_minutes_nonneg] CHECK  (([actual_operating_minutes] IS NULL OR [actual_operating_minutes]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[oee].[CK_oee_metrics_actual_operating_minutes_nonneg]') AND parent_object_id = OBJECT_ID(N'[oee].[oee_metrics]'))
ALTER TABLE [oee].[oee_metrics] CHECK CONSTRAINT [CK_oee_metrics_actual_operating_minutes_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[oee].[CK_oee_metrics_downtime_minutes_nonneg]') AND parent_object_id = OBJECT_ID(N'[oee].[oee_metrics]'))
ALTER TABLE [oee].[oee_metrics]  WITH CHECK ADD  CONSTRAINT [CK_oee_metrics_downtime_minutes_nonneg] CHECK  (([downtime_minutes] IS NULL OR [downtime_minutes]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[oee].[CK_oee_metrics_downtime_minutes_nonneg]') AND parent_object_id = OBJECT_ID(N'[oee].[oee_metrics]'))
ALTER TABLE [oee].[oee_metrics] CHECK CONSTRAINT [CK_oee_metrics_downtime_minutes_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[oee].[CK_oee_metrics_planned_operating_minutes_nonneg]') AND parent_object_id = OBJECT_ID(N'[oee].[oee_metrics]'))
ALTER TABLE [oee].[oee_metrics]  WITH CHECK ADD  CONSTRAINT [CK_oee_metrics_planned_operating_minutes_nonneg] CHECK  (([planned_operating_minutes] IS NULL OR [planned_operating_minutes]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[oee].[CK_oee_metrics_planned_operating_minutes_nonneg]') AND parent_object_id = OBJECT_ID(N'[oee].[oee_metrics]'))
ALTER TABLE [oee].[oee_metrics] CHECK CONSTRAINT [CK_oee_metrics_planned_operating_minutes_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[oee].[CK_percentages]') AND parent_object_id = OBJECT_ID(N'[oee].[oee_metrics]'))
ALTER TABLE [oee].[oee_metrics]  WITH CHECK ADD  CONSTRAINT [CK_percentages] CHECK  (([availability_percent]>=(0) AND [availability_percent]<=(100) AND [performance_percent]>=(0) AND [performance_percent]<=(100) AND [quality_percent]>=(0) AND [quality_percent]<=(100) AND [oee_percent]>=(0) AND [oee_percent]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[oee].[CK_percentages]') AND parent_object_id = OBJECT_ID(N'[oee].[oee_metrics]'))
ALTER TABLE [oee].[oee_metrics] CHECK CONSTRAINT [CK_percentages]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[oee].[CK_period_type]') AND parent_object_id = OBJECT_ID(N'[oee].[oee_metrics]'))
ALTER TABLE [oee].[oee_metrics]  WITH CHECK ADD  CONSTRAINT [CK_period_type] CHECK  (([period_type]='SHIFT' OR [period_type]='DAILY' OR [period_type]='HOURLY'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[oee].[CK_period_type]') AND parent_object_id = OBJECT_ID(N'[oee].[oee_metrics]'))
ALTER TABLE [oee].[oee_metrics] CHECK CONSTRAINT [CK_period_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[oee].[trg_audit_oee_oee_metrics]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [oee].[trg_audit_oee_oee_metrics] ON [oee].[oee_metrics]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''oee.oee_metrics'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [oee].[oee_metrics] ENABLE TRIGGER [trg_audit_oee_oee_metrics]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[oee].[performance_issues]') AND type in (N'U'))
BEGIN
CREATE TABLE [oee].[performance_issues](
	[issue_id] [int] IDENTITY(1,1) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[machine_id] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[product_id] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[issue_date] [date] NOT NULL,
	[issue_time] [datetime2](7) NULL,
	[duration_minutes] [int] NULL,
	[expected_cycle_time_sec] [decimal](8, 2) NULL,
	[actual_cycle_time_sec] [decimal](8, 2) NULL,
	[speed_loss_percent] [decimal](5, 2) NULL,
	[issue_type] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[issue_severity] [int] NULL,
	[suspected_cause] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NULL,
	[corrective_action] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[resolved] [bit] NULL,
	[resolved_date] [datetime2](7) NULL,
	[resolved_by] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[created_by] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[created_date] [datetime2](7) NOT NULL,
	[modified_date] [datetime2](7) NULL,
PRIMARY KEY CLUSTERED 
(
	[issue_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[oee].[performance_issues]') AND name = N'IDX_performance_issues_resolved')
CREATE NONCLUSTERED INDEX [IDX_performance_issues_resolved] ON [oee].[performance_issues]
(
	[machine_id] ASC,
	[resolved] ASC,
	[issue_date] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[oee].[performance_issues]') AND name = N'IX_performance_issues_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_performance_issues_company_id_fk] ON [oee].[performance_issues]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[oee].[DF__performan__compa__1237C35E]') AND type = 'D')
BEGIN
ALTER TABLE [oee].[performance_issues] ADD  DEFAULT (newid()) FOR [company_id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[oee].[DF__performan__issue__132BE797]') AND type = 'D')
BEGIN
ALTER TABLE [oee].[performance_issues] ADD  DEFAULT ((1)) FOR [issue_severity]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[oee].[DF__performan__resol__14200BD0]') AND type = 'D')
BEGIN
ALTER TABLE [oee].[performance_issues] ADD  DEFAULT ((0)) FOR [resolved]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[oee].[DF__performan__creat__15143009]') AND type = 'D')
BEGIN
ALTER TABLE [oee].[performance_issues] ADD  DEFAULT (getutcdate()) FOR [created_date]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[oee].[FK_perfissue_company]') AND parent_object_id = OBJECT_ID(N'[oee].[performance_issues]'))
ALTER TABLE [oee].[performance_issues]  WITH CHECK ADD  CONSTRAINT [FK_perfissue_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[oee].[FK_perfissue_company]') AND parent_object_id = OBJECT_ID(N'[oee].[performance_issues]'))
ALTER TABLE [oee].[performance_issues] CHECK CONSTRAINT [FK_perfissue_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[oee].[CK_performance_issues_duration_minutes_nonneg]') AND parent_object_id = OBJECT_ID(N'[oee].[performance_issues]'))
ALTER TABLE [oee].[performance_issues]  WITH CHECK ADD  CONSTRAINT [CK_performance_issues_duration_minutes_nonneg] CHECK  (([duration_minutes] IS NULL OR [duration_minutes]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[oee].[CK_performance_issues_duration_minutes_nonneg]') AND parent_object_id = OBJECT_ID(N'[oee].[performance_issues]'))
ALTER TABLE [oee].[performance_issues] CHECK CONSTRAINT [CK_performance_issues_duration_minutes_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[oee].[CK_speed_loss]') AND parent_object_id = OBJECT_ID(N'[oee].[performance_issues]'))
ALTER TABLE [oee].[performance_issues]  WITH CHECK ADD  CONSTRAINT [CK_speed_loss] CHECK  (([speed_loss_percent]>=(-100) AND [speed_loss_percent]<=(1000)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[oee].[CK_speed_loss]') AND parent_object_id = OBJECT_ID(N'[oee].[performance_issues]'))
ALTER TABLE [oee].[performance_issues] CHECK CONSTRAINT [CK_speed_loss]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[oee].[trg_audit_oee_performance_issues]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [oee].[trg_audit_oee_performance_issues] ON [oee].[performance_issues]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''oee.performance_issues'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [oee].[performance_issues] ENABLE TRIGGER [trg_audit_oee_performance_issues]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[oee].[quality_issues]') AND type in (N'U'))
BEGIN
CREATE TABLE [oee].[quality_issues](
	[quality_issue_id] [int] IDENTITY(1,1) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[machine_id] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[product_id] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[issue_date] [date] NOT NULL,
	[detected_time] [datetime2](7) NULL,
	[defect_type] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[defect_description] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[units_affected] [int] NULL,
	[units_reworked] [int] NULL,
	[units_scrapped] [int] NULL,
	[severity_level] [int] NULL,
	[customer_impact] [bit] NULL,
	[root_cause] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NULL,
	[corrective_action] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[resolved] [bit] NULL,
	[resolved_date] [datetime2](7) NULL,
	[resolved_by] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[created_by] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[created_date] [datetime2](7) NOT NULL,
	[modified_date] [datetime2](7) NULL,
	[modified_by] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[batch_id] [uniqueidentifier] NULL,
PRIMARY KEY CLUSTERED 
(
	[quality_issue_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[oee].[quality_issues]') AND name = N'IDX_quality_issues_severity')
CREATE NONCLUSTERED INDEX [IDX_quality_issues_severity] ON [oee].[quality_issues]
(
	[machine_id] ASC,
	[severity_level] DESC,
	[issue_date] DESC
)
WHERE ([resolved]=(0))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[oee].[quality_issues]') AND name = N'IX_quality_issues_batch_id_fk')
CREATE NONCLUSTERED INDEX [IX_quality_issues_batch_id_fk] ON [oee].[quality_issues]
(
	[batch_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[oee].[quality_issues]') AND name = N'IX_quality_issues_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_quality_issues_company_id_fk] ON [oee].[quality_issues]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[oee].[DF__quality_i__compa__19D8E526]') AND type = 'D')
BEGIN
ALTER TABLE [oee].[quality_issues] ADD  DEFAULT (newid()) FOR [company_id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[oee].[DF__quality_i__units__1ACD095F]') AND type = 'D')
BEGIN
ALTER TABLE [oee].[quality_issues] ADD  DEFAULT ((1)) FOR [units_affected]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[oee].[DF__quality_i__units__1BC12D98]') AND type = 'D')
BEGIN
ALTER TABLE [oee].[quality_issues] ADD  DEFAULT ((0)) FOR [units_reworked]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[oee].[DF__quality_i__units__1CB551D1]') AND type = 'D')
BEGIN
ALTER TABLE [oee].[quality_issues] ADD  DEFAULT ((0)) FOR [units_scrapped]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[oee].[DF__quality_i__sever__1DA9760A]') AND type = 'D')
BEGIN
ALTER TABLE [oee].[quality_issues] ADD  DEFAULT ((1)) FOR [severity_level]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[oee].[DF__quality_i__custo__1E9D9A43]') AND type = 'D')
BEGIN
ALTER TABLE [oee].[quality_issues] ADD  DEFAULT ((0)) FOR [customer_impact]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[oee].[DF__quality_i__resol__1F91BE7C]') AND type = 'D')
BEGIN
ALTER TABLE [oee].[quality_issues] ADD  DEFAULT ((0)) FOR [resolved]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[oee].[DF__quality_i__creat__2085E2B5]') AND type = 'D')
BEGIN
ALTER TABLE [oee].[quality_issues] ADD  DEFAULT (getutcdate()) FOR [created_date]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[oee].[FK_quality_issues_batch_id]') AND parent_object_id = OBJECT_ID(N'[oee].[quality_issues]'))
ALTER TABLE [oee].[quality_issues]  WITH CHECK ADD  CONSTRAINT [FK_quality_issues_batch_id] FOREIGN KEY([batch_id])
REFERENCES [engineering].[raw_material_lots] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[oee].[FK_quality_issues_batch_id]') AND parent_object_id = OBJECT_ID(N'[oee].[quality_issues]'))
ALTER TABLE [oee].[quality_issues] CHECK CONSTRAINT [FK_quality_issues_batch_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[oee].[FK_qualityissue_company]') AND parent_object_id = OBJECT_ID(N'[oee].[quality_issues]'))
ALTER TABLE [oee].[quality_issues]  WITH CHECK ADD  CONSTRAINT [FK_qualityissue_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[oee].[FK_qualityissue_company]') AND parent_object_id = OBJECT_ID(N'[oee].[quality_issues]'))
ALTER TABLE [oee].[quality_issues] CHECK CONSTRAINT [FK_qualityissue_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[oee].[CK_quality_severity]') AND parent_object_id = OBJECT_ID(N'[oee].[quality_issues]'))
ALTER TABLE [oee].[quality_issues]  WITH CHECK ADD  CONSTRAINT [CK_quality_severity] CHECK  (([severity_level]>=(1) AND [severity_level]<=(5)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[oee].[CK_quality_severity]') AND parent_object_id = OBJECT_ID(N'[oee].[quality_issues]'))
ALTER TABLE [oee].[quality_issues] CHECK CONSTRAINT [CK_quality_severity]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[oee].[trg_audit_oee_quality_issues]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [oee].[trg_audit_oee_quality_issues] ON [oee].[quality_issues]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''oee.quality_issues'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [oee].[quality_issues] ENABLE TRIGGER [trg_audit_oee_quality_issues]
GO

-- ##### VISTAS (2) — IF NOT EXISTS #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[oee].[v_downtime_analysis]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW oee.v_downtime_analysis
AS
SELECT
    downtime_category,
    COUNT(*) AS event_count,
    SUM(duration_minutes) AS total_downtime_minutes,
    AVG(duration_minutes) AS avg_downtime_minutes,
    SUM(estimated_loss_units) AS total_loss_units,
    AVG(severity_level) AS avg_severity
FROM oee.downtime_events
WHERE is_active = 1 AND YEAR(event_start) = YEAR(GETDATE())
GROUP BY downtime_category
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[oee].[v_oee_summary]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW oee.v_oee_summary
AS
SELECT
    company_id,
    machine_id,
    metric_date,
    period_type,
    AVG(oee_percent) AS avg_oee,
    MIN(oee_percent) AS min_oee,
    MAX(oee_percent) AS max_oee,
    AVG(availability_percent) AS avg_availability,
    AVG(performance_percent) AS avg_performance,
    AVG(quality_percent) AS avg_quality,
    COUNT(*) AS period_count
FROM oee.oee_metrics
WHERE is_complete = 1
GROUP BY company_id, machine_id, metric_date, period_type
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

CREATE OR ALTER PROCEDURE oee.sp_calculate_oee
    @company_id UNIQUEIDENTIFIER,
    @machine_id NVARCHAR(100),
    @metric_date DATE,
    @period_type NVARCHAR(20) = 'DAILY',
    @metric_hour INT = NULL,
    @planned_operating_minutes INT = NULL,
    @actual_operating_minutes INT = NULL,
    @planned_output_units INT = NULL,
    @actual_output_units INT = NULL,
    @good_output_units INT = NULL,
    @metric_id INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON
    BEGIN TRY
        DECLARE @availability_pct DECIMAL(5,2)
        DECLARE @performance_pct DECIMAL(5,2)
        DECLARE @quality_pct DECIMAL(5,2)
        DECLARE @oee_pct DECIMAL(5,2)

        -- Calculate availability
        SET @availability_pct = CASE
            WHEN @planned_operating_minutes > 0
            THEN CAST((@actual_operating_minutes * 100.0) / @planned_operating_minutes AS DECIMAL(5,2))
            ELSE 0
        END

        -- Calculate performance
        SET @performance_pct = CASE
            WHEN @actual_operating_minutes > 0 AND @planned_output_units > 0
            THEN CAST(((@actual_output_units * 100.0) / @planned_output_units) AS DECIMAL(5,2))
            ELSE 0
        END

        -- Calculate quality
        SET @quality_pct = CASE
            WHEN @actual_output_units > 0
            THEN CAST((@good_output_units * 100.0) / @actual_output_units AS DECIMAL(5,2))
            ELSE 0
        END

        -- Calculate OEE
        SET @oee_pct = CAST((@availability_pct * @performance_pct * @quality_pct) / 10000.0 AS DECIMAL(5,2))

        -- Insert metrics
        INSERT INTO oee.oee_metrics
        (company_id, machine_id, metric_date, metric_hour, period_type,
         planned_operating_minutes, planned_output_units,
         actual_operating_minutes, actual_output_units, good_output_units,
         availability_percent, performance_percent, quality_percent, oee_percent,
         is_complete, calculated_by)
        VALUES
        (@company_id, @machine_id, @metric_date, @metric_hour, @period_type,
         @planned_operating_minutes, @planned_output_units,
         @actual_operating_minutes, @actual_output_units, @good_output_units,
         @availability_pct, @performance_pct, @quality_pct, @oee_pct,
         1, SYSTEM_USER)

        SET @metric_id = SCOPE_IDENTITY()

    END TRY
    BEGIN CATCH
        DECLARE @ErrorMsg NVARCHAR(4000) = ERROR_MESSAGE()
        RAISERROR(@ErrorMsg, 16, 1)
    END CATCH
END

GO

-- ##### POLITICAS RLS (IF NOT EXISTS + EXEC) #####
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_oee_downtime_events')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_oee_downtime_events] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [oee].[downtime_events]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_oee_oee_metrics')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_oee_oee_metrics] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [oee].[oee_metrics]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_oee_performance_issues')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_oee_performance_issues] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [oee].[performance_issues]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_oee_quality_issues')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_oee_quality_issues] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [oee].[quality_issues]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
