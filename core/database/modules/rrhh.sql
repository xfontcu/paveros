/* ============================================================================
   MODULO: rrhh  —  archivo canonico (enjambre mitocondrial: 1 .sql por modulo)
   Generado FIELMENTE desde [PaverBD_STAGING] (la BD es la fuente de verdad) via SMO + RLS.
   Idempotente: tablas/vistas/funcs/triggers IF NOT EXISTS; procs CREATE OR ALTER;
   RLS IF NOT EXISTS + EXEC. APLICAR: sqlcmd -S localhost -E -d [PaverBD_STAGING] -I -f 65001 -b -i <archivo>
   Tras re-aplicar: re-baselinear dome_sentry de los procs cambiados.
   Inventario: 43 tablas, 18 vistas, 2 funcs, 5 procs, 43 RLS.
   Dependencias cruzadas (otros modulos) NO se crean aqui. Histórico = migration_history.
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO
-- ##### TABLAS (43) — IF NOT EXISTS + DRI/indices/triggers #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[billetera_pgo]') AND type in (N'U'))
BEGIN
CREATE TABLE [rrhh].[billetera_pgo](
	[id] [uniqueidentifier] NOT NULL,
	[staff_id] [uniqueidentifier] NOT NULL,
	[tokens] [int] NOT NULL,
	[concept] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[origin_table] [nvarchar](128) COLLATE Modern_Spanish_CI_AS NULL,
	[origin_id] [uniqueidentifier] NULL,
	[awarded_at] [datetime2](7) NOT NULL,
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
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[billetera_pgo]') AND name = N'IX_rrhh_billetera_pgo_staff_id_fk')
CREATE NONCLUSTERED INDEX [IX_rrhh_billetera_pgo_staff_id_fk] ON [rrhh].[billetera_pgo]
(
	[staff_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__billetera_pg__id__26755CE3]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[billetera_pgo] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__billetera__token__2769811C]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[billetera_pgo] ADD  DEFAULT ((0)) FOR [tokens]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__billetera__award__285DA555]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[billetera_pgo] ADD  DEFAULT (sysutcdatetime()) FOR [awarded_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF_billetera_pgo_is_demo_data_session]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[billetera_pgo] ADD  CONSTRAINT [DF_billetera_pgo_is_demo_data_session]  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_billetera_pgo_staff]') AND parent_object_id = OBJECT_ID(N'[rrhh].[billetera_pgo]'))
ALTER TABLE [rrhh].[billetera_pgo]  WITH CHECK ADD  CONSTRAINT [FK_billetera_pgo_staff] FOREIGN KEY([staff_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_billetera_pgo_staff]') AND parent_object_id = OBJECT_ID(N'[rrhh].[billetera_pgo]'))
ALTER TABLE [rrhh].[billetera_pgo] CHECK CONSTRAINT [FK_billetera_pgo_staff]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[calendar_days]') AND type in (N'U'))
BEGIN
CREATE TABLE [rrhh].[calendar_days](
	[id] [uniqueidentifier] NOT NULL,
	[calendar_id] [uniqueidentifier] NOT NULL,
	[day_date] [date] NOT NULL,
	[day_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[scheduled_hours] [decimal](4, 1) NOT NULL,
	[shift_info] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[description] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_cal_day] UNIQUE NONCLUSTERED 
(
	[calendar_id] ASC,
	[day_date] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[calendar_days]') AND name = N'ix_calday_date')
CREATE NONCLUSTERED INDEX [ix_calday_date] ON [rrhh].[calendar_days]
(
	[day_date] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[calendar_days]') AND name = N'IX_calendar_days_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_calendar_days_company_id_fk] ON [rrhh].[calendar_days]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[calendar_days]') AND name = N'IX_rrhh_calendar_days_created_at_part')
CREATE NONCLUSTERED INDEX [IX_rrhh_calendar_days_created_at_part] ON [rrhh].[calendar_days]
(
	[created_at] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PS_monthly_primary]([created_at])
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__calendar_day__id__6715F92A]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[calendar_days] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__calendar___sched__69F265D5]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[calendar_days] ADD  DEFAULT ((8.0)) FOR [scheduled_hours]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__calendar___is_ac__6AE68A0E]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[calendar_days] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__calendar___creat__7CA612ED]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[calendar_days] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__calendar___modif__29BA4734]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[calendar_days] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__calendar___is_de__16F32231]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[calendar_days] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK__calendar___calen__680A1D63]') AND parent_object_id = OBJECT_ID(N'[rrhh].[calendar_days]'))
ALTER TABLE [rrhh].[calendar_days]  WITH CHECK ADD FOREIGN KEY([calendar_id])
REFERENCES [rrhh].[work_calendars] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_calendar_days_company_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[calendar_days]'))
ALTER TABLE [rrhh].[calendar_days]  WITH CHECK ADD  CONSTRAINT [FK_calendar_days_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_calendar_days_company_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[calendar_days]'))
ALTER TABLE [rrhh].[calendar_days] CHECK CONSTRAINT [FK_calendar_days_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK__calendar___day_t__68FE419C]') AND parent_object_id = OBJECT_ID(N'[rrhh].[calendar_days]'))
ALTER TABLE [rrhh].[calendar_days]  WITH CHECK ADD CHECK  (([day_type]='dia_especial' OR [day_type]='jornada_reducida' OR [day_type]='no_laborable' OR [day_type]='vacaciones' OR [day_type]='festivo' OR [day_type]='laborable'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_calendar_days_scheduled_hours_nonneg]') AND parent_object_id = OBJECT_ID(N'[rrhh].[calendar_days]'))
ALTER TABLE [rrhh].[calendar_days]  WITH CHECK ADD  CONSTRAINT [CK_calendar_days_scheduled_hours_nonneg] CHECK  (([scheduled_hours] IS NULL OR [scheduled_hours]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_calendar_days_scheduled_hours_nonneg]') AND parent_object_id = OBJECT_ID(N'[rrhh].[calendar_days]'))
ALTER TABLE [rrhh].[calendar_days] CHECK CONSTRAINT [CK_calendar_days_scheduled_hours_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[tr_calendar_days_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[tr_calendar_days_audit] ON [rrhh].[calendar_days]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''calendar_days'', @id, @op, SYSTEM_USER, N''rrhh'')
        END' 
GO
ALTER TABLE [rrhh].[calendar_days] ENABLE TRIGGER [tr_calendar_days_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[TR_calendar_days_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[TR_calendar_days_modified_at] ON [rrhh].[calendar_days] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [rrhh].[calendar_days] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [rrhh].[calendar_days] ENABLE TRIGGER [TR_calendar_days_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[trg_audit_rrhh_calendar_days]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_rrhh_calendar_days] ON [rrhh].[calendar_days]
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
                    ''rrhh.calendar_days'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [rrhh].[calendar_days] ENABLE TRIGGER [trg_audit_rrhh_calendar_days]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[chr_events]') AND type in (N'U'))
BEGIN
CREATE TABLE [rrhh].[chr_events](
	[id] [uniqueidentifier] NOT NULL,
	[staff_id] [uniqueidentifier] NOT NULL,
	[event_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[event_date] [date] NOT NULL,
	[description] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[cost_impact_annual_eur] [decimal](12, 2) NOT NULL,
	[is_recurring] [bit] NOT NULL,
	[expires_at] [date] NULL,
	[evidence_doc_id] [uniqueidentifier] NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[modified_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_chr_events] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[chr_events]') AND name = N'IX_chr_events_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_chr_events_company_id_fk] ON [rrhh].[chr_events]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[chr_events]') AND name = N'IX_chr_events_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_chr_events_created_by_fk] ON [rrhh].[chr_events]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[chr_events]') AND name = N'ix_chre_date')
CREATE NONCLUSTERED INDEX [ix_chre_date] ON [rrhh].[chr_events]
(
	[event_date] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[chr_events]') AND name = N'ix_chre_staff')
CREATE NONCLUSTERED INDEX [ix_chre_staff] ON [rrhh].[chr_events]
(
	[staff_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[chr_events]') AND name = N'ix_chre_type')
CREATE NONCLUSTERED INDEX [ix_chre_type] ON [rrhh].[chr_events]
(
	[event_type] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__chr_events__id__5B196B42]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[chr_events] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__chr_event__cost___5C0D8F7B]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[chr_events] ADD  DEFAULT ((0.00)) FOR [cost_impact_annual_eur]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__chr_event__is_re__5D01B3B4]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[chr_events] ADD  DEFAULT ((1)) FOR [is_recurring]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__chr_event__creat__5DF5D7ED]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[chr_events] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__chr_event__modif__5EE9FC26]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[chr_events] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__chr_event__is_ac__5FDE205F]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[chr_events] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__chr_event__is_de__17E7466A]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[chr_events] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_chr_events_company_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[chr_events]'))
ALTER TABLE [rrhh].[chr_events]  WITH CHECK ADD  CONSTRAINT [FK_chr_events_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_chr_events_company_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[chr_events]'))
ALTER TABLE [rrhh].[chr_events] CHECK CONSTRAINT [FK_chr_events_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_chr_events_created_by]') AND parent_object_id = OBJECT_ID(N'[rrhh].[chr_events]'))
ALTER TABLE [rrhh].[chr_events]  WITH CHECK ADD  CONSTRAINT [FK_chr_events_created_by] FOREIGN KEY([created_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_chr_events_created_by]') AND parent_object_id = OBJECT_ID(N'[rrhh].[chr_events]'))
ALTER TABLE [rrhh].[chr_events] CHECK CONSTRAINT [FK_chr_events_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[fk_chre_staff]') AND parent_object_id = OBJECT_ID(N'[rrhh].[chr_events]'))
ALTER TABLE [rrhh].[chr_events]  WITH CHECK ADD  CONSTRAINT [fk_chre_staff] FOREIGN KEY([staff_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[fk_chre_staff]') AND parent_object_id = OBJECT_ID(N'[rrhh].[chr_events]'))
ALTER TABLE [rrhh].[chr_events] CHECK CONSTRAINT [fk_chre_staff]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_chr_events_cost_nonneg]') AND parent_object_id = OBJECT_ID(N'[rrhh].[chr_events]'))
ALTER TABLE [rrhh].[chr_events]  WITH CHECK ADD  CONSTRAINT [CK_chr_events_cost_nonneg] CHECK  (([cost_impact_annual_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_chr_events_cost_nonneg]') AND parent_object_id = OBJECT_ID(N'[rrhh].[chr_events]'))
ALTER TABLE [rrhh].[chr_events] CHECK CONSTRAINT [CK_chr_events_cost_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_chre_cost_not_null]') AND parent_object_id = OBJECT_ID(N'[rrhh].[chr_events]'))
ALTER TABLE [rrhh].[chr_events]  WITH CHECK ADD  CONSTRAINT [ck_chre_cost_not_null] CHECK  (([cost_impact_annual_eur] IS NOT NULL))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_chre_cost_not_null]') AND parent_object_id = OBJECT_ID(N'[rrhh].[chr_events]'))
ALTER TABLE [rrhh].[chr_events] CHECK CONSTRAINT [ck_chre_cost_not_null]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_chre_event_type]') AND parent_object_id = OBJECT_ID(N'[rrhh].[chr_events]'))
ALTER TABLE [rrhh].[chr_events]  WITH CHECK ADD  CONSTRAINT [ck_chre_event_type] CHECK  (([event_type]='other' OR [event_type]='insurance_change' OR [event_type]='medical_review' OR [event_type]='certification' OR [event_type]='bonus' OR [event_type]='salary_change' OR [event_type]='tool_returned' OR [event_type]='tool_assigned' OR [event_type]='epi_delivered' OR [event_type]='training_started' OR [event_type]='training_completed'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_chre_event_type]') AND parent_object_id = OBJECT_ID(N'[rrhh].[chr_events]'))
ALTER TABLE [rrhh].[chr_events] CHECK CONSTRAINT [ck_chre_event_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[tr_chr_events_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[tr_chr_events_audit] ON [rrhh].[chr_events]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''chr_events'', @id, @op, SYSTEM_USER, N''rrhh'')
        END' 
GO
ALTER TABLE [rrhh].[chr_events] ENABLE TRIGGER [tr_chr_events_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[TR_chr_events_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[TR_chr_events_modified_at] ON [rrhh].[chr_events] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [rrhh].[chr_events] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [rrhh].[chr_events] ENABLE TRIGGER [TR_chr_events_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[trg_audit_rrhh_chr_events]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_rrhh_chr_events] ON [rrhh].[chr_events]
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
                    ''rrhh.chr_events'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [rrhh].[chr_events] ENABLE TRIGGER [trg_audit_rrhh_chr_events]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[chr_snapshots]') AND type in (N'U'))
BEGIN
CREATE TABLE [rrhh].[chr_snapshots](
	[id] [uniqueidentifier] NOT NULL,
	[staff_id] [uniqueidentifier] NOT NULL,
	[chr_eur_hour] [decimal](18, 6) NOT NULL,
	[cet_annual_eur] [decimal](18, 6) NOT NULL,
	[snapshot_date] [date] NOT NULL,
	[triggered_by_event] [uniqueidentifier] NULL,
	[calculation_detail] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_chr_snapshots] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[chr_snapshots]') AND name = N'IX_chr_snapshots_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_chr_snapshots_company_id_fk] ON [rrhh].[chr_snapshots]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[chr_snapshots]') AND name = N'IX_chr_snapshots_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_chr_snapshots_created_by_fk] ON [rrhh].[chr_snapshots]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[chr_snapshots]') AND name = N'IX_chr_snapshots_triggered_by_event')
CREATE NONCLUSTERED INDEX [IX_chr_snapshots_triggered_by_event] ON [rrhh].[chr_snapshots]
(
	[triggered_by_event] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[chr_snapshots]') AND name = N'ix_chrs_staff_date')
CREATE NONCLUSTERED INDEX [ix_chrs_staff_date] ON [rrhh].[chr_snapshots]
(
	[staff_id] ASC,
	[snapshot_date] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__chr_snapshot__id__6596F9B5]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[chr_snapshots] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__chr_snaps__creat__668B1DEE]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[chr_snapshots] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__chr_snaps__modif__26DDDA89]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[chr_snapshots] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__chr_snaps__is_de__18DB6AA3]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[chr_snapshots] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_chr_snapshots_company_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[chr_snapshots]'))
ALTER TABLE [rrhh].[chr_snapshots]  WITH CHECK ADD  CONSTRAINT [FK_chr_snapshots_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_chr_snapshots_company_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[chr_snapshots]'))
ALTER TABLE [rrhh].[chr_snapshots] CHECK CONSTRAINT [FK_chr_snapshots_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_chr_snapshots_created_by]') AND parent_object_id = OBJECT_ID(N'[rrhh].[chr_snapshots]'))
ALTER TABLE [rrhh].[chr_snapshots]  WITH CHECK ADD  CONSTRAINT [FK_chr_snapshots_created_by] FOREIGN KEY([created_by])
REFERENCES [dome_iam].[users] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_chr_snapshots_created_by]') AND parent_object_id = OBJECT_ID(N'[rrhh].[chr_snapshots]'))
ALTER TABLE [rrhh].[chr_snapshots] CHECK CONSTRAINT [FK_chr_snapshots_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[fk_chrs_event]') AND parent_object_id = OBJECT_ID(N'[rrhh].[chr_snapshots]'))
ALTER TABLE [rrhh].[chr_snapshots]  WITH CHECK ADD  CONSTRAINT [fk_chrs_event] FOREIGN KEY([triggered_by_event])
REFERENCES [rrhh].[chr_events] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[fk_chrs_event]') AND parent_object_id = OBJECT_ID(N'[rrhh].[chr_snapshots]'))
ALTER TABLE [rrhh].[chr_snapshots] CHECK CONSTRAINT [fk_chrs_event]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[fk_chrs_staff]') AND parent_object_id = OBJECT_ID(N'[rrhh].[chr_snapshots]'))
ALTER TABLE [rrhh].[chr_snapshots]  WITH CHECK ADD  CONSTRAINT [fk_chrs_staff] FOREIGN KEY([staff_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[fk_chrs_staff]') AND parent_object_id = OBJECT_ID(N'[rrhh].[chr_snapshots]'))
ALTER TABLE [rrhh].[chr_snapshots] CHECK CONSTRAINT [fk_chrs_staff]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_chrs_cet_positive]') AND parent_object_id = OBJECT_ID(N'[rrhh].[chr_snapshots]'))
ALTER TABLE [rrhh].[chr_snapshots]  WITH CHECK ADD  CONSTRAINT [ck_chrs_cet_positive] CHECK  (([cet_annual_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_chrs_cet_positive]') AND parent_object_id = OBJECT_ID(N'[rrhh].[chr_snapshots]'))
ALTER TABLE [rrhh].[chr_snapshots] CHECK CONSTRAINT [ck_chrs_cet_positive]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_chrs_chr_positive]') AND parent_object_id = OBJECT_ID(N'[rrhh].[chr_snapshots]'))
ALTER TABLE [rrhh].[chr_snapshots]  WITH CHECK ADD  CONSTRAINT [ck_chrs_chr_positive] CHECK  (([chr_eur_hour]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_chrs_chr_positive]') AND parent_object_id = OBJECT_ID(N'[rrhh].[chr_snapshots]'))
ALTER TABLE [rrhh].[chr_snapshots] CHECK CONSTRAINT [ck_chrs_chr_positive]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_chrs_detail_json]') AND parent_object_id = OBJECT_ID(N'[rrhh].[chr_snapshots]'))
ALTER TABLE [rrhh].[chr_snapshots]  WITH CHECK ADD  CONSTRAINT [ck_chrs_detail_json] CHECK  (([calculation_detail] IS NULL OR isjson([calculation_detail])=(1)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_chrs_detail_json]') AND parent_object_id = OBJECT_ID(N'[rrhh].[chr_snapshots]'))
ALTER TABLE [rrhh].[chr_snapshots] CHECK CONSTRAINT [ck_chrs_detail_json]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[tr_chr_snapshots_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[tr_chr_snapshots_audit] ON [rrhh].[chr_snapshots]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''chr_snapshots'', @id, @op, SYSTEM_USER, N''rrhh'')
        END' 
GO
ALTER TABLE [rrhh].[chr_snapshots] ENABLE TRIGGER [tr_chr_snapshots_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[TR_chr_snapshots_immutable]'))
EXEC dbo.sp_executesql @statement = N'
    CREATE TRIGGER [rrhh].[TR_chr_snapshots_immutable]
    ON [rrhh].[chr_snapshots]
    INSTEAD OF UPDATE, DELETE
    AS
    BEGIN
        SET NOCOUNT ON;
        RAISERROR(''chr_snapshots es append-only. No se permiten UPDATE ni DELETE.'', 16, 1);
    END
    ' 
GO
ALTER TABLE [rrhh].[chr_snapshots] ENABLE TRIGGER [TR_chr_snapshots_immutable]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[TR_chr_snapshots_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[TR_chr_snapshots_modified_at] ON [rrhh].[chr_snapshots] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [rrhh].[chr_snapshots] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [rrhh].[chr_snapshots] ENABLE TRIGGER [TR_chr_snapshots_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[trg_audit_rrhh_chr_snapshots]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_rrhh_chr_snapshots] ON [rrhh].[chr_snapshots]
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
                    ''rrhh.chr_snapshots'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [rrhh].[chr_snapshots] ENABLE TRIGGER [trg_audit_rrhh_chr_snapshots]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[cupula_rrhh_segregation]') AND type in (N'U'))
BEGIN
CREATE TABLE [rrhh].[cupula_rrhh_segregation](
	[rrhh_seg_id] [uniqueidentifier] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[cupula_rrhh_id] [uniqueidentifier] NOT NULL,
	[permission_required] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[check_function] [varchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NULL,
	[created_at] [datetime2](7) NULL,
PRIMARY KEY CLUSTERED 
(
	[rrhh_seg_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[cupula_rrhh_segregation]') AND name = N'IX_company_id')
CREATE NONCLUSTERED INDEX [IX_company_id] ON [rrhh].[cupula_rrhh_segregation]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[cupula_rrhh_segregation]') AND name = N'IX_cupula_rrhh_id')
CREATE NONCLUSTERED INDEX [IX_cupula_rrhh_id] ON [rrhh].[cupula_rrhh_segregation]
(
	[cupula_rrhh_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__cupula_rr__rrhh___41694A41]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[cupula_rrhh_segregation] ADD  DEFAULT (newid()) FOR [rrhh_seg_id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__cupula_rr__permi__425D6E7A]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[cupula_rrhh_segregation] ADD  DEFAULT ('rrhh.read_salary') FOR [permission_required]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__cupula_rr__check__435192B3]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[cupula_rrhh_segregation] ADD  DEFAULT ('sp_verify_rrhh_company_match') FOR [check_function]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__cupula_rr__is_ac__4445B6EC]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[cupula_rrhh_segregation] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__cupula_rr__creat__4539DB25]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[cupula_rrhh_segregation] ADD  DEFAULT (getutcdate()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK__cupula_rr__cupul__462DFF5E]') AND parent_object_id = OBJECT_ID(N'[rrhh].[cupula_rrhh_segregation]'))
ALTER TABLE [rrhh].[cupula_rrhh_segregation]  WITH CHECK ADD FOREIGN KEY([cupula_rrhh_id])
REFERENCES [dome_core].[cupula_scopes] ([id])
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[trg_audit_rrhh_cupula_rrhh_segregation]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[trg_audit_rrhh_cupula_rrhh_segregation] ON [rrhh].[cupula_rrhh_segregation]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''rrhh.cupula_rrhh_segregation'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [rrhh].[cupula_rrhh_segregation] ENABLE TRIGGER [trg_audit_rrhh_cupula_rrhh_segregation]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[empleados]') AND type in (N'U'))
BEGIN
CREATE TABLE [rrhh].[empleados](
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[uuid] [uniqueidentifier] NOT NULL,
	[empresa_id] [uniqueidentifier] NOT NULL,
	[nombre] [varchar](255) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[dni] [varchar](20) COLLATE Modern_Spanish_CI_AS MASKED WITH (FUNCTION = 'partial(1, "*******", 1)') NOT NULL,
	[email] [varchar](255) COLLATE Modern_Spanish_CI_AS MASKED WITH (FUNCTION = 'email()') NULL,
	[telefono] [varchar](20) COLLATE Modern_Spanish_CI_AS MASKED WITH (FUNCTION = 'partial(2, "****", 2)') NULL,
	[fecha_nacimiento] [date] NULL,
	[genero] [char](1) COLLATE Modern_Spanish_CI_AS NULL,
	[puesto_codigo] [varchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[fecha_alta] [date] NOT NULL,
	[fecha_baja] [date] NULL,
	[tipo_contrato] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[jornada_tipo] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[horas_semanales] [decimal](5, 2) NULL,
	[salario_base_actual] [decimal](10, 2) NULL,
	[fecha_ultimo_aumento] [date] NULL,
	[biometric_enrolled] [bit] NULL,
	[biometric_hash] [varchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[facial_hash] [varchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[biometric_enrollment_date] [datetime2](7) NULL,
	[badge_id] [varchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[badge_issued_date] [datetime2](7) NULL,
	[badge_active] [bit] NULL,
	[created_by] [uniqueidentifier] NULL,
	[created_at] [datetime2](3) NOT NULL,
	[updated_at] [datetime2](7) NULL,
	[row_version] [timestamp] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[dni_encrypted] [varbinary](max) NULL,
	[email_encrypted] [varbinary](max) NULL,
	[salario_encrypted] [varbinary](max) NULL,
	[biometric_iv] [char](24) COLLATE Modern_Spanish_CI_AS NULL,
	[biometric_tag] [char](24) COLLATE Modern_Spanish_CI_AS NULL,
	[facial_iv] [char](24) COLLATE Modern_Spanish_CI_AS NULL,
	[facial_tag] [char](24) COLLATE Modern_Spanish_CI_AS NULL,
	[numero_empleado] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[uuid] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[email] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[dni] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[badge_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_empleados_numero_empleado] UNIQUE NONCLUSTERED 
(
	[numero_empleado] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[empleados]') AND name = N'idx_empleados_empresa')
CREATE NONCLUSTERED INDEX [idx_empleados_empresa] ON [rrhh].[empleados]
(
	[empresa_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[empleados]') AND name = N'idx_FK_empleados_puesto')
CREATE NONCLUSTERED INDEX [idx_FK_empleados_puesto] ON [rrhh].[empleados]
(
	[puesto_codigo] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[empleados]') AND name = N'IX_empleados_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_empleados_company_id_fk] ON [rrhh].[empleados]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[empleados]') AND name = N'IX_empleados_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_empleados_created_by_fk] ON [rrhh].[empleados]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__empleados__uuid__3AA410BD]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[empleados] ADD  DEFAULT (newid()) FOR [uuid]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__empleados__horas__3B9834F6]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[empleados] ADD  DEFAULT ((40.00)) FOR [horas_semanales]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__empleados__biome__3C8C592F]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[empleados] ADD  DEFAULT ((0)) FOR [biometric_enrolled]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__empleados__badge__3D807D68]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[empleados] ADD  DEFAULT ((1)) FOR [badge_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__empleados__creat__757B891F]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[empleados] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__empleados__updat__766FAD58]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[empleados] ADD  DEFAULT (sysutcdatetime()) FOR [updated_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__empleados__modif__7763D191]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[empleados] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__empleados__modif__5B65E60A]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[empleados] ADD  DEFAULT (suser_sname()) FOR [modified_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_empleados_company_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[empleados]'))
ALTER TABLE [rrhh].[empleados]  WITH CHECK ADD  CONSTRAINT [FK_empleados_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_empleados_company_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[empleados]'))
ALTER TABLE [rrhh].[empleados] CHECK CONSTRAINT [FK_empleados_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_empleados_created_by]') AND parent_object_id = OBJECT_ID(N'[rrhh].[empleados]'))
ALTER TABLE [rrhh].[empleados]  WITH CHECK ADD  CONSTRAINT [FK_empleados_created_by] FOREIGN KEY([created_by])
REFERENCES [dome_iam].[users] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_empleados_created_by]') AND parent_object_id = OBJECT_ID(N'[rrhh].[empleados]'))
ALTER TABLE [rrhh].[empleados] CHECK CONSTRAINT [FK_empleados_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[fk_empleados_empresa]') AND parent_object_id = OBJECT_ID(N'[rrhh].[empleados]'))
ALTER TABLE [rrhh].[empleados]  WITH CHECK ADD  CONSTRAINT [fk_empleados_empresa] FOREIGN KEY([empresa_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[fk_empleados_empresa]') AND parent_object_id = OBJECT_ID(N'[rrhh].[empleados]'))
ALTER TABLE [rrhh].[empleados] CHECK CONSTRAINT [fk_empleados_empresa]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[fk_empleados_puesto]') AND parent_object_id = OBJECT_ID(N'[rrhh].[empleados]'))
ALTER TABLE [rrhh].[empleados]  WITH CHECK ADD  CONSTRAINT [fk_empleados_puesto] FOREIGN KEY([puesto_codigo])
REFERENCES [rrhh].[puestos] ([codigo])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[fk_empleados_puesto]') AND parent_object_id = OBJECT_ID(N'[rrhh].[empleados]'))
ALTER TABLE [rrhh].[empleados] CHECK CONSTRAINT [fk_empleados_puesto]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[chk_empleados_company_consistency]') AND parent_object_id = OBJECT_ID(N'[rrhh].[empleados]'))
ALTER TABLE [rrhh].[empleados]  WITH CHECK ADD  CONSTRAINT [chk_empleados_company_consistency] CHECK  (([empresa_id]=[company_id]))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[chk_empleados_company_consistency]') AND parent_object_id = OBJECT_ID(N'[rrhh].[empleados]'))
ALTER TABLE [rrhh].[empleados] CHECK CONSTRAINT [chk_empleados_company_consistency]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[chk_empleados_contrato]') AND parent_object_id = OBJECT_ID(N'[rrhh].[empleados]'))
ALTER TABLE [rrhh].[empleados]  WITH CHECK ADD  CONSTRAINT [chk_empleados_contrato] CHECK  (([tipo_contrato]='PRACTICAS' OR [tipo_contrato]='TEMPORAL' OR [tipo_contrato]='INDEFINIDO'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[chk_empleados_contrato]') AND parent_object_id = OBJECT_ID(N'[rrhh].[empleados]'))
ALTER TABLE [rrhh].[empleados] CHECK CONSTRAINT [chk_empleados_contrato]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[chk_empleados_fechas]') AND parent_object_id = OBJECT_ID(N'[rrhh].[empleados]'))
ALTER TABLE [rrhh].[empleados]  WITH CHECK ADD  CONSTRAINT [chk_empleados_fechas] CHECK  (([fecha_baja] IS NULL OR [fecha_baja]>=[fecha_alta]))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[chk_empleados_fechas]') AND parent_object_id = OBJECT_ID(N'[rrhh].[empleados]'))
ALTER TABLE [rrhh].[empleados] CHECK CONSTRAINT [chk_empleados_fechas]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[chk_empleados_genero]') AND parent_object_id = OBJECT_ID(N'[rrhh].[empleados]'))
ALTER TABLE [rrhh].[empleados]  WITH CHECK ADD  CONSTRAINT [chk_empleados_genero] CHECK  (([genero]='O' OR [genero]='F' OR [genero]='M'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[chk_empleados_genero]') AND parent_object_id = OBJECT_ID(N'[rrhh].[empleados]'))
ALTER TABLE [rrhh].[empleados] CHECK CONSTRAINT [chk_empleados_genero]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[chk_empleados_horas]') AND parent_object_id = OBJECT_ID(N'[rrhh].[empleados]'))
ALTER TABLE [rrhh].[empleados]  WITH CHECK ADD  CONSTRAINT [chk_empleados_horas] CHECK  (([horas_semanales]>(0) AND [horas_semanales]<=(40)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[chk_empleados_horas]') AND parent_object_id = OBJECT_ID(N'[rrhh].[empleados]'))
ALTER TABLE [rrhh].[empleados] CHECK CONSTRAINT [chk_empleados_horas]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[chk_empleados_jornada]') AND parent_object_id = OBJECT_ID(N'[rrhh].[empleados]'))
ALTER TABLE [rrhh].[empleados]  WITH CHECK ADD  CONSTRAINT [chk_empleados_jornada] CHECK  (([jornada_tipo]='MIXTA' OR [jornada_tipo]='PARCIAL' OR [jornada_tipo]='COMPLETA'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[chk_empleados_jornada]') AND parent_object_id = OBJECT_ID(N'[rrhh].[empleados]'))
ALTER TABLE [rrhh].[empleados] CHECK CONSTRAINT [chk_empleados_jornada]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[tr_empleados_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[tr_empleados_audit] ON [rrhh].[empleados]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = (SELECT TOP 1 id FROM inserted UNION ALL SELECT TOP 1 id FROM deleted)
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''empleados'', ISNULL(@id, 0), @op, SYSTEM_USER, N''rrhh'')
        END' 
GO
ALTER TABLE [rrhh].[empleados] ENABLE TRIGGER [tr_empleados_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[tr_empleados_auto_numero]'))
EXEC dbo.sp_executesql @statement = N'
CREATE TRIGGER [rrhh].[tr_empleados_auto_numero]
ON [rrhh].[empleados]
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON

    DECLARE @empleado_id BIGINT, @empresa_id UNIQUEIDENTIFIER, @numero VARCHAR(50)

    DECLARE cursor_empleados CURSOR LOCAL FORWARD_ONLY FOR
    SELECT i.id, i.empresa_id
    FROM inserted i
    WHERE i.numero_empleado IS NULL

    OPEN cursor_empleados

    FETCH NEXT FROM cursor_empleados INTO @empleado_id, @empresa_id

    WHILE @@FETCH_STATUS = 0
    BEGIN
        EXEC rrhh.sp_generar_numero_empleado @empresa_id, @numero OUTPUT

        UPDATE rrhh.empleados
        SET numero_empleado = @numero
        WHERE id = @empleado_id

        FETCH NEXT FROM cursor_empleados INTO @empleado_id, @empresa_id
    END

    CLOSE cursor_empleados
    DEALLOCATE cursor_empleados
END
' 
GO
ALTER TABLE [rrhh].[empleados] ENABLE TRIGGER [tr_empleados_auto_numero]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[TR_empleados_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[TR_empleados_modified_at] ON [rrhh].[empleados] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [rrhh].[empleados] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [rrhh].[empleados] ENABLE TRIGGER [TR_empleados_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[trg_audit_rrhh_empleados]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_rrhh_empleados] ON [rrhh].[empleados]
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
                    ''rrhh.empleados'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [rrhh].[empleados] ENABLE TRIGGER [trg_audit_rrhh_empleados]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[employee_absences]') AND type in (N'U'))
BEGIN
CREATE TABLE [rrhh].[employee_absences](
	[id] [uniqueidentifier] NOT NULL,
	[staff_id] [uniqueidentifier] NOT NULL,
	[absence_date] [date] NOT NULL,
	[absence_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[hours_absent] [decimal](4, 1) NOT NULL,
	[justification] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[document_ref] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[approved_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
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
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[employee_absences]') AND name = N'idx_FK__employee___staff__6EB71AF2')
CREATE NONCLUSTERED INDEX [idx_FK__employee___staff__6EB71AF2] ON [rrhh].[employee_absences]
(
	[staff_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[employee_absences]') AND name = N'idx_FK_rrhh_employee_absences_company')
CREATE NONCLUSTERED INDEX [idx_FK_rrhh_employee_absences_company] ON [rrhh].[employee_absences]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[employee_absences]') AND name = N'IX_employee_absences_approved_by_fk')
CREATE NONCLUSTERED INDEX [IX_employee_absences_approved_by_fk] ON [rrhh].[employee_absences]
(
	[approved_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__employee_abs__id__6DC2F6B9]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[employee_absences] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__employee___hours__709F6364]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[employee_absences] ADD  DEFAULT ((8.0)) FOR [hours_absent]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__employee___is_ac__7193879D]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[employee_absences] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__employee___creat__7287ABD6]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[employee_absences] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__employee___modif__409DAC8C]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[employee_absences] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__employee___is_de__19CF8EDC]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[employee_absences] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK__employee___staff__6EB71AF2]') AND parent_object_id = OBJECT_ID(N'[rrhh].[employee_absences]'))
ALTER TABLE [rrhh].[employee_absences]  WITH CHECK ADD FOREIGN KEY([staff_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_employee_absences_approved_by]') AND parent_object_id = OBJECT_ID(N'[rrhh].[employee_absences]'))
ALTER TABLE [rrhh].[employee_absences]  WITH CHECK ADD  CONSTRAINT [FK_employee_absences_approved_by] FOREIGN KEY([approved_by])
REFERENCES [dome_iam].[users] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_employee_absences_approved_by]') AND parent_object_id = OBJECT_ID(N'[rrhh].[employee_absences]'))
ALTER TABLE [rrhh].[employee_absences] CHECK CONSTRAINT [FK_employee_absences_approved_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_rrhh_employee_absences_company]') AND parent_object_id = OBJECT_ID(N'[rrhh].[employee_absences]'))
ALTER TABLE [rrhh].[employee_absences]  WITH CHECK ADD  CONSTRAINT [FK_rrhh_employee_absences_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_rrhh_employee_absences_company]') AND parent_object_id = OBJECT_ID(N'[rrhh].[employee_absences]'))
ALTER TABLE [rrhh].[employee_absences] CHECK CONSTRAINT [FK_rrhh_employee_absences_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK__employee___absen__6FAB3F2B]') AND parent_object_id = OBJECT_ID(N'[rrhh].[employee_absences]'))
ALTER TABLE [rrhh].[employee_absences]  WITH CHECK ADD CHECK  (([absence_type]='otro' OR [absence_type]='huelga' OR [absence_type]='excedencia' OR [absence_type]='paternidad' OR [absence_type]='maternidad' OR [absence_type]='accidente_laboral' OR [absence_type]='formacion' OR [absence_type]='permiso_no_retribuido' OR [absence_type]='permiso_retribuido' OR [absence_type]='baja_medica'))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[tr_employee_absences_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[tr_employee_absences_audit] ON [rrhh].[employee_absences]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''employee_absences'', @id, @op, SYSTEM_USER, N''rrhh'')
        END' 
GO
ALTER TABLE [rrhh].[employee_absences] ENABLE TRIGGER [tr_employee_absences_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[TR_employee_absences_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[TR_employee_absences_modified_at] ON [rrhh].[employee_absences] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [rrhh].[employee_absences] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [rrhh].[employee_absences] ENABLE TRIGGER [TR_employee_absences_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[trg_audit_rrhh_employee_absences]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_rrhh_employee_absences] ON [rrhh].[employee_absences]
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
                    ''rrhh.employee_absences'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [rrhh].[employee_absences] ENABLE TRIGGER [trg_audit_rrhh_employee_absences]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[epi_assignments]') AND type in (N'U'))
BEGIN
CREATE TABLE [rrhh].[epi_assignments](
	[id] [uniqueidentifier] NOT NULL,
	[staff_id] [uniqueidentifier] NOT NULL,
	[epi_type_id] [uniqueidentifier] NOT NULL,
	[assigned_date] [date] NOT NULL,
	[expiry_date] [date] NULL,
	[size] [varchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[notes] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[modified_at] [datetime2](7) NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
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
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[epi_assignments]') AND name = N'IX_epi_assignments_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_epi_assignments_company_id_fk] ON [rrhh].[epi_assignments]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[epi_assignments]') AND name = N'IX_epi_assignments_epi_type_id')
CREATE NONCLUSTERED INDEX [IX_epi_assignments_epi_type_id] ON [rrhh].[epi_assignments]
(
	[epi_type_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[epi_assignments]') AND name = N'IX_epi_assignments_staff_id')
CREATE NONCLUSTERED INDEX [IX_epi_assignments_staff_id] ON [rrhh].[epi_assignments]
(
	[staff_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__epi_assignme__id__19FFD4FC]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[epi_assignments] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__epi_assig__statu__1CDC41A7]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[epi_assignments] ADD  DEFAULT ('active') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__epi_assig__is_ac__1EC48A19]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[epi_assignments] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__epi_assig__creat__1FB8AE52]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[epi_assignments] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__epi_assig__modif__20ACD28B]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[epi_assignments] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__epi_assig__creat__475EED5D]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[epi_assignments] ADD  DEFAULT (suser_sname()) FOR [created_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__epi_assig__modif__48531196]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[epi_assignments] ADD  DEFAULT (suser_sname()) FOR [modified_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__epi_assig__is_de__1AC3B315]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[epi_assignments] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK__epi_assig__epi_t__1BE81D6E]') AND parent_object_id = OBJECT_ID(N'[rrhh].[epi_assignments]'))
ALTER TABLE [rrhh].[epi_assignments]  WITH CHECK ADD FOREIGN KEY([epi_type_id])
REFERENCES [rrhh].[epi_types] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK__epi_assig__staff__1AF3F935]') AND parent_object_id = OBJECT_ID(N'[rrhh].[epi_assignments]'))
ALTER TABLE [rrhh].[epi_assignments]  WITH CHECK ADD FOREIGN KEY([staff_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_epi_assignments_company_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[epi_assignments]'))
ALTER TABLE [rrhh].[epi_assignments]  WITH CHECK ADD  CONSTRAINT [FK_epi_assignments_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_epi_assignments_company_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[epi_assignments]'))
ALTER TABLE [rrhh].[epi_assignments] CHECK CONSTRAINT [FK_epi_assignments_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK__epi_assig__statu__1DD065E0]') AND parent_object_id = OBJECT_ID(N'[rrhh].[epi_assignments]'))
ALTER TABLE [rrhh].[epi_assignments]  WITH CHECK ADD CHECK  (([status]='lost' OR [status]='replaced' OR [status]='expired' OR [status]='active'))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[tr_epi_assignments_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[tr_epi_assignments_audit] ON [rrhh].[epi_assignments] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''epi_assignments'', @op, SYSTEM_USER, ''rrhh'';
END' 
GO
ALTER TABLE [rrhh].[epi_assignments] ENABLE TRIGGER [tr_epi_assignments_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[TR_epi_assignments_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[TR_epi_assignments_modified_at] ON [rrhh].[epi_assignments] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [rrhh].[epi_assignments] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [rrhh].[epi_assignments] ENABLE TRIGGER [TR_epi_assignments_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[trg_audit_rrhh_epi_assignments]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_rrhh_epi_assignments] ON [rrhh].[epi_assignments]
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
                    ''rrhh.epi_assignments'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [rrhh].[epi_assignments] ENABLE TRIGGER [trg_audit_rrhh_epi_assignments]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[epi_types]') AND type in (N'U'))
BEGIN
CREATE TABLE [rrhh].[epi_types](
	[id] [uniqueidentifier] NOT NULL,
	[code] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[name] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[norm_iso] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[validity_days] [int] NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NULL,
	[is_demo_data] [bit] NOT NULL,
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
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[epi_types]') AND name = N'IX_epi_types_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_epi_types_company_id_fk] ON [rrhh].[epi_types]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__epi_types__id__1446FBA6]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[epi_types] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__epi_types__valid__153B1FDF]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[epi_types] ADD  DEFAULT ((365)) FOR [validity_days]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__epi_types__is_ac__162F4418]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[epi_types] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__epi_types__creat__17236851]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[epi_types] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__epi_types__creat__3DD58323]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[epi_types] ADD  DEFAULT (suser_sname()) FOR [created_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__epi_types__modif__7A754866]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[epi_types] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__epi_types__modif__3FBDCB95]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[epi_types] ADD  DEFAULT (suser_sname()) FOR [modified_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__epi_types__is_de__1BB7D74E]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[epi_types] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_epi_types_company_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[epi_types]'))
ALTER TABLE [rrhh].[epi_types]  WITH CHECK ADD  CONSTRAINT [FK_epi_types_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_epi_types_company_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[epi_types]'))
ALTER TABLE [rrhh].[epi_types] CHECK CONSTRAINT [FK_epi_types_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_epi_types_validity_days_nonneg]') AND parent_object_id = OBJECT_ID(N'[rrhh].[epi_types]'))
ALTER TABLE [rrhh].[epi_types]  WITH CHECK ADD  CONSTRAINT [CK_epi_types_validity_days_nonneg] CHECK  (([validity_days] IS NULL OR [validity_days]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_epi_types_validity_days_nonneg]') AND parent_object_id = OBJECT_ID(N'[rrhh].[epi_types]'))
ALTER TABLE [rrhh].[epi_types] CHECK CONSTRAINT [CK_epi_types_validity_days_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[tr_epi_types_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[tr_epi_types_audit] ON [rrhh].[epi_types] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''epi_types'', @op, SYSTEM_USER, ''rrhh'';
END' 
GO
ALTER TABLE [rrhh].[epi_types] ENABLE TRIGGER [tr_epi_types_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[TR_epi_types_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[TR_epi_types_modified_at] ON [rrhh].[epi_types] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [rrhh].[epi_types] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [rrhh].[epi_types] ENABLE TRIGGER [TR_epi_types_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[trg_audit_rrhh_epi_types]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_rrhh_epi_types] ON [rrhh].[epi_types]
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
                    ''rrhh.epi_types'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [rrhh].[epi_types] ENABLE TRIGGER [trg_audit_rrhh_epi_types]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[fatigue_records]') AND type in (N'U'))
BEGIN
CREATE TABLE [rrhh].[fatigue_records](
	[id] [uniqueidentifier] NOT NULL,
	[staff_id] [uniqueidentifier] NOT NULL,
	[record_date] [date] NOT NULL,
	[shift] [varchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[cognitive_load] [int] NOT NULL,
	[physical_load] [int] NULL,
	[hours_worked] [decimal](4, 1) NULL,
	[consecutive_days] [int] NULL,
	[risk_level] [varchar](15) COLLATE Modern_Spanish_CI_AS NULL,
	[recommendation] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[registered_by] [uniqueidentifier] NULL,
	[created_at] [datetime2](7) NOT NULL,
	[ambient_noise_db] [decimal](5, 1) NULL,
	[ambient_temp_c] [decimal](4, 1) NULL,
	[hydration_level] [int] NULL,
	[commute_distance_km] [decimal](5, 1) NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NULL,
	[ambient_lux] [decimal](8, 1) NULL,
	[ambient_co2_ppm] [int] NULL,
	[ambient_vibration_ms2] [decimal](6, 3) NULL,
	[oms_session_id] [uniqueidentifier] NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[staff_id] ASC,
	[record_date] ASC,
	[shift] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[fatigue_records]') AND name = N'IX_fatigue_records_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_fatigue_records_company_id_fk] ON [rrhh].[fatigue_records]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[fatigue_records]') AND name = N'IX_fatigue_records_registered_by')
CREATE NONCLUSTERED INDEX [IX_fatigue_records_registered_by] ON [rrhh].[fatigue_records]
(
	[registered_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__fatigue_reco__id__247D636F]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[fatigue_records] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__fatigue_r__shift__2665ABE1]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[fatigue_records] ADD  DEFAULT ('morning') FOR [shift]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__fatigue_r__physi__284DF453]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[fatigue_records] ADD  DEFAULT ((5)) FOR [physical_load]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__fatigue_r__hours__2A363CC5]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[fatigue_records] ADD  DEFAULT ((8.0)) FOR [hours_worked]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__fatigue_r__conse__2B2A60FE]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[fatigue_records] ADD  DEFAULT ((1)) FOR [consecutive_days]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__fatigue_r__risk___2C1E8537]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[fatigue_records] ADD  DEFAULT ('normal') FOR [risk_level]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__fatigue_r__creat__2EFAF1E2]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[fatigue_records] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__fatigue_r__creat__4F000F25]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[fatigue_records] ADD  DEFAULT (suser_sname()) FOR [created_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__fatigue_r__modif__377E56A6]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[fatigue_records] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__fatigue_r__modif__50E85797]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[fatigue_records] ADD  DEFAULT (suser_sname()) FOR [modified_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__fatigue_r__is_de__1CABFB87]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[fatigue_records] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK__fatigue_r__regis__2E06CDA9]') AND parent_object_id = OBJECT_ID(N'[rrhh].[fatigue_records]'))
ALTER TABLE [rrhh].[fatigue_records]  WITH CHECK ADD FOREIGN KEY([registered_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK__fatigue_r__staff__257187A8]') AND parent_object_id = OBJECT_ID(N'[rrhh].[fatigue_records]'))
ALTER TABLE [rrhh].[fatigue_records]  WITH CHECK ADD FOREIGN KEY([staff_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_fatigue_oms_session]') AND parent_object_id = OBJECT_ID(N'[rrhh].[fatigue_records]'))
ALTER TABLE [rrhh].[fatigue_records]  WITH CHECK ADD  CONSTRAINT [FK_fatigue_oms_session] FOREIGN KEY([oms_session_id])
REFERENCES [production].[operator_machine_sessions] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_fatigue_oms_session]') AND parent_object_id = OBJECT_ID(N'[rrhh].[fatigue_records]'))
ALTER TABLE [rrhh].[fatigue_records] CHECK CONSTRAINT [FK_fatigue_oms_session]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_fatigue_records_company_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[fatigue_records]'))
ALTER TABLE [rrhh].[fatigue_records]  WITH CHECK ADD  CONSTRAINT [FK_fatigue_records_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_fatigue_records_company_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[fatigue_records]'))
ALTER TABLE [rrhh].[fatigue_records] CHECK CONSTRAINT [FK_fatigue_records_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK__fatigue_r__cogni__2759D01A]') AND parent_object_id = OBJECT_ID(N'[rrhh].[fatigue_records]'))
ALTER TABLE [rrhh].[fatigue_records]  WITH CHECK ADD CHECK  (([cognitive_load]>=(1) AND [cognitive_load]<=(10)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK__fatigue_r__physi__2942188C]') AND parent_object_id = OBJECT_ID(N'[rrhh].[fatigue_records]'))
ALTER TABLE [rrhh].[fatigue_records]  WITH CHECK ADD CHECK  (([physical_load]>=(1) AND [physical_load]<=(10)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK__fatigue_r__risk___2D12A970]') AND parent_object_id = OBJECT_ID(N'[rrhh].[fatigue_records]'))
ALTER TABLE [rrhh].[fatigue_records]  WITH CHECK ADD CHECK  (([risk_level]='high_risk' OR [risk_level]='elevated' OR [risk_level]='normal'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_fatigue_commute]') AND parent_object_id = OBJECT_ID(N'[rrhh].[fatigue_records]'))
ALTER TABLE [rrhh].[fatigue_records]  WITH CHECK ADD  CONSTRAINT [ck_fatigue_commute] CHECK  (([commute_distance_km] IS NULL OR [commute_distance_km]>=(0) AND [commute_distance_km]<=(500)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_fatigue_commute]') AND parent_object_id = OBJECT_ID(N'[rrhh].[fatigue_records]'))
ALTER TABLE [rrhh].[fatigue_records] CHECK CONSTRAINT [ck_fatigue_commute]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_fatigue_hydration]') AND parent_object_id = OBJECT_ID(N'[rrhh].[fatigue_records]'))
ALTER TABLE [rrhh].[fatigue_records]  WITH CHECK ADD  CONSTRAINT [ck_fatigue_hydration] CHECK  (([hydration_level] IS NULL OR [hydration_level]>=(1) AND [hydration_level]<=(10)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_fatigue_hydration]') AND parent_object_id = OBJECT_ID(N'[rrhh].[fatigue_records]'))
ALTER TABLE [rrhh].[fatigue_records] CHECK CONSTRAINT [ck_fatigue_hydration]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_fatigue_noise]') AND parent_object_id = OBJECT_ID(N'[rrhh].[fatigue_records]'))
ALTER TABLE [rrhh].[fatigue_records]  WITH CHECK ADD  CONSTRAINT [ck_fatigue_noise] CHECK  (([ambient_noise_db] IS NULL OR [ambient_noise_db]>=(0) AND [ambient_noise_db]<=(150)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_fatigue_noise]') AND parent_object_id = OBJECT_ID(N'[rrhh].[fatigue_records]'))
ALTER TABLE [rrhh].[fatigue_records] CHECK CONSTRAINT [ck_fatigue_noise]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_fatigue_records_consecutive_days_nonneg]') AND parent_object_id = OBJECT_ID(N'[rrhh].[fatigue_records]'))
ALTER TABLE [rrhh].[fatigue_records]  WITH CHECK ADD  CONSTRAINT [CK_fatigue_records_consecutive_days_nonneg] CHECK  (([consecutive_days] IS NULL OR [consecutive_days]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_fatigue_records_consecutive_days_nonneg]') AND parent_object_id = OBJECT_ID(N'[rrhh].[fatigue_records]'))
ALTER TABLE [rrhh].[fatigue_records] CHECK CONSTRAINT [CK_fatigue_records_consecutive_days_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_fatigue_temp]') AND parent_object_id = OBJECT_ID(N'[rrhh].[fatigue_records]'))
ALTER TABLE [rrhh].[fatigue_records]  WITH CHECK ADD  CONSTRAINT [ck_fatigue_temp] CHECK  (([ambient_temp_c] IS NULL OR [ambient_temp_c]>=(-20) AND [ambient_temp_c]<=(60)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_fatigue_temp]') AND parent_object_id = OBJECT_ID(N'[rrhh].[fatigue_records]'))
ALTER TABLE [rrhh].[fatigue_records] CHECK CONSTRAINT [ck_fatigue_temp]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_fr_ambient_co2]') AND parent_object_id = OBJECT_ID(N'[rrhh].[fatigue_records]'))
ALTER TABLE [rrhh].[fatigue_records]  WITH CHECK ADD  CONSTRAINT [CK_fr_ambient_co2] CHECK  (([ambient_co2_ppm] IS NULL OR [ambient_co2_ppm]>=(0) AND [ambient_co2_ppm]<=(50000)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_fr_ambient_co2]') AND parent_object_id = OBJECT_ID(N'[rrhh].[fatigue_records]'))
ALTER TABLE [rrhh].[fatigue_records] CHECK CONSTRAINT [CK_fr_ambient_co2]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_fr_ambient_lux]') AND parent_object_id = OBJECT_ID(N'[rrhh].[fatigue_records]'))
ALTER TABLE [rrhh].[fatigue_records]  WITH CHECK ADD  CONSTRAINT [CK_fr_ambient_lux] CHECK  (([ambient_lux] IS NULL OR [ambient_lux]>=(0) AND [ambient_lux]<=(100000)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_fr_ambient_lux]') AND parent_object_id = OBJECT_ID(N'[rrhh].[fatigue_records]'))
ALTER TABLE [rrhh].[fatigue_records] CHECK CONSTRAINT [CK_fr_ambient_lux]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_fr_ambient_vibration]') AND parent_object_id = OBJECT_ID(N'[rrhh].[fatigue_records]'))
ALTER TABLE [rrhh].[fatigue_records]  WITH CHECK ADD  CONSTRAINT [CK_fr_ambient_vibration] CHECK  (([ambient_vibration_ms2] IS NULL OR [ambient_vibration_ms2]>=(0) AND [ambient_vibration_ms2]<=(50)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_fr_ambient_vibration]') AND parent_object_id = OBJECT_ID(N'[rrhh].[fatigue_records]'))
ALTER TABLE [rrhh].[fatigue_records] CHECK CONSTRAINT [CK_fr_ambient_vibration]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[tr_fatigue_records_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[tr_fatigue_records_audit] ON [rrhh].[fatigue_records] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''fatigue_records'', @op, SYSTEM_USER, ''rrhh'';
END' 
GO
ALTER TABLE [rrhh].[fatigue_records] ENABLE TRIGGER [tr_fatigue_records_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[TR_fatigue_records_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[TR_fatigue_records_modified_at] ON [rrhh].[fatigue_records] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [rrhh].[fatigue_records] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [rrhh].[fatigue_records] ENABLE TRIGGER [TR_fatigue_records_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[trg_audit_rrhh_fatigue_records]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_rrhh_fatigue_records] ON [rrhh].[fatigue_records]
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
                    ''rrhh.fatigue_records'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [rrhh].[fatigue_records] ENABLE TRIGGER [trg_audit_rrhh_fatigue_records]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[gct_costes_directos]') AND type in (N'U'))
BEGIN
CREATE TABLE [rrhh].[gct_costes_directos](
	[id] [int] IDENTITY(1,1) NOT NULL,
	[descripcion] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[precio_compra] [decimal](12, 2) NULL,
	[anos_amortizacion] [int] NULL,
	[es_maquinaria] [bit] NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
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
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[gct_costes_directos]') AND name = N'IX_gct_costes_directos_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_gct_costes_directos_company_id_fk] ON [rrhh].[gct_costes_directos]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__gct_coste__preci__43F60EC8]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[gct_costes_directos] ADD  DEFAULT ((0)) FOR [precio_compra]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__gct_coste__anos___44EA3301]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[gct_costes_directos] ADD  DEFAULT ((10)) FOR [anos_amortizacion]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__gct_coste__es_ma__45DE573A]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[gct_costes_directos] ADD  DEFAULT ((1)) FOR [es_maquinaria]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__gct_coste__is_ac__46D27B73]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[gct_costes_directos] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__gct_coste__creat__1B7E091A]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[gct_costes_directos] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__gct_coste__modif__1C722D53]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[gct_costes_directos] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__gct_coste__is_de__1DA01FC0]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[gct_costes_directos] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_gct_costes_directos_company_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[gct_costes_directos]'))
ALTER TABLE [rrhh].[gct_costes_directos]  WITH CHECK ADD  CONSTRAINT [FK_gct_costes_directos_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_gct_costes_directos_company_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[gct_costes_directos]'))
ALTER TABLE [rrhh].[gct_costes_directos] CHECK CONSTRAINT [FK_gct_costes_directos_company_id]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[tr_gct_costes_directos_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[tr_gct_costes_directos_audit] ON [rrhh].[gct_costes_directos]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = (SELECT TOP 1 id FROM inserted UNION ALL SELECT TOP 1 id FROM deleted)
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''gct_costes_directos'', ISNULL(@id, 0), @op, SYSTEM_USER, N''rrhh'')
        END' 
GO
ALTER TABLE [rrhh].[gct_costes_directos] ENABLE TRIGGER [tr_gct_costes_directos_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[TR_gct_costes_directos_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[TR_gct_costes_directos_modified_at] ON [rrhh].[gct_costes_directos] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [rrhh].[gct_costes_directos] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [rrhh].[gct_costes_directos] ENABLE TRIGGER [TR_gct_costes_directos_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[trg_audit_rrhh_gct_costes_directos]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_rrhh_gct_costes_directos] ON [rrhh].[gct_costes_directos]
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
                    ''rrhh.gct_costes_directos'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [rrhh].[gct_costes_directos] ENABLE TRIGGER [trg_audit_rrhh_gct_costes_directos]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[gct_gastos_indirectos]') AND type in (N'U'))
BEGIN
CREATE TABLE [rrhh].[gct_gastos_indirectos](
	[id] [int] IDENTITY(1,1) NOT NULL,
	[concepto] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[importe_anual] [decimal](12, 2) NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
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
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[gct_gastos_indirectos]') AND name = N'IX_gct_gastos_indirectos_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_gct_gastos_indirectos_company_id_fk] ON [rrhh].[gct_gastos_indirectos]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__gct_gasto__impor__49AEE81E]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[gct_gastos_indirectos] ADD  DEFAULT ((0)) FOR [importe_anual]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__gct_gasto__is_ac__4AA30C57]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[gct_gastos_indirectos] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__gct_gasto__creat__1D66518C]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[gct_gastos_indirectos] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__gct_gasto__modif__1E5A75C5]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[gct_gastos_indirectos] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__gct_gasto__is_de__1E9443F9]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[gct_gastos_indirectos] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_gct_gastos_indirectos_company_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[gct_gastos_indirectos]'))
ALTER TABLE [rrhh].[gct_gastos_indirectos]  WITH CHECK ADD  CONSTRAINT [FK_gct_gastos_indirectos_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_gct_gastos_indirectos_company_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[gct_gastos_indirectos]'))
ALTER TABLE [rrhh].[gct_gastos_indirectos] CHECK CONSTRAINT [FK_gct_gastos_indirectos_company_id]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[tr_gct_gastos_indirectos_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[tr_gct_gastos_indirectos_audit] ON [rrhh].[gct_gastos_indirectos]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = (SELECT TOP 1 id FROM inserted UNION ALL SELECT TOP 1 id FROM deleted)
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''gct_gastos_indirectos'', ISNULL(@id, 0), @op, SYSTEM_USER, N''rrhh'')
        END' 
GO
ALTER TABLE [rrhh].[gct_gastos_indirectos] ENABLE TRIGGER [tr_gct_gastos_indirectos_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[TR_gct_gastos_indirectos_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[TR_gct_gastos_indirectos_modified_at] ON [rrhh].[gct_gastos_indirectos] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [rrhh].[gct_gastos_indirectos] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [rrhh].[gct_gastos_indirectos] ENABLE TRIGGER [TR_gct_gastos_indirectos_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[trg_audit_rrhh_gct_gastos_indirectos]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_rrhh_gct_gastos_indirectos] ON [rrhh].[gct_gastos_indirectos]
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
                    ''rrhh.gct_gastos_indirectos'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [rrhh].[gct_gastos_indirectos] ENABLE TRIGGER [trg_audit_rrhh_gct_gastos_indirectos]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[gct_parametros]') AND type in (N'U'))
BEGIN
CREATE TABLE [rrhh].[gct_parametros](
	[id] [int] NOT NULL,
	[personal_directo_num] [int] NULL,
	[personal_indirecto_num] [int] NULL,
	[dias_trabajados] [decimal](6, 1) NULL,
	[horas_diarias] [decimal](4, 1) NULL,
	[beneficio_objetivo] [decimal](12, 2) NULL,
	[porcentaje_eficiencia] [decimal](4, 2) NULL,
	[modified_at] [datetime2](7) NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[gct_parametros]') AND name = N'IX_gct_parametros_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_gct_parametros_company_id_fk] ON [rrhh].[gct_parametros]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__gct_parametr__id__31D75E8D]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[gct_parametros] ADD  DEFAULT ((1)) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__gct_param__perso__32CB82C6]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[gct_parametros] ADD  DEFAULT ((5)) FOR [personal_directo_num]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__gct_param__perso__33BFA6FF]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[gct_parametros] ADD  DEFAULT ((3)) FOR [personal_indirecto_num]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__gct_param__dias___34B3CB38]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[gct_parametros] ADD  DEFAULT ((218.8)) FOR [dias_trabajados]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__gct_param__horas__35A7EF71]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[gct_parametros] ADD  DEFAULT ((8.0)) FOR [horas_diarias]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__gct_param__benef__369C13AA]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[gct_parametros] ADD  DEFAULT ((100000.00)) FOR [beneficio_objetivo]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__gct_param__porce__379037E3]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[gct_parametros] ADD  DEFAULT ((0.88)) FOR [porcentaje_eficiencia]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__gct_param__modif__38845C1C]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[gct_parametros] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__gct_param__creat__7D9A3726]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[gct_parametros] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__gct_param__creat__55AD0CB4]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[gct_parametros] ADD  DEFAULT (suser_sname()) FOR [created_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__gct_param__modif__56A130ED]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[gct_parametros] ADD  DEFAULT (suser_sname()) FOR [modified_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__gct_param__is_de__1F886832]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[gct_parametros] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_gct_parametros_company_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[gct_parametros]'))
ALTER TABLE [rrhh].[gct_parametros]  WITH CHECK ADD  CONSTRAINT [FK_gct_parametros_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_gct_parametros_company_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[gct_parametros]'))
ALTER TABLE [rrhh].[gct_parametros] CHECK CONSTRAINT [FK_gct_parametros_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_gct_parametros_personal_directo_num_nonneg]') AND parent_object_id = OBJECT_ID(N'[rrhh].[gct_parametros]'))
ALTER TABLE [rrhh].[gct_parametros]  WITH CHECK ADD  CONSTRAINT [CK_gct_parametros_personal_directo_num_nonneg] CHECK  (([personal_directo_num] IS NULL OR [personal_directo_num]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_gct_parametros_personal_directo_num_nonneg]') AND parent_object_id = OBJECT_ID(N'[rrhh].[gct_parametros]'))
ALTER TABLE [rrhh].[gct_parametros] CHECK CONSTRAINT [CK_gct_parametros_personal_directo_num_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_gct_parametros_personal_indirecto_num_nonneg]') AND parent_object_id = OBJECT_ID(N'[rrhh].[gct_parametros]'))
ALTER TABLE [rrhh].[gct_parametros]  WITH CHECK ADD  CONSTRAINT [CK_gct_parametros_personal_indirecto_num_nonneg] CHECK  (([personal_indirecto_num] IS NULL OR [personal_indirecto_num]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_gct_parametros_personal_indirecto_num_nonneg]') AND parent_object_id = OBJECT_ID(N'[rrhh].[gct_parametros]'))
ALTER TABLE [rrhh].[gct_parametros] CHECK CONSTRAINT [CK_gct_parametros_personal_indirecto_num_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[tr_gct_parametros_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[tr_gct_parametros_audit] ON [rrhh].[gct_parametros]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = (SELECT TOP 1 id FROM inserted UNION ALL SELECT TOP 1 id FROM deleted)
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''gct_parametros'', ISNULL(@id, 0), @op, SYSTEM_USER, N''rrhh'')
        END' 
GO
ALTER TABLE [rrhh].[gct_parametros] ENABLE TRIGGER [tr_gct_parametros_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[TR_gct_parametros_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[TR_gct_parametros_modified_at] ON [rrhh].[gct_parametros] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [rrhh].[gct_parametros] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [rrhh].[gct_parametros] ENABLE TRIGGER [TR_gct_parametros_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[trg_audit_rrhh_gct_parametros]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_rrhh_gct_parametros] ON [rrhh].[gct_parametros]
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
                    ''rrhh.gct_parametros'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [rrhh].[gct_parametros] ENABLE TRIGGER [trg_audit_rrhh_gct_parametros]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[gct_personal]') AND type in (N'U'))
BEGIN
CREATE TABLE [rrhh].[gct_personal](
	[id] [uniqueidentifier] NOT NULL,
	[staff_id] [uniqueidentifier] NULL,
	[nombre] [nvarchar](150) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[es_directo] [bit] NULL,
	[es_indirecto] [bit] NULL,
	[sueldo_bruto_anual] [decimal](12, 2) NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[coste_formacion_anual] [decimal](12, 2) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[gct_personal]') AND name = N'IX_gct_personal_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_gct_personal_company_id_fk] ON [rrhh].[gct_personal]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[gct_personal]') AND name = N'IX_gct_personal_staff_id')
CREATE NONCLUSTERED INDEX [IX_gct_personal_staff_id] ON [rrhh].[gct_personal]
(
	[staff_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__gct_personal__id__3B60C8C7]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[gct_personal] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__gct_perso__es_di__3D491139]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[gct_personal] ADD  DEFAULT ((0)) FOR [es_directo]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__gct_perso__es_in__3E3D3572]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[gct_personal] ADD  DEFAULT ((0)) FOR [es_indirecto]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__gct_perso__sueld__3F3159AB]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[gct_personal] ADD  DEFAULT ((36000.00)) FOR [sueldo_bruto_anual]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__gct_perso__is_ac__40257DE4]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[gct_personal] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__gct_perso__creat__4119A21D]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[gct_personal] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__gct_perso__coste__1A1FD08D]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[gct_personal] ADD  DEFAULT ((0.00)) FOR [coste_formacion_anual]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__gct_perso__creat__5F3676EE]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[gct_personal] ADD  DEFAULT (suser_sname()) FOR [created_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__gct_perso__modif__088E5D93]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[gct_personal] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__gct_perso__modif__611EBF60]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[gct_personal] ADD  DEFAULT (suser_sname()) FOR [modified_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__gct_perso__is_de__207C8C6B]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[gct_personal] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK__gct_perso__staff__3C54ED00]') AND parent_object_id = OBJECT_ID(N'[rrhh].[gct_personal]'))
ALTER TABLE [rrhh].[gct_personal]  WITH CHECK ADD FOREIGN KEY([staff_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_gct_personal_company_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[gct_personal]'))
ALTER TABLE [rrhh].[gct_personal]  WITH CHECK ADD  CONSTRAINT [FK_gct_personal_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_gct_personal_company_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[gct_personal]'))
ALTER TABLE [rrhh].[gct_personal] CHECK CONSTRAINT [FK_gct_personal_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_gct_personal_formacion_positivo]') AND parent_object_id = OBJECT_ID(N'[rrhh].[gct_personal]'))
ALTER TABLE [rrhh].[gct_personal]  WITH CHECK ADD  CONSTRAINT [ck_gct_personal_formacion_positivo] CHECK  (([coste_formacion_anual]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_gct_personal_formacion_positivo]') AND parent_object_id = OBJECT_ID(N'[rrhh].[gct_personal]'))
ALTER TABLE [rrhh].[gct_personal] CHECK CONSTRAINT [ck_gct_personal_formacion_positivo]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[tr_gct_personal_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[tr_gct_personal_audit] ON [rrhh].[gct_personal]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''gct_personal'', @id, @op, SYSTEM_USER, N''rrhh'')
        END' 
GO
ALTER TABLE [rrhh].[gct_personal] ENABLE TRIGGER [tr_gct_personal_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[TR_gct_personal_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[TR_gct_personal_modified_at] ON [rrhh].[gct_personal] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [rrhh].[gct_personal] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [rrhh].[gct_personal] ENABLE TRIGGER [TR_gct_personal_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[trg_audit_rrhh_gct_personal]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_rrhh_gct_personal] ON [rrhh].[gct_personal]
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
                    ''rrhh.gct_personal'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [rrhh].[gct_personal] ENABLE TRIGGER [trg_audit_rrhh_gct_personal]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[iluo_matrix]') AND type in (N'U'))
BEGIN
CREATE TABLE [rrhh].[iluo_matrix](
	[id] [uniqueidentifier] NOT NULL,
	[staff_id] [uniqueidentifier] NOT NULL,
	[skill_id] [uniqueidentifier] NOT NULL,
	[iluo_level] [char](1) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[certified_date] [date] NULL,
	[certified_by] [uniqueidentifier] NULL,
	[expiry_date] [date] NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[modified_at] [datetime2](7) NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[staff_id] ASC,
	[skill_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[iluo_matrix]') AND name = N'IX_iluo_matrix_certified_by')
CREATE NONCLUSTERED INDEX [IX_iluo_matrix_certified_by] ON [rrhh].[iluo_matrix]
(
	[certified_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[iluo_matrix]') AND name = N'IX_iluo_matrix_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_iluo_matrix_company_id_fk] ON [rrhh].[iluo_matrix]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[iluo_matrix]') AND name = N'IX_iluo_matrix_skill_id')
CREATE NONCLUSTERED INDEX [IX_iluo_matrix_skill_id] ON [rrhh].[iluo_matrix]
(
	[skill_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__iluo_matrix__id__01342732]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[iluo_matrix] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__iluo_matr__is_ac__05F8DC4F]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[iluo_matrix] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__iluo_matr__creat__06ED0088]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[iluo_matrix] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__iluo_matr__modif__07E124C1]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[iluo_matrix] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__iluo_matr__is_de__2170B0A4]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[iluo_matrix] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK__iluo_matr__certi__0504B816]') AND parent_object_id = OBJECT_ID(N'[rrhh].[iluo_matrix]'))
ALTER TABLE [rrhh].[iluo_matrix]  WITH CHECK ADD FOREIGN KEY([certified_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK__iluo_matr__skill__031C6FA4]') AND parent_object_id = OBJECT_ID(N'[rrhh].[iluo_matrix]'))
ALTER TABLE [rrhh].[iluo_matrix]  WITH CHECK ADD FOREIGN KEY([skill_id])
REFERENCES [rrhh].[skill_categories] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK__iluo_matr__staff__02284B6B]') AND parent_object_id = OBJECT_ID(N'[rrhh].[iluo_matrix]'))
ALTER TABLE [rrhh].[iluo_matrix]  WITH CHECK ADD FOREIGN KEY([staff_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_iluo_matrix_company_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[iluo_matrix]'))
ALTER TABLE [rrhh].[iluo_matrix]  WITH CHECK ADD  CONSTRAINT [FK_iluo_matrix_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_iluo_matrix_company_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[iluo_matrix]'))
ALTER TABLE [rrhh].[iluo_matrix] CHECK CONSTRAINT [FK_iluo_matrix_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK__iluo_matr__iluo___041093DD]') AND parent_object_id = OBJECT_ID(N'[rrhh].[iluo_matrix]'))
ALTER TABLE [rrhh].[iluo_matrix]  WITH CHECK ADD CHECK  (([iluo_level]='O' OR [iluo_level]='U' OR [iluo_level]='L' OR [iluo_level]='I'))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[tr_iluo_matrix_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[tr_iluo_matrix_audit] ON [rrhh].[iluo_matrix]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''iluo_matrix'', @id, @op, SYSTEM_USER, N''rrhh'')
        END' 
GO
ALTER TABLE [rrhh].[iluo_matrix] ENABLE TRIGGER [tr_iluo_matrix_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[TR_iluo_matrix_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[TR_iluo_matrix_modified_at] ON [rrhh].[iluo_matrix] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [rrhh].[iluo_matrix] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [rrhh].[iluo_matrix] ENABLE TRIGGER [TR_iluo_matrix_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[trg_audit_rrhh_iluo_matrix]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_rrhh_iluo_matrix] ON [rrhh].[iluo_matrix]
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
                    ''rrhh.iluo_matrix'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [rrhh].[iluo_matrix] ENABLE TRIGGER [trg_audit_rrhh_iluo_matrix]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[iluo_qualifications]') AND type in (N'U'))
BEGIN
CREATE TABLE [rrhh].[iluo_qualifications](
	[id] [uniqueidentifier] NOT NULL,
	[staff_id] [uniqueidentifier] NOT NULL,
	[phase_type_id] [uniqueidentifier] NOT NULL,
	[level] [char](1) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[required_level] [char](1) COLLATE Modern_Spanish_CI_AS NULL,
	[certified_by] [uniqueidentifier] NULL,
	[certified_at] [date] NOT NULL,
	[expiry_date] [date] NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [PK_iluo_qualifications] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_iluo_qual_staff_phase] UNIQUE NONCLUSTERED 
(
	[staff_id] ASC,
	[phase_type_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[iluo_qualifications]') AND name = N'IX_iluo_qual_phase_type')
CREATE NONCLUSTERED INDEX [IX_iluo_qual_phase_type] ON [rrhh].[iluo_qualifications]
(
	[phase_type_id] ASC,
	[level] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[iluo_qualifications]') AND name = N'IX_iluo_qual_staff_active')
CREATE NONCLUSTERED INDEX [IX_iluo_qual_staff_active] ON [rrhh].[iluo_qualifications]
(
	[staff_id] ASC,
	[is_active] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[iluo_qualifications]') AND name = N'IX_iluo_qualifications_certified_by')
CREATE NONCLUSTERED INDEX [IX_iluo_qualifications_certified_by] ON [rrhh].[iluo_qualifications]
(
	[certified_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[iluo_qualifications]') AND name = N'IX_iluo_qualifications_company_id')
CREATE NONCLUSTERED INDEX [IX_iluo_qualifications_company_id] ON [rrhh].[iluo_qualifications]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__iluo_qualifi__id__7FF5EA36]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[iluo_qualifications] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__iluo_qual__certi__00EA0E6F]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[iluo_qualifications] ADD  DEFAULT (CONVERT([date],sysdatetime())) FOR [certified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__iluo_qual__is_ac__01DE32A8]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[iluo_qualifications] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__iluo_qual__creat__02D256E1]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[iluo_qualifications] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__iluo_qual__modif__03C67B1A]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[iluo_qualifications] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__iluo_qual__is_de__2264D4DD]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[iluo_qualifications] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_iluo_qual_certified_by]') AND parent_object_id = OBJECT_ID(N'[rrhh].[iluo_qualifications]'))
ALTER TABLE [rrhh].[iluo_qualifications]  WITH CHECK ADD  CONSTRAINT [FK_iluo_qual_certified_by] FOREIGN KEY([certified_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_iluo_qual_certified_by]') AND parent_object_id = OBJECT_ID(N'[rrhh].[iluo_qualifications]'))
ALTER TABLE [rrhh].[iluo_qualifications] CHECK CONSTRAINT [FK_iluo_qual_certified_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_iluo_qual_phase_type]') AND parent_object_id = OBJECT_ID(N'[rrhh].[iluo_qualifications]'))
ALTER TABLE [rrhh].[iluo_qualifications]  WITH CHECK ADD  CONSTRAINT [FK_iluo_qual_phase_type] FOREIGN KEY([phase_type_id])
REFERENCES [master].[manufacturing_phase_types] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_iluo_qual_phase_type]') AND parent_object_id = OBJECT_ID(N'[rrhh].[iluo_qualifications]'))
ALTER TABLE [rrhh].[iluo_qualifications] CHECK CONSTRAINT [FK_iluo_qual_phase_type]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_iluo_qual_staff]') AND parent_object_id = OBJECT_ID(N'[rrhh].[iluo_qualifications]'))
ALTER TABLE [rrhh].[iluo_qualifications]  WITH CHECK ADD  CONSTRAINT [FK_iluo_qual_staff] FOREIGN KEY([staff_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_iluo_qual_staff]') AND parent_object_id = OBJECT_ID(N'[rrhh].[iluo_qualifications]'))
ALTER TABLE [rrhh].[iluo_qualifications] CHECK CONSTRAINT [FK_iluo_qual_staff]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_rrhh_iluo_qualifications_company]') AND parent_object_id = OBJECT_ID(N'[rrhh].[iluo_qualifications]'))
ALTER TABLE [rrhh].[iluo_qualifications]  WITH CHECK ADD  CONSTRAINT [FK_rrhh_iluo_qualifications_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_rrhh_iluo_qualifications_company]') AND parent_object_id = OBJECT_ID(N'[rrhh].[iluo_qualifications]'))
ALTER TABLE [rrhh].[iluo_qualifications] CHECK CONSTRAINT [FK_rrhh_iluo_qualifications_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_iluo_qual_expiry]') AND parent_object_id = OBJECT_ID(N'[rrhh].[iluo_qualifications]'))
ALTER TABLE [rrhh].[iluo_qualifications]  WITH CHECK ADD  CONSTRAINT [CK_iluo_qual_expiry] CHECK  (([expiry_date] IS NULL OR [expiry_date]>[certified_at]))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_iluo_qual_expiry]') AND parent_object_id = OBJECT_ID(N'[rrhh].[iluo_qualifications]'))
ALTER TABLE [rrhh].[iluo_qualifications] CHECK CONSTRAINT [CK_iluo_qual_expiry]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_iluo_qual_level]') AND parent_object_id = OBJECT_ID(N'[rrhh].[iluo_qualifications]'))
ALTER TABLE [rrhh].[iluo_qualifications]  WITH CHECK ADD  CONSTRAINT [CK_iluo_qual_level] CHECK  (([level]='O' OR [level]='U' OR [level]='L' OR [level]='I'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_iluo_qual_level]') AND parent_object_id = OBJECT_ID(N'[rrhh].[iluo_qualifications]'))
ALTER TABLE [rrhh].[iluo_qualifications] CHECK CONSTRAINT [CK_iluo_qual_level]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_iluo_qual_required_level]') AND parent_object_id = OBJECT_ID(N'[rrhh].[iluo_qualifications]'))
ALTER TABLE [rrhh].[iluo_qualifications]  WITH CHECK ADD  CONSTRAINT [CK_iluo_qual_required_level] CHECK  (([required_level] IS NULL OR ([required_level]='O' OR [required_level]='U' OR [required_level]='L' OR [required_level]='I')))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_iluo_qual_required_level]') AND parent_object_id = OBJECT_ID(N'[rrhh].[iluo_qualifications]'))
ALTER TABLE [rrhh].[iluo_qualifications] CHECK CONSTRAINT [CK_iluo_qual_required_level]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[TR_iluo_qual_auto_badge]'))
EXEC dbo.sp_executesql @statement = N'
CREATE TRIGGER [rrhh].[TR_iluo_qual_auto_badge]
ON [rrhh].[iluo_qualifications]
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @badge_id UNIQUEIDENTIFIER;
    SELECT @badge_id = id FROM rrhh.reputation_badges WHERE badge_code=''PGO-MENTOR'' AND is_active=1;
    IF @badge_id IS NULL RETURN;
    DECLARE @staff_id UNIQUEIDENTIFIER, @company_id UNIQUEIDENTIFIER, @o_count INT;
    DECLARE cand_cur CURSOR LOCAL FAST_FORWARD FOR
        SELECT DISTINCT i.staff_id, s.company_id
        FROM inserted i INNER JOIN box00_adn.staff s ON s.id=i.staff_id
        WHERE i.level=''O'' AND i.is_active=1;
    OPEN cand_cur;
    FETCH NEXT FROM cand_cur INTO @staff_id, @company_id;
    WHILE @@FETCH_STATUS=0
    BEGIN
        SELECT @o_count=COUNT(*) FROM rrhh.iluo_qualifications WHERE staff_id=@staff_id AND level=''O'' AND is_active=1;
        IF @o_count>=5 AND NOT EXISTS (SELECT 1 FROM rrhh.staff_badges WHERE staff_id=@staff_id AND badge_id=@badge_id AND is_active=1)
        BEGIN
            INSERT INTO rrhh.staff_badges (staff_id,badge_id,awarded_at,award_context,related_entity_type,company_id,is_active)
            VALUES (@staff_id,@badge_id,SYSDATETIME(),N''Auto: nivel O en ''+CAST(@o_count AS NVARCHAR)+N'' fases'',''iluo_qualifications'',@company_id,1);
        END;
        FETCH NEXT FROM cand_cur INTO @staff_id, @company_id;
    END;
    CLOSE cand_cur; DEALLOCATE cand_cur;
END' 
GO
ALTER TABLE [rrhh].[iluo_qualifications] ENABLE TRIGGER [TR_iluo_qual_auto_badge]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[tr_iluo_qualifications_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[tr_iluo_qualifications_audit] ON [rrhh].[iluo_qualifications]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''iluo_qualifications'', @id, @op, SYSTEM_USER, N''rrhh'')
        END' 
GO
ALTER TABLE [rrhh].[iluo_qualifications] ENABLE TRIGGER [tr_iluo_qualifications_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[TR_iluo_qualifications_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[TR_iluo_qualifications_modified_at] ON [rrhh].[iluo_qualifications] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [rrhh].[iluo_qualifications] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [rrhh].[iluo_qualifications] ENABLE TRIGGER [TR_iluo_qualifications_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[trg_audit_rrhh_iluo_qualifications]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_rrhh_iluo_qualifications] ON [rrhh].[iluo_qualifications]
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
                    ''rrhh.iluo_qualifications'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [rrhh].[iluo_qualifications] ENABLE TRIGGER [trg_audit_rrhh_iluo_qualifications]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[knowledge_transfer_requirements]') AND type in (N'U'))
BEGIN
CREATE TABLE [rrhh].[knowledge_transfer_requirements](
	[id] [uniqueidentifier] NOT NULL,
	[departing_staff_id] [uniqueidentifier] NOT NULL,
	[skill_id] [uniqueidentifier] NOT NULL,
	[iluo_level_to_transfer] [char](1) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[successor_staff_id] [uniqueidentifier] NULL,
	[status] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[target_date] [date] NULL,
	[validated_by] [uniqueidentifier] NULL,
	[validated_at] [datetime2](3) NULL,
	[waiver_reason] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[waived_by] [uniqueidentifier] NULL,
	[notes] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[modified_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_knowledge_transfer] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_kt_departing_skill] UNIQUE NONCLUSTERED 
(
	[departing_staff_id] ASC,
	[skill_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[knowledge_transfer_requirements]') AND name = N'idx_FK_rrhh_knowledge_transfer_requirements_company')
CREATE NONCLUSTERED INDEX [idx_FK_rrhh_knowledge_transfer_requirements_company] ON [rrhh].[knowledge_transfer_requirements]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[knowledge_transfer_requirements]') AND name = N'IX_knowledge_transfer_requirements_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_knowledge_transfer_requirements_created_by_fk] ON [rrhh].[knowledge_transfer_requirements]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[knowledge_transfer_requirements]') AND name = N'IX_knowledge_transfer_requirements_skill_id')
CREATE NONCLUSTERED INDEX [IX_knowledge_transfer_requirements_skill_id] ON [rrhh].[knowledge_transfer_requirements]
(
	[skill_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[knowledge_transfer_requirements]') AND name = N'IX_knowledge_transfer_requirements_validated_by')
CREATE NONCLUSTERED INDEX [IX_knowledge_transfer_requirements_validated_by] ON [rrhh].[knowledge_transfer_requirements]
(
	[validated_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[knowledge_transfer_requirements]') AND name = N'IX_knowledge_transfer_requirements_waived_by')
CREATE NONCLUSTERED INDEX [IX_knowledge_transfer_requirements_waived_by] ON [rrhh].[knowledge_transfer_requirements]
(
	[waived_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[knowledge_transfer_requirements]') AND name = N'ix_kt_departing')
CREATE NONCLUSTERED INDEX [ix_kt_departing] ON [rrhh].[knowledge_transfer_requirements]
(
	[departing_staff_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[knowledge_transfer_requirements]') AND name = N'ix_kt_status')
CREATE NONCLUSTERED INDEX [ix_kt_status] ON [rrhh].[knowledge_transfer_requirements]
(
	[status] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[knowledge_transfer_requirements]') AND name = N'ix_kt_successor')
CREATE NONCLUSTERED INDEX [ix_kt_successor] ON [rrhh].[knowledge_transfer_requirements]
(
	[successor_staff_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[knowledge_transfer_requirements]') AND name = N'ix_kt_target_date')
CREATE NONCLUSTERED INDEX [ix_kt_target_date] ON [rrhh].[knowledge_transfer_requirements]
(
	[target_date] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__knowledge_tr__id__4A03EDD9]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[knowledge_transfer_requirements] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__knowledge__statu__4AF81212]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[knowledge_transfer_requirements] ADD  DEFAULT ('pending') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__knowledge__creat__4BEC364B]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[knowledge_transfer_requirements] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__knowledge__modif__4CE05A84]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[knowledge_transfer_requirements] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__knowledge__is_ac__4DD47EBD]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[knowledge_transfer_requirements] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__knowledge__is_de__2358F916]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[knowledge_transfer_requirements] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_knowledge_transfer_requirements_created_by]') AND parent_object_id = OBJECT_ID(N'[rrhh].[knowledge_transfer_requirements]'))
ALTER TABLE [rrhh].[knowledge_transfer_requirements]  WITH CHECK ADD  CONSTRAINT [FK_knowledge_transfer_requirements_created_by] FOREIGN KEY([created_by])
REFERENCES [dome_iam].[users] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_knowledge_transfer_requirements_created_by]') AND parent_object_id = OBJECT_ID(N'[rrhh].[knowledge_transfer_requirements]'))
ALTER TABLE [rrhh].[knowledge_transfer_requirements] CHECK CONSTRAINT [FK_knowledge_transfer_requirements_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[fk_kt_departing]') AND parent_object_id = OBJECT_ID(N'[rrhh].[knowledge_transfer_requirements]'))
ALTER TABLE [rrhh].[knowledge_transfer_requirements]  WITH CHECK ADD  CONSTRAINT [fk_kt_departing] FOREIGN KEY([departing_staff_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[fk_kt_departing]') AND parent_object_id = OBJECT_ID(N'[rrhh].[knowledge_transfer_requirements]'))
ALTER TABLE [rrhh].[knowledge_transfer_requirements] CHECK CONSTRAINT [fk_kt_departing]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[fk_kt_skill]') AND parent_object_id = OBJECT_ID(N'[rrhh].[knowledge_transfer_requirements]'))
ALTER TABLE [rrhh].[knowledge_transfer_requirements]  WITH CHECK ADD  CONSTRAINT [fk_kt_skill] FOREIGN KEY([skill_id])
REFERENCES [rrhh].[skill_categories] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[fk_kt_skill]') AND parent_object_id = OBJECT_ID(N'[rrhh].[knowledge_transfer_requirements]'))
ALTER TABLE [rrhh].[knowledge_transfer_requirements] CHECK CONSTRAINT [fk_kt_skill]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[fk_kt_successor]') AND parent_object_id = OBJECT_ID(N'[rrhh].[knowledge_transfer_requirements]'))
ALTER TABLE [rrhh].[knowledge_transfer_requirements]  WITH CHECK ADD  CONSTRAINT [fk_kt_successor] FOREIGN KEY([successor_staff_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[fk_kt_successor]') AND parent_object_id = OBJECT_ID(N'[rrhh].[knowledge_transfer_requirements]'))
ALTER TABLE [rrhh].[knowledge_transfer_requirements] CHECK CONSTRAINT [fk_kt_successor]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[fk_kt_validated_by]') AND parent_object_id = OBJECT_ID(N'[rrhh].[knowledge_transfer_requirements]'))
ALTER TABLE [rrhh].[knowledge_transfer_requirements]  WITH CHECK ADD  CONSTRAINT [fk_kt_validated_by] FOREIGN KEY([validated_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[fk_kt_validated_by]') AND parent_object_id = OBJECT_ID(N'[rrhh].[knowledge_transfer_requirements]'))
ALTER TABLE [rrhh].[knowledge_transfer_requirements] CHECK CONSTRAINT [fk_kt_validated_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[fk_kt_waived_by]') AND parent_object_id = OBJECT_ID(N'[rrhh].[knowledge_transfer_requirements]'))
ALTER TABLE [rrhh].[knowledge_transfer_requirements]  WITH CHECK ADD  CONSTRAINT [fk_kt_waived_by] FOREIGN KEY([waived_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[fk_kt_waived_by]') AND parent_object_id = OBJECT_ID(N'[rrhh].[knowledge_transfer_requirements]'))
ALTER TABLE [rrhh].[knowledge_transfer_requirements] CHECK CONSTRAINT [fk_kt_waived_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_rrhh_knowledge_transfer_requirements_company]') AND parent_object_id = OBJECT_ID(N'[rrhh].[knowledge_transfer_requirements]'))
ALTER TABLE [rrhh].[knowledge_transfer_requirements]  WITH CHECK ADD  CONSTRAINT [FK_rrhh_knowledge_transfer_requirements_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_rrhh_knowledge_transfer_requirements_company]') AND parent_object_id = OBJECT_ID(N'[rrhh].[knowledge_transfer_requirements]'))
ALTER TABLE [rrhh].[knowledge_transfer_requirements] CHECK CONSTRAINT [FK_rrhh_knowledge_transfer_requirements_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_kt_iluo_level]') AND parent_object_id = OBJECT_ID(N'[rrhh].[knowledge_transfer_requirements]'))
ALTER TABLE [rrhh].[knowledge_transfer_requirements]  WITH CHECK ADD  CONSTRAINT [ck_kt_iluo_level] CHECK  (([iluo_level_to_transfer]='O' OR [iluo_level_to_transfer]='U'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_kt_iluo_level]') AND parent_object_id = OBJECT_ID(N'[rrhh].[knowledge_transfer_requirements]'))
ALTER TABLE [rrhh].[knowledge_transfer_requirements] CHECK CONSTRAINT [ck_kt_iluo_level]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_kt_status]') AND parent_object_id = OBJECT_ID(N'[rrhh].[knowledge_transfer_requirements]'))
ALTER TABLE [rrhh].[knowledge_transfer_requirements]  WITH CHECK ADD  CONSTRAINT [ck_kt_status] CHECK  (([status]='waived' OR [status]='validated' OR [status]='in_progress' OR [status]='successor_assigned' OR [status]='pending'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_kt_status]') AND parent_object_id = OBJECT_ID(N'[rrhh].[knowledge_transfer_requirements]'))
ALTER TABLE [rrhh].[knowledge_transfer_requirements] CHECK CONSTRAINT [ck_kt_status]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[tr_knowledge_transfer_requirements_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[tr_knowledge_transfer_requirements_audit] ON [rrhh].[knowledge_transfer_requirements]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''knowledge_transfer_requirements'', @id, @op, SYSTEM_USER, N''rrhh'')
        END' 
GO
ALTER TABLE [rrhh].[knowledge_transfer_requirements] ENABLE TRIGGER [tr_knowledge_transfer_requirements_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[TR_knowledge_transfer_requirements_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[TR_knowledge_transfer_requirements_modified_at] ON [rrhh].[knowledge_transfer_requirements] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [rrhh].[knowledge_transfer_requirements] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [rrhh].[knowledge_transfer_requirements] ENABLE TRIGGER [TR_knowledge_transfer_requirements_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[trg_audit_rrhh_knowledge_transfer_requirements]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_rrhh_knowledge_transfer_requirements] ON [rrhh].[knowledge_transfer_requirements]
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
                    ''rrhh.knowledge_transfer_requirements'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [rrhh].[knowledge_transfer_requirements] ENABLE TRIGGER [trg_audit_rrhh_knowledge_transfer_requirements]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[knowledge_transfer_sessions]') AND type in (N'U'))
BEGIN
CREATE TABLE [rrhh].[knowledge_transfer_sessions](
	[id] [uniqueidentifier] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[mentor_id] [uniqueidentifier] NOT NULL,
	[mentee_id] [uniqueidentifier] NOT NULL,
	[topic] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[domain] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[session_date] [date] NOT NULL,
	[duration_min] [int] NOT NULL,
	[content_summary] [nvarchar](2000) COLLATE Modern_Spanish_CI_AS NULL,
	[key_insights] [nvarchar](2000) COLLATE Modern_Spanish_CI_AS NULL,
	[materials_url] [varchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[video_url] [varchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[completion_pct] [decimal](5, 2) NOT NULL,
	[mentee_rating] [int] NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [PK_knowledge_transfer_sessions] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[knowledge_transfer_sessions]') AND name = N'idx_FK_knowledge_transfer_sessions_company_id')
CREATE NONCLUSTERED INDEX [idx_FK_knowledge_transfer_sessions_company_id] ON [rrhh].[knowledge_transfer_sessions]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[knowledge_transfer_sessions]') AND name = N'IX_kts_mentee')
CREATE NONCLUSTERED INDEX [IX_kts_mentee] ON [rrhh].[knowledge_transfer_sessions]
(
	[mentee_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[knowledge_transfer_sessions]') AND name = N'IX_kts_mentor')
CREATE NONCLUSTERED INDEX [IX_kts_mentor] ON [rrhh].[knowledge_transfer_sessions]
(
	[mentor_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__knowledge_tr__id__52CFD4B2]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[knowledge_transfer_sessions] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__knowledge__domai__53C3F8EB]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[knowledge_transfer_sessions] ADD  DEFAULT ('GENERAL') FOR [domain]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__knowledge__compl__56A06596]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[knowledge_transfer_sessions] ADD  DEFAULT ((0)) FOR [completion_pct]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__knowledge__statu__597CD241]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[knowledge_transfer_sessions] ADD  DEFAULT ('SCHEDULED') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__knowledge__creat__5B651AB3]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[knowledge_transfer_sessions] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__knowledge__modif__641BF2F3]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[knowledge_transfer_sessions] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__knowledge__is_de__244D1D4F]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[knowledge_transfer_sessions] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_knowledge_transfer_sessions_company_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[knowledge_transfer_sessions]'))
ALTER TABLE [rrhh].[knowledge_transfer_sessions]  WITH CHECK ADD  CONSTRAINT [FK_knowledge_transfer_sessions_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_knowledge_transfer_sessions_company_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[knowledge_transfer_sessions]'))
ALTER TABLE [rrhh].[knowledge_transfer_sessions] CHECK CONSTRAINT [FK_knowledge_transfer_sessions_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_knowledge_transfer_sessions_mentee_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[knowledge_transfer_sessions]'))
ALTER TABLE [rrhh].[knowledge_transfer_sessions]  WITH CHECK ADD  CONSTRAINT [FK_knowledge_transfer_sessions_mentee_id] FOREIGN KEY([mentee_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_knowledge_transfer_sessions_mentee_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[knowledge_transfer_sessions]'))
ALTER TABLE [rrhh].[knowledge_transfer_sessions] CHECK CONSTRAINT [FK_knowledge_transfer_sessions_mentee_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_knowledge_transfer_sessions_mentor_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[knowledge_transfer_sessions]'))
ALTER TABLE [rrhh].[knowledge_transfer_sessions]  WITH CHECK ADD  CONSTRAINT [FK_knowledge_transfer_sessions_mentor_id] FOREIGN KEY([mentor_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_knowledge_transfer_sessions_mentor_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[knowledge_transfer_sessions]'))
ALTER TABLE [rrhh].[knowledge_transfer_sessions] CHECK CONSTRAINT [FK_knowledge_transfer_sessions_mentor_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK__knowledge__compl__579489CF]') AND parent_object_id = OBJECT_ID(N'[rrhh].[knowledge_transfer_sessions]'))
ALTER TABLE [rrhh].[knowledge_transfer_sessions]  WITH CHECK ADD CHECK  (([completion_pct]>=(0) AND [completion_pct]<=(100)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK__knowledge__domai__54B81D24]') AND parent_object_id = OBJECT_ID(N'[rrhh].[knowledge_transfer_sessions]'))
ALTER TABLE [rrhh].[knowledge_transfer_sessions]  WITH CHECK ADD CHECK  (([domain]='SEGURIDAD' OR [domain]='LOGISTICA' OR [domain]='MANTENIMIENTO' OR [domain]='CNC' OR [domain]='METROLOGIA' OR [domain]='CALIDAD' OR [domain]='PRENSAS' OR [domain]='MATRICERIA' OR [domain]='GENERAL'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK__knowledge__durat__55AC415D]') AND parent_object_id = OBJECT_ID(N'[rrhh].[knowledge_transfer_sessions]'))
ALTER TABLE [rrhh].[knowledge_transfer_sessions]  WITH CHECK ADD CHECK  (([duration_min]>(0)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK__knowledge__mente__5888AE08]') AND parent_object_id = OBJECT_ID(N'[rrhh].[knowledge_transfer_sessions]'))
ALTER TABLE [rrhh].[knowledge_transfer_sessions]  WITH CHECK ADD CHECK  (([mentee_rating] IS NULL OR [mentee_rating]>=(1) AND [mentee_rating]<=(5)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK__knowledge__statu__5A70F67A]') AND parent_object_id = OBJECT_ID(N'[rrhh].[knowledge_transfer_sessions]'))
ALTER TABLE [rrhh].[knowledge_transfer_sessions]  WITH CHECK ADD CHECK  (([status]='CANCELLED' OR [status]='COMPLETED' OR [status]='IN_PROGRESS' OR [status]='SCHEDULED'))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[tr_knowledge_transfer_sessions_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[tr_knowledge_transfer_sessions_audit] ON [rrhh].[knowledge_transfer_sessions]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''knowledge_transfer_sessions'', @id, @op, SYSTEM_USER, N''rrhh'')
        END' 
GO
ALTER TABLE [rrhh].[knowledge_transfer_sessions] ENABLE TRIGGER [tr_knowledge_transfer_sessions_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[TR_knowledge_transfer_sessions_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[TR_knowledge_transfer_sessions_modified_at] ON [rrhh].[knowledge_transfer_sessions] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [rrhh].[knowledge_transfer_sessions] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [rrhh].[knowledge_transfer_sessions] ENABLE TRIGGER [TR_knowledge_transfer_sessions_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[trg_audit_rrhh_knowledge_transfer_sessions]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_rrhh_knowledge_transfer_sessions] ON [rrhh].[knowledge_transfer_sessions]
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
                    ''rrhh.knowledge_transfer_sessions'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [rrhh].[knowledge_transfer_sessions] ENABLE TRIGGER [trg_audit_rrhh_knowledge_transfer_sessions]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[machine_iluo_requirements]') AND type in (N'U'))
BEGIN
CREATE TABLE [rrhh].[machine_iluo_requirements](
	[id] [uniqueidentifier] NOT NULL,
	[press_line_id] [uniqueidentifier] NOT NULL,
	[skill_id] [uniqueidentifier] NOT NULL,
	[required_iluo_level] [char](1) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[die_id] [uniqueidentifier] NULL,
	[restriction_reason] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[valid_from] [date] NOT NULL,
	[valid_to] [date] NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[modified_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
	[machine_id] [uniqueidentifier] NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_machine_iluo_req] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[machine_iluo_requirements]') AND name = N'idx_FK_rrhh_machine_iluo_requirements_company')
CREATE NONCLUSTERED INDEX [idx_FK_rrhh_machine_iluo_requirements_company] ON [rrhh].[machine_iluo_requirements]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[machine_iluo_requirements]') AND name = N'ix_machine_iluo_active')
CREATE NONCLUSTERED INDEX [ix_machine_iluo_active] ON [rrhh].[machine_iluo_requirements]
(
	[is_active] ASC,
	[valid_from] ASC,
	[valid_to] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[machine_iluo_requirements]') AND name = N'ix_machine_iluo_die')
CREATE NONCLUSTERED INDEX [ix_machine_iluo_die] ON [rrhh].[machine_iluo_requirements]
(
	[die_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[machine_iluo_requirements]') AND name = N'ix_machine_iluo_press')
CREATE NONCLUSTERED INDEX [ix_machine_iluo_press] ON [rrhh].[machine_iluo_requirements]
(
	[press_line_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[machine_iluo_requirements]') AND name = N'IX_machine_iluo_requirements_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_machine_iluo_requirements_created_by_fk] ON [rrhh].[machine_iluo_requirements]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[machine_iluo_requirements]') AND name = N'IX_machine_iluo_requirements_machine_id')
CREATE NONCLUSTERED INDEX [IX_machine_iluo_requirements_machine_id] ON [rrhh].[machine_iluo_requirements]
(
	[machine_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[machine_iluo_requirements]') AND name = N'ix_machine_iluo_skill')
CREATE NONCLUSTERED INDEX [ix_machine_iluo_skill] ON [rrhh].[machine_iluo_requirements]
(
	[skill_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[machine_iluo_requirements]') AND name = N'uq_machine_iluo_die')
CREATE UNIQUE NONCLUSTERED INDEX [uq_machine_iluo_die] ON [rrhh].[machine_iluo_requirements]
(
	[press_line_id] ASC,
	[skill_id] ASC,
	[die_id] ASC
)
WHERE ([die_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[machine_iluo_requirements]') AND name = N'uq_machine_iluo_whole')
CREATE UNIQUE NONCLUSTERED INDEX [uq_machine_iluo_whole] ON [rrhh].[machine_iluo_requirements]
(
	[press_line_id] ASC,
	[skill_id] ASC
)
WHERE ([die_id] IS NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__machine_iluo__id__28A2FA0E]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[machine_iluo_requirements] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__machine_i__valid__29971E47]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[machine_iluo_requirements] ADD  DEFAULT (CONVERT([date],sysdatetime())) FOR [valid_from]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__machine_i__creat__2A8B4280]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[machine_iluo_requirements] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__machine_i__modif__2B7F66B9]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[machine_iluo_requirements] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__machine_i__is_ac__2C738AF2]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[machine_iluo_requirements] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__machine_i__is_de__25414188]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[machine_iluo_requirements] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[fk_machine_iluo_die]') AND parent_object_id = OBJECT_ID(N'[rrhh].[machine_iluo_requirements]'))
ALTER TABLE [rrhh].[machine_iluo_requirements]  WITH CHECK ADD  CONSTRAINT [fk_machine_iluo_die] FOREIGN KEY([die_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[fk_machine_iluo_die]') AND parent_object_id = OBJECT_ID(N'[rrhh].[machine_iluo_requirements]'))
ALTER TABLE [rrhh].[machine_iluo_requirements] CHECK CONSTRAINT [fk_machine_iluo_die]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[fk_machine_iluo_press]') AND parent_object_id = OBJECT_ID(N'[rrhh].[machine_iluo_requirements]'))
ALTER TABLE [rrhh].[machine_iluo_requirements]  WITH CHECK ADD  CONSTRAINT [fk_machine_iluo_press] FOREIGN KEY([press_line_id])
REFERENCES [engineering].[press_lines] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[fk_machine_iluo_press]') AND parent_object_id = OBJECT_ID(N'[rrhh].[machine_iluo_requirements]'))
ALTER TABLE [rrhh].[machine_iluo_requirements] CHECK CONSTRAINT [fk_machine_iluo_press]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_machine_iluo_requirements_created_by]') AND parent_object_id = OBJECT_ID(N'[rrhh].[machine_iluo_requirements]'))
ALTER TABLE [rrhh].[machine_iluo_requirements]  WITH CHECK ADD  CONSTRAINT [FK_machine_iluo_requirements_created_by] FOREIGN KEY([created_by])
REFERENCES [dome_iam].[users] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_machine_iluo_requirements_created_by]') AND parent_object_id = OBJECT_ID(N'[rrhh].[machine_iluo_requirements]'))
ALTER TABLE [rrhh].[machine_iluo_requirements] CHECK CONSTRAINT [FK_machine_iluo_requirements_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[fk_machine_iluo_skill]') AND parent_object_id = OBJECT_ID(N'[rrhh].[machine_iluo_requirements]'))
ALTER TABLE [rrhh].[machine_iluo_requirements]  WITH CHECK ADD  CONSTRAINT [fk_machine_iluo_skill] FOREIGN KEY([skill_id])
REFERENCES [rrhh].[skill_categories] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[fk_machine_iluo_skill]') AND parent_object_id = OBJECT_ID(N'[rrhh].[machine_iluo_requirements]'))
ALTER TABLE [rrhh].[machine_iluo_requirements] CHECK CONSTRAINT [fk_machine_iluo_skill]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[fk_mir_machine]') AND parent_object_id = OBJECT_ID(N'[rrhh].[machine_iluo_requirements]'))
ALTER TABLE [rrhh].[machine_iluo_requirements]  WITH CHECK ADD  CONSTRAINT [fk_mir_machine] FOREIGN KEY([machine_id])
REFERENCES [master].[machines] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[fk_mir_machine]') AND parent_object_id = OBJECT_ID(N'[rrhh].[machine_iluo_requirements]'))
ALTER TABLE [rrhh].[machine_iluo_requirements] CHECK CONSTRAINT [fk_mir_machine]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_rrhh_machine_iluo_requirements_company]') AND parent_object_id = OBJECT_ID(N'[rrhh].[machine_iluo_requirements]'))
ALTER TABLE [rrhh].[machine_iluo_requirements]  WITH CHECK ADD  CONSTRAINT [FK_rrhh_machine_iluo_requirements_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_rrhh_machine_iluo_requirements_company]') AND parent_object_id = OBJECT_ID(N'[rrhh].[machine_iluo_requirements]'))
ALTER TABLE [rrhh].[machine_iluo_requirements] CHECK CONSTRAINT [FK_rrhh_machine_iluo_requirements_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_machine_iluo_level]') AND parent_object_id = OBJECT_ID(N'[rrhh].[machine_iluo_requirements]'))
ALTER TABLE [rrhh].[machine_iluo_requirements]  WITH CHECK ADD  CONSTRAINT [ck_machine_iluo_level] CHECK  (([required_iluo_level]='O' OR [required_iluo_level]='U' OR [required_iluo_level]='L' OR [required_iluo_level]='I'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_machine_iluo_level]') AND parent_object_id = OBJECT_ID(N'[rrhh].[machine_iluo_requirements]'))
ALTER TABLE [rrhh].[machine_iluo_requirements] CHECK CONSTRAINT [ck_machine_iluo_level]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[tr_machine_iluo_requirements_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[tr_machine_iluo_requirements_audit] ON [rrhh].[machine_iluo_requirements] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''machine_iluo_requirements'', @op, SYSTEM_USER, ''rrhh'';
END' 
GO
ALTER TABLE [rrhh].[machine_iluo_requirements] ENABLE TRIGGER [tr_machine_iluo_requirements_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[TR_machine_iluo_requirements_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[TR_machine_iluo_requirements_modified_at] ON [rrhh].[machine_iluo_requirements] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [rrhh].[machine_iluo_requirements] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [rrhh].[machine_iluo_requirements] ENABLE TRIGGER [TR_machine_iluo_requirements_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[trg_audit_rrhh_machine_iluo_requirements]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_rrhh_machine_iluo_requirements] ON [rrhh].[machine_iluo_requirements]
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
                    ''rrhh.machine_iluo_requirements'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [rrhh].[machine_iluo_requirements] ENABLE TRIGGER [trg_audit_rrhh_machine_iluo_requirements]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[onboarding_kits]') AND type in (N'U'))
BEGIN
CREATE TABLE [rrhh].[onboarding_kits](
	[id] [uniqueidentifier] NOT NULL,
	[staff_id] [uniqueidentifier] NOT NULL,
	[target_arrival_date] [date] NOT NULL,
	[preparation_deadline] [datetime2](3) NOT NULL,
	[locker_assigned] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[epi_assigned] [bit] NOT NULL,
	[locker_prepared] [bit] NOT NULL,
	[badge_access_ready] [bit] NOT NULL,
	[system_account_ready] [bit] NOT NULL,
	[mentor_assigned] [bit] NOT NULL,
	[mentor_staff_id] [uniqueidentifier] NULL,
	[prepared_by] [uniqueidentifier] NULL,
	[prepared_at] [datetime2](3) NULL,
	[delivered_at] [datetime2](3) NULL,
	[notes] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[modified_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_onboarding_kits] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_onboarding_staff] UNIQUE NONCLUSTERED 
(
	[staff_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[onboarding_kits]') AND name = N'idx_FK_rrhh_onboarding_kits_company')
CREATE NONCLUSTERED INDEX [idx_FK_rrhh_onboarding_kits_company] ON [rrhh].[onboarding_kits]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[onboarding_kits]') AND name = N'ix_onboarding_arrival')
CREATE NONCLUSTERED INDEX [ix_onboarding_arrival] ON [rrhh].[onboarding_kits]
(
	[target_arrival_date] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[onboarding_kits]') AND name = N'ix_onboarding_deadline')
CREATE NONCLUSTERED INDEX [ix_onboarding_deadline] ON [rrhh].[onboarding_kits]
(
	[preparation_deadline] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[onboarding_kits]') AND name = N'IX_onboarding_kits_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_onboarding_kits_created_by_fk] ON [rrhh].[onboarding_kits]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[onboarding_kits]') AND name = N'IX_onboarding_kits_mentor_staff_id')
CREATE NONCLUSTERED INDEX [IX_onboarding_kits_mentor_staff_id] ON [rrhh].[onboarding_kits]
(
	[mentor_staff_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[onboarding_kits]') AND name = N'IX_onboarding_kits_prepared_by')
CREATE NONCLUSTERED INDEX [IX_onboarding_kits_prepared_by] ON [rrhh].[onboarding_kits]
(
	[prepared_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[onboarding_kits]') AND name = N'ix_onboarding_status')
CREATE NONCLUSTERED INDEX [ix_onboarding_status] ON [rrhh].[onboarding_kits]
(
	[status] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__onboarding_k__id__58520D30]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[onboarding_kits] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__onboardin__statu__59463169]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[onboarding_kits] ADD  DEFAULT ('pending') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__onboardin__epi_a__5A3A55A2]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[onboarding_kits] ADD  DEFAULT ((0)) FOR [epi_assigned]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__onboardin__locke__5B2E79DB]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[onboarding_kits] ADD  DEFAULT ((0)) FOR [locker_prepared]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__onboardin__badge__5C229E14]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[onboarding_kits] ADD  DEFAULT ((0)) FOR [badge_access_ready]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__onboardin__syste__5D16C24D]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[onboarding_kits] ADD  DEFAULT ((0)) FOR [system_account_ready]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__onboardin__mento__5E0AE686]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[onboarding_kits] ADD  DEFAULT ((0)) FOR [mentor_assigned]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__onboardin__creat__5EFF0ABF]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[onboarding_kits] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__onboardin__modif__5FF32EF8]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[onboarding_kits] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__onboardin__is_ac__60E75331]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[onboarding_kits] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__onboardin__is_de__263565C1]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[onboarding_kits] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_onboarding_kits_created_by]') AND parent_object_id = OBJECT_ID(N'[rrhh].[onboarding_kits]'))
ALTER TABLE [rrhh].[onboarding_kits]  WITH CHECK ADD  CONSTRAINT [FK_onboarding_kits_created_by] FOREIGN KEY([created_by])
REFERENCES [dome_iam].[users] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_onboarding_kits_created_by]') AND parent_object_id = OBJECT_ID(N'[rrhh].[onboarding_kits]'))
ALTER TABLE [rrhh].[onboarding_kits] CHECK CONSTRAINT [FK_onboarding_kits_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[fk_onboarding_mentor]') AND parent_object_id = OBJECT_ID(N'[rrhh].[onboarding_kits]'))
ALTER TABLE [rrhh].[onboarding_kits]  WITH CHECK ADD  CONSTRAINT [fk_onboarding_mentor] FOREIGN KEY([mentor_staff_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[fk_onboarding_mentor]') AND parent_object_id = OBJECT_ID(N'[rrhh].[onboarding_kits]'))
ALTER TABLE [rrhh].[onboarding_kits] CHECK CONSTRAINT [fk_onboarding_mentor]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[fk_onboarding_prepared_by]') AND parent_object_id = OBJECT_ID(N'[rrhh].[onboarding_kits]'))
ALTER TABLE [rrhh].[onboarding_kits]  WITH CHECK ADD  CONSTRAINT [fk_onboarding_prepared_by] FOREIGN KEY([prepared_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[fk_onboarding_prepared_by]') AND parent_object_id = OBJECT_ID(N'[rrhh].[onboarding_kits]'))
ALTER TABLE [rrhh].[onboarding_kits] CHECK CONSTRAINT [fk_onboarding_prepared_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[fk_onboarding_staff]') AND parent_object_id = OBJECT_ID(N'[rrhh].[onboarding_kits]'))
ALTER TABLE [rrhh].[onboarding_kits]  WITH CHECK ADD  CONSTRAINT [fk_onboarding_staff] FOREIGN KEY([staff_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[fk_onboarding_staff]') AND parent_object_id = OBJECT_ID(N'[rrhh].[onboarding_kits]'))
ALTER TABLE [rrhh].[onboarding_kits] CHECK CONSTRAINT [fk_onboarding_staff]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_rrhh_onboarding_kits_company]') AND parent_object_id = OBJECT_ID(N'[rrhh].[onboarding_kits]'))
ALTER TABLE [rrhh].[onboarding_kits]  WITH CHECK ADD  CONSTRAINT [FK_rrhh_onboarding_kits_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_rrhh_onboarding_kits_company]') AND parent_object_id = OBJECT_ID(N'[rrhh].[onboarding_kits]'))
ALTER TABLE [rrhh].[onboarding_kits] CHECK CONSTRAINT [FK_rrhh_onboarding_kits_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_onboarding_status]') AND parent_object_id = OBJECT_ID(N'[rrhh].[onboarding_kits]'))
ALTER TABLE [rrhh].[onboarding_kits]  WITH CHECK ADD  CONSTRAINT [ck_onboarding_status] CHECK  (([status]='cancelled' OR [status]='delivered' OR [status]='ready' OR [status]='preparing' OR [status]='pending'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_onboarding_status]') AND parent_object_id = OBJECT_ID(N'[rrhh].[onboarding_kits]'))
ALTER TABLE [rrhh].[onboarding_kits] CHECK CONSTRAINT [ck_onboarding_status]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[tr_onboarding_kits_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[tr_onboarding_kits_audit] ON [rrhh].[onboarding_kits]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''onboarding_kits'', @id, @op, SYSTEM_USER, N''rrhh'')
        END' 
GO
ALTER TABLE [rrhh].[onboarding_kits] ENABLE TRIGGER [tr_onboarding_kits_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[TR_onboarding_kits_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[TR_onboarding_kits_modified_at] ON [rrhh].[onboarding_kits] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [rrhh].[onboarding_kits] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [rrhh].[onboarding_kits] ENABLE TRIGGER [TR_onboarding_kits_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[trg_audit_rrhh_onboarding_kits]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_rrhh_onboarding_kits] ON [rrhh].[onboarding_kits]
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
                    ''rrhh.onboarding_kits'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [rrhh].[onboarding_kits] ENABLE TRIGGER [trg_audit_rrhh_onboarding_kits]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[onboarding_tasks]') AND type in (N'U'))
BEGIN
CREATE TABLE [rrhh].[onboarding_tasks](
	[id] [uniqueidentifier] NOT NULL,
	[staff_id] [uniqueidentifier] NOT NULL,
	[task_type] [varchar](40) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[completed_at] [datetime2](3) NULL,
	[verified_by] [uniqueidentifier] NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [PK_onboarding_tasks] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_onboarding_tasks_staff_task] UNIQUE NONCLUSTERED 
(
	[staff_id] ASC,
	[task_type] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[onboarding_tasks]') AND name = N'idx_FK_rrhh_onboarding_tasks_company')
CREATE NONCLUSTERED INDEX [idx_FK_rrhh_onboarding_tasks_company] ON [rrhh].[onboarding_tasks]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[onboarding_tasks]') AND name = N'IX_onboarding_tasks_verified_by')
CREATE NONCLUSTERED INDEX [IX_onboarding_tasks_verified_by] ON [rrhh].[onboarding_tasks]
(
	[verified_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__onboarding_t__id__13FCE2E3]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[onboarding_tasks] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__onboardin__is_ac__14F1071C]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[onboarding_tasks] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__onboardin__creat__15E52B55]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[onboarding_tasks] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__onboardin__modif__16D94F8E]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[onboarding_tasks] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__onboardin__creat__3BED3AB1]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[onboarding_tasks] ADD  DEFAULT (suser_sname()) FOR [created_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__onboardin__modif__3CE15EEA]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[onboarding_tasks] ADD  DEFAULT (suser_sname()) FOR [modified_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__onboardin__is_de__272989FA]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[onboarding_tasks] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_onboarding_tasks_staff]') AND parent_object_id = OBJECT_ID(N'[rrhh].[onboarding_tasks]'))
ALTER TABLE [rrhh].[onboarding_tasks]  WITH CHECK ADD  CONSTRAINT [FK_onboarding_tasks_staff] FOREIGN KEY([staff_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_onboarding_tasks_staff]') AND parent_object_id = OBJECT_ID(N'[rrhh].[onboarding_tasks]'))
ALTER TABLE [rrhh].[onboarding_tasks] CHECK CONSTRAINT [FK_onboarding_tasks_staff]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_onboarding_tasks_verified_by]') AND parent_object_id = OBJECT_ID(N'[rrhh].[onboarding_tasks]'))
ALTER TABLE [rrhh].[onboarding_tasks]  WITH CHECK ADD  CONSTRAINT [FK_onboarding_tasks_verified_by] FOREIGN KEY([verified_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_onboarding_tasks_verified_by]') AND parent_object_id = OBJECT_ID(N'[rrhh].[onboarding_tasks]'))
ALTER TABLE [rrhh].[onboarding_tasks] CHECK CONSTRAINT [FK_onboarding_tasks_verified_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_rrhh_onboarding_tasks_company]') AND parent_object_id = OBJECT_ID(N'[rrhh].[onboarding_tasks]'))
ALTER TABLE [rrhh].[onboarding_tasks]  WITH CHECK ADD  CONSTRAINT [FK_rrhh_onboarding_tasks_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_rrhh_onboarding_tasks_company]') AND parent_object_id = OBJECT_ID(N'[rrhh].[onboarding_tasks]'))
ALTER TABLE [rrhh].[onboarding_tasks] CHECK CONSTRAINT [FK_rrhh_onboarding_tasks_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_onboarding_tasks_type]') AND parent_object_id = OBJECT_ID(N'[rrhh].[onboarding_tasks]'))
ALTER TABLE [rrhh].[onboarding_tasks]  WITH CHECK ADD  CONSTRAINT [CK_onboarding_tasks_type] CHECK  (([task_type]='primera_maquina_asignada' OR [task_type]='acceso_sistemas' OR [task_type]='presentacion_equipo' OR [task_type]='formacion_seguridad' OR [task_type]='epi_asignados' OR [task_type]='contrato_firmado' OR [task_type]='alta_ss'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_onboarding_tasks_type]') AND parent_object_id = OBJECT_ID(N'[rrhh].[onboarding_tasks]'))
ALTER TABLE [rrhh].[onboarding_tasks] CHECK CONSTRAINT [CK_onboarding_tasks_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[tr_onboarding_tasks_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[tr_onboarding_tasks_audit] ON [rrhh].[onboarding_tasks] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''onboarding_tasks'', @op, SYSTEM_USER, ''rrhh'';
END' 
GO
ALTER TABLE [rrhh].[onboarding_tasks] ENABLE TRIGGER [tr_onboarding_tasks_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[TR_onboarding_tasks_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[TR_onboarding_tasks_modified_at] ON [rrhh].[onboarding_tasks] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [rrhh].[onboarding_tasks] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [rrhh].[onboarding_tasks] ENABLE TRIGGER [TR_onboarding_tasks_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[trg_audit_rrhh_onboarding_tasks]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_rrhh_onboarding_tasks] ON [rrhh].[onboarding_tasks]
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
                    ''rrhh.onboarding_tasks'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [rrhh].[onboarding_tasks] ENABLE TRIGGER [trg_audit_rrhh_onboarding_tasks]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[payroll_disputes_outbox]') AND type in (N'U'))
BEGIN
CREATE TABLE [rrhh].[payroll_disputes_outbox](
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[dispute_uuid] [uniqueidentifier] NOT NULL,
	[payroll_id] [bigint] NOT NULL,
	[disputed_by] [uniqueidentifier] NOT NULL,
	[dispute_reason] [nvarchar](2000) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[disputed_at_caja_utc] [datetime2](7) NOT NULL,
	[caja_id] [uniqueidentifier] NOT NULL,
	[cosign_signature] [varbinary](max) NOT NULL,
	[sync_status] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[synced_at_hub_utc] [datetime2](7) NULL,
	[hub_dispute_id] [bigint] NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[is_demo_data] [bit] NOT NULL,
	[created_at_utc] [datetime2](7) NOT NULL,
 CONSTRAINT [PK_payroll_disputes_outbox] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_payroll_disputes_outbox_uuid] UNIQUE NONCLUSTERED 
(
	[dispute_uuid] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[payroll_disputes_outbox]') AND name = N'IX_payroll_disputes_outbox_payroll')
CREATE NONCLUSTERED INDEX [IX_payroll_disputes_outbox_payroll] ON [rrhh].[payroll_disputes_outbox]
(
	[payroll_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[payroll_disputes_outbox]') AND name = N'IX_payroll_disputes_outbox_status_ts')
CREATE NONCLUSTERED INDEX [IX_payroll_disputes_outbox_status_ts] ON [rrhh].[payroll_disputes_outbox]
(
	[sync_status] ASC,
	[disputed_at_caja_utc] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF_payroll_disputes_outbox_status]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[payroll_disputes_outbox] ADD  CONSTRAINT [DF_payroll_disputes_outbox_status]  DEFAULT (N'PENDING') FOR [sync_status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF_payroll_disputes_outbox_is_demo]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[payroll_disputes_outbox] ADD  CONSTRAINT [DF_payroll_disputes_outbox_is_demo]  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF_payroll_disputes_outbox_created_at]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[payroll_disputes_outbox] ADD  CONSTRAINT [DF_payroll_disputes_outbox_created_at]  DEFAULT (sysutcdatetime()) FOR [created_at_utc]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_payroll_disputes_outbox_box]') AND parent_object_id = OBJECT_ID(N'[rrhh].[payroll_disputes_outbox]'))
ALTER TABLE [rrhh].[payroll_disputes_outbox]  WITH CHECK ADD  CONSTRAINT [FK_payroll_disputes_outbox_box] FOREIGN KEY([caja_id])
REFERENCES [nexus].[boxes] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_payroll_disputes_outbox_box]') AND parent_object_id = OBJECT_ID(N'[rrhh].[payroll_disputes_outbox]'))
ALTER TABLE [rrhh].[payroll_disputes_outbox] CHECK CONSTRAINT [FK_payroll_disputes_outbox_box]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_payroll_disputes_outbox_status]') AND parent_object_id = OBJECT_ID(N'[rrhh].[payroll_disputes_outbox]'))
ALTER TABLE [rrhh].[payroll_disputes_outbox]  WITH CHECK ADD  CONSTRAINT [CK_payroll_disputes_outbox_status] CHECK  (([sync_status]=N'CONFLICT_REVIEW' OR [sync_status]=N'REJECTED' OR [sync_status]=N'SYNCED' OR [sync_status]=N'PENDING'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_payroll_disputes_outbox_status]') AND parent_object_id = OBJECT_ID(N'[rrhh].[payroll_disputes_outbox]'))
ALTER TABLE [rrhh].[payroll_disputes_outbox] CHECK CONSTRAINT [CK_payroll_disputes_outbox_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_payroll_disputes_outbox_synced_coherence]') AND parent_object_id = OBJECT_ID(N'[rrhh].[payroll_disputes_outbox]'))
ALTER TABLE [rrhh].[payroll_disputes_outbox]  WITH CHECK ADD  CONSTRAINT [CK_payroll_disputes_outbox_synced_coherence] CHECK  (([sync_status]=N'SYNCED' AND [synced_at_hub_utc] IS NOT NULL AND [hub_dispute_id] IS NOT NULL OR [sync_status]<>N'SYNCED'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_payroll_disputes_outbox_synced_coherence]') AND parent_object_id = OBJECT_ID(N'[rrhh].[payroll_disputes_outbox]'))
ALTER TABLE [rrhh].[payroll_disputes_outbox] CHECK CONSTRAINT [CK_payroll_disputes_outbox_synced_coherence]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[trg_audit_rrhh_payroll_disputes_outbox]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[trg_audit_rrhh_payroll_disputes_outbox] ON [rrhh].[payroll_disputes_outbox]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''rrhh.payroll_disputes_outbox'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [rrhh].[payroll_disputes_outbox] ENABLE TRIGGER [trg_audit_rrhh_payroll_disputes_outbox]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[pgo_achievements]') AND type in (N'U'))
BEGIN
CREATE TABLE [rrhh].[pgo_achievements](
	[id] [uniqueidentifier] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[user_id] [uniqueidentifier] NOT NULL,
	[achievement_code] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[achievement_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[achievement_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[category] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[points] [int] NOT NULL,
	[level] [int] NOT NULL,
	[description] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[icon_url] [varchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[earned_at] [datetime2](7) NOT NULL,
	[expires_at] [datetime2](7) NULL,
	[granted_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [PK_pgo_achievements] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[pgo_achievements]') AND name = N'idx_FK_pgo_achievements_company_id')
CREATE NONCLUSTERED INDEX [idx_FK_pgo_achievements_company_id] ON [rrhh].[pgo_achievements]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[pgo_achievements]') AND name = N'IX_achievements_type')
CREATE NONCLUSTERED INDEX [IX_achievements_type] ON [rrhh].[pgo_achievements]
(
	[achievement_type] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[pgo_achievements]') AND name = N'IX_achievements_user')
CREATE NONCLUSTERED INDEX [IX_achievements_user] ON [rrhh].[pgo_achievements]
(
	[user_id] ASC,
	[earned_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__pgo_achievem__id__57C993F9]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[pgo_achievements] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__pgo_achie__achie__58BDB832]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[pgo_achievements] ADD  DEFAULT ('BADGE') FOR [achievement_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__pgo_achie__categ__5AA600A4]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[pgo_achievements] ADD  DEFAULT ('GENERAL') FOR [category]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__pgo_achie__point__5C8E4916]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[pgo_achievements] ADD  DEFAULT ((0)) FOR [points]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__pgo_achie__level__5D826D4F]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[pgo_achievements] ADD  DEFAULT ((1)) FOR [level]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__pgo_achie__earne__5F6AB5C1]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[pgo_achievements] ADD  DEFAULT (sysutcdatetime()) FOR [earned_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__pgo_achie__is_ac__605ED9FA]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[pgo_achievements] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__pgo_achie__creat__51278362]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[pgo_achievements] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__pgo_achie__modif__79170FD9]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[pgo_achievements] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__pgo_achie__is_de__281DAE33]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[pgo_achievements] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_pgo_achievements_company_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_achievements]'))
ALTER TABLE [rrhh].[pgo_achievements]  WITH CHECK ADD  CONSTRAINT [FK_pgo_achievements_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_pgo_achievements_company_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_achievements]'))
ALTER TABLE [rrhh].[pgo_achievements] CHECK CONSTRAINT [FK_pgo_achievements_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_pgo_achievements_user_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_achievements]'))
ALTER TABLE [rrhh].[pgo_achievements]  WITH CHECK ADD  CONSTRAINT [FK_pgo_achievements_user_id] FOREIGN KEY([user_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_pgo_achievements_user_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_achievements]'))
ALTER TABLE [rrhh].[pgo_achievements] CHECK CONSTRAINT [FK_pgo_achievements_user_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK__pgo_achie__achie__59B1DC6B]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_achievements]'))
ALTER TABLE [rrhh].[pgo_achievements]  WITH CHECK ADD CHECK  (([achievement_type]='PGO_STAR' OR [achievement_type]='KAIZEN' OR [achievement_type]='CHALLENGE' OR [achievement_type]='MILESTONE' OR [achievement_type]='STREAK' OR [achievement_type]='BADGE'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK__pgo_achie__categ__5B9A24DD]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_achievements]'))
ALTER TABLE [rrhh].[pgo_achievements]  WITH CHECK ADD CHECK  (([category]='KNOWLEDGE' OR [category]='TEAMWORK' OR [category]='INNOVATION' OR [category]='SAFETY' OR [category]='PRODUCTIVITY' OR [category]='QUALITY' OR [category]='GENERAL'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK__pgo_achie__level__5E769188]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_achievements]'))
ALTER TABLE [rrhh].[pgo_achievements]  WITH CHECK ADD CHECK  (([level]>=(1) AND [level]<=(5)))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[tr_pgo_achievements_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[tr_pgo_achievements_audit] ON [rrhh].[pgo_achievements]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''pgo_achievements'', @id, @op, SYSTEM_USER, N''rrhh'')
        END' 
GO
ALTER TABLE [rrhh].[pgo_achievements] ENABLE TRIGGER [tr_pgo_achievements_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[TR_pgo_achievements_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[TR_pgo_achievements_modified_at] ON [rrhh].[pgo_achievements] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [rrhh].[pgo_achievements] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [rrhh].[pgo_achievements] ENABLE TRIGGER [TR_pgo_achievements_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[trg_audit_rrhh_pgo_achievements]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_rrhh_pgo_achievements] ON [rrhh].[pgo_achievements]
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
                    ''rrhh.pgo_achievements'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [rrhh].[pgo_achievements] ENABLE TRIGGER [trg_audit_rrhh_pgo_achievements]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[pgo_evaluation_disputes_outbox]') AND type in (N'U'))
BEGIN
CREATE TABLE [rrhh].[pgo_evaluation_disputes_outbox](
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[dispute_uuid] [uniqueidentifier] NOT NULL,
	[evaluation_uuid] [uniqueidentifier] NOT NULL,
	[disputed_by] [uniqueidentifier] NOT NULL,
	[dispute_reason] [nvarchar](2000) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[disputed_at_caja_utc] [datetime2](7) NOT NULL,
	[caja_id] [uniqueidentifier] NOT NULL,
	[cosign_signature] [varbinary](max) NOT NULL,
	[sync_status] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[synced_at_hub_utc] [datetime2](7) NULL,
	[hub_evaluation_id] [bigint] NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[is_demo_data] [bit] NOT NULL,
	[created_at_utc] [datetime2](7) NOT NULL,
 CONSTRAINT [PK_pgo_evaluation_disputes_outbox] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_pgo_evaluation_disputes_outbox_uuid] UNIQUE NONCLUSTERED 
(
	[dispute_uuid] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[pgo_evaluation_disputes_outbox]') AND name = N'IX_pgo_evaluation_disputes_outbox_entity')
CREATE NONCLUSTERED INDEX [IX_pgo_evaluation_disputes_outbox_entity] ON [rrhh].[pgo_evaluation_disputes_outbox]
(
	[evaluation_uuid] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[pgo_evaluation_disputes_outbox]') AND name = N'IX_pgo_evaluation_disputes_outbox_status_ts')
CREATE NONCLUSTERED INDEX [IX_pgo_evaluation_disputes_outbox_status_ts] ON [rrhh].[pgo_evaluation_disputes_outbox]
(
	[sync_status] ASC,
	[disputed_at_caja_utc] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF_pgo_evaluation_disputes_outbox_status]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[pgo_evaluation_disputes_outbox] ADD  CONSTRAINT [DF_pgo_evaluation_disputes_outbox_status]  DEFAULT (N'PENDING') FOR [sync_status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF_pgo_evaluation_disputes_outbox_is_demo]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[pgo_evaluation_disputes_outbox] ADD  CONSTRAINT [DF_pgo_evaluation_disputes_outbox_is_demo]  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF_pgo_evaluation_disputes_outbox_created_at]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[pgo_evaluation_disputes_outbox] ADD  CONSTRAINT [DF_pgo_evaluation_disputes_outbox_created_at]  DEFAULT (sysutcdatetime()) FOR [created_at_utc]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_pgo_evaluation_disputes_outbox_box]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_evaluation_disputes_outbox]'))
ALTER TABLE [rrhh].[pgo_evaluation_disputes_outbox]  WITH CHECK ADD  CONSTRAINT [FK_pgo_evaluation_disputes_outbox_box] FOREIGN KEY([caja_id])
REFERENCES [nexus].[boxes] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_pgo_evaluation_disputes_outbox_box]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_evaluation_disputes_outbox]'))
ALTER TABLE [rrhh].[pgo_evaluation_disputes_outbox] CHECK CONSTRAINT [FK_pgo_evaluation_disputes_outbox_box]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_pgo_evaluation_disputes_outbox_eval]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_evaluation_disputes_outbox]'))
ALTER TABLE [rrhh].[pgo_evaluation_disputes_outbox]  WITH CHECK ADD  CONSTRAINT [FK_pgo_evaluation_disputes_outbox_eval] FOREIGN KEY([evaluation_uuid])
REFERENCES [rrhh].[pgo_evaluations] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_pgo_evaluation_disputes_outbox_eval]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_evaluation_disputes_outbox]'))
ALTER TABLE [rrhh].[pgo_evaluation_disputes_outbox] CHECK CONSTRAINT [FK_pgo_evaluation_disputes_outbox_eval]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_pgo_evaluation_disputes_outbox_status]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_evaluation_disputes_outbox]'))
ALTER TABLE [rrhh].[pgo_evaluation_disputes_outbox]  WITH CHECK ADD  CONSTRAINT [CK_pgo_evaluation_disputes_outbox_status] CHECK  (([sync_status]=N'CONFLICT_REVIEW' OR [sync_status]=N'REJECTED' OR [sync_status]=N'SYNCED' OR [sync_status]=N'PENDING'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_pgo_evaluation_disputes_outbox_status]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_evaluation_disputes_outbox]'))
ALTER TABLE [rrhh].[pgo_evaluation_disputes_outbox] CHECK CONSTRAINT [CK_pgo_evaluation_disputes_outbox_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_pgo_evaluation_disputes_outbox_synced_coherence]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_evaluation_disputes_outbox]'))
ALTER TABLE [rrhh].[pgo_evaluation_disputes_outbox]  WITH CHECK ADD  CONSTRAINT [CK_pgo_evaluation_disputes_outbox_synced_coherence] CHECK  (([sync_status]=N'SYNCED' AND [synced_at_hub_utc] IS NOT NULL OR [sync_status]<>N'SYNCED'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_pgo_evaluation_disputes_outbox_synced_coherence]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_evaluation_disputes_outbox]'))
ALTER TABLE [rrhh].[pgo_evaluation_disputes_outbox] CHECK CONSTRAINT [CK_pgo_evaluation_disputes_outbox_synced_coherence]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[trg_audit_rrhh_pgo_evaluation_disputes_outbox]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[trg_audit_rrhh_pgo_evaluation_disputes_outbox] ON [rrhh].[pgo_evaluation_disputes_outbox]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''rrhh.pgo_evaluation_disputes_outbox'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [rrhh].[pgo_evaluation_disputes_outbox] ENABLE TRIGGER [trg_audit_rrhh_pgo_evaluation_disputes_outbox]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[pgo_evaluations]') AND type in (N'U'))
BEGIN
CREATE TABLE [rrhh].[pgo_evaluations](
	[id] [uniqueidentifier] NOT NULL,
	[staff_id] [uniqueidentifier] NOT NULL,
	[evaluator_id] [uniqueidentifier] NOT NULL,
	[period] [varchar](7) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[score] [decimal](3, 1) NOT NULL,
	[category] [varchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[comments] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[staff_id] ASC,
	[evaluator_id] ASC,
	[period] ASC,
	[category] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[pgo_evaluations]') AND name = N'IX_pgo_evaluations_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_pgo_evaluations_company_id_fk] ON [rrhh].[pgo_evaluations]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[pgo_evaluations]') AND name = N'IX_pgo_evaluations_evaluator_id')
CREATE NONCLUSTERED INDEX [IX_pgo_evaluations_evaluator_id] ON [rrhh].[pgo_evaluations]
(
	[evaluator_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__pgo_evaluati__id__0BB1B5A5]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[pgo_evaluations] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__pgo_evalu__categ__0F824689]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[pgo_evaluations] ADD  DEFAULT ('companerismo') FOR [category]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__pgo_evalu__creat__10766AC2]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[pgo_evaluations] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__pgo_evalu__creat__37288594]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[pgo_evaluations] ADD  DEFAULT (suser_sname()) FOR [created_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__pgo_evalu__modif__4F8AEA61]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[pgo_evaluations] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__pgo_evalu__modif__3910CE06]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[pgo_evaluations] ADD  DEFAULT (suser_sname()) FOR [modified_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__pgo_evalu__is_de__2911D26C]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[pgo_evaluations] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK__pgo_evalu__evalu__0D99FE17]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_evaluations]'))
ALTER TABLE [rrhh].[pgo_evaluations]  WITH CHECK ADD FOREIGN KEY([evaluator_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK__pgo_evalu__staff__0CA5D9DE]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_evaluations]'))
ALTER TABLE [rrhh].[pgo_evaluations]  WITH CHECK ADD FOREIGN KEY([staff_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_pgo_evaluations_company_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_evaluations]'))
ALTER TABLE [rrhh].[pgo_evaluations]  WITH CHECK ADD  CONSTRAINT [FK_pgo_evaluations_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_pgo_evaluations_company_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_evaluations]'))
ALTER TABLE [rrhh].[pgo_evaluations] CHECK CONSTRAINT [FK_pgo_evaluations_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK__pgo_evalu__score__0E8E2250]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_evaluations]'))
ALTER TABLE [rrhh].[pgo_evaluations]  WITH CHECK ADD CHECK  (([score]>=(0) AND [score]<=(5)))
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[tr_pgo_evaluations_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[tr_pgo_evaluations_audit] ON [rrhh].[pgo_evaluations] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''pgo_evaluations'', @op, SYSTEM_USER, ''rrhh'';
END' 
GO
ALTER TABLE [rrhh].[pgo_evaluations] ENABLE TRIGGER [tr_pgo_evaluations_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[TR_pgo_evaluations_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[TR_pgo_evaluations_modified_at] ON [rrhh].[pgo_evaluations] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [rrhh].[pgo_evaluations] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [rrhh].[pgo_evaluations] ENABLE TRIGGER [TR_pgo_evaluations_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[trg_audit_rrhh_pgo_evaluations]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_rrhh_pgo_evaluations] ON [rrhh].[pgo_evaluations]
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
                    ''rrhh.pgo_evaluations'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [rrhh].[pgo_evaluations] ENABLE TRIGGER [trg_audit_rrhh_pgo_evaluations]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[pgo_improvement_proposals]') AND type in (N'U'))
BEGIN
CREATE TABLE [rrhh].[pgo_improvement_proposals](
	[id] [uniqueidentifier] NOT NULL,
	[proposal_code]  AS ('KZN-'+right('000000'+CONVERT([varchar],[proposal_number]),(6))) PERSISTED,
	[proposal_number] [int] IDENTITY(1,1) NOT NULL,
	[proposer_id] [uniqueidentifier] NULL,
	[pillar_id] [tinyint] NOT NULL,
	[category] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[title] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](2000) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[expected_benefit] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[estimated_saving_eur] [decimal](10, 2) NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[reviewer_id] [uniqueidentifier] NULL,
	[review_date] [date] NULL,
	[review_notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[completion_date] [date] NULL,
	[actual_saving_eur] [decimal](10, 2) NULL,
	[points_awarded] [int] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[is_anonymous] [bit] NOT NULL,
	[response_text] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[responded_by] [uniqueidentifier] NULL,
	[responded_at] [datetime2](3) NULL,
	[is_public] [bit] NOT NULL,
	[involves_department_head] [bit] NOT NULL,
	[affected_department_id] [uniqueidentifier] NULL,
	[entry_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[priority] [varchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[public_title] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[public_description] [nvarchar](2000) COLLATE Modern_Spanish_CI_AS NULL,
	[action_taken] [nvarchar](2000) COLLATE Modern_Spanish_CI_AS NULL,
	[solution_responsible_id] [uniqueidentifier] NULL,
	[evidence_file_path] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[efficacy_review_date] [date] NULL,
	[escalated_at] [datetime2](3) NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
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
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[pgo_improvement_proposals]') AND name = N'idx_FK__pgo_impro__pilla__6616E7F9')
CREATE NONCLUSTERED INDEX [idx_FK__pgo_impro__pilla__6616E7F9] ON [rrhh].[pgo_improvement_proposals]
(
	[pillar_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[pgo_improvement_proposals]') AND name = N'idx_FK__pgo_impro__revie__69E778DD')
CREATE NONCLUSTERED INDEX [idx_FK__pgo_impro__revie__69E778DD] ON [rrhh].[pgo_improvement_proposals]
(
	[reviewer_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[pgo_improvement_proposals]') AND name = N'idx_FK_rrhh_pgo_improvement_proposals_company')
CREATE NONCLUSTERED INDEX [idx_FK_rrhh_pgo_improvement_proposals_company] ON [rrhh].[pgo_improvement_proposals]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[pgo_improvement_proposals]') AND name = N'ix_pgo_ip_proposer')
CREATE NONCLUSTERED INDEX [ix_pgo_ip_proposer] ON [rrhh].[pgo_improvement_proposals]
(
	[proposer_id] ASC,
	[created_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[pgo_improvement_proposals]') AND name = N'ix_pgo_ip_status')
CREATE NONCLUSTERED INDEX [ix_pgo_ip_status] ON [rrhh].[pgo_improvement_proposals]
(
	[status] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__pgo_improvem__id__642E9F87]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[pgo_improvement_proposals] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__pgo_impro__statu__67FF306B]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[pgo_improvement_proposals] ADD  DEFAULT ('submitted') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__pgo_impro__point__6ADB9D16]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[pgo_improvement_proposals] ADD  DEFAULT ((0)) FOR [points_awarded]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__pgo_impro__creat__6BCFC14F]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[pgo_improvement_proposals] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__pgo_impro__is_an__4C2CF8C4]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[pgo_improvement_proposals] ADD  DEFAULT ((1)) FOR [is_anonymous]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__pgo_impro__is_pu__4D211CFD]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[pgo_improvement_proposals] ADD  DEFAULT ((1)) FOR [is_public]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__pgo_impro__invol__12DF6CCF]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[pgo_improvement_proposals] ADD  DEFAULT ((0)) FOR [involves_department_head]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__pgo_impro__entry__13D39108]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[pgo_improvement_proposals] ADD  DEFAULT ('mejora') FOR [entry_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__pgo_impro__prior__14C7B541]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[pgo_improvement_proposals] ADD  DEFAULT ('media') FOR [priority]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__pgo_impro__modif__230D49A5]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[pgo_improvement_proposals] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__pgo_impro__is_de__2A05F6A5]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[pgo_improvement_proposals] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK__pgo_impro__pilla__6616E7F9]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_improvement_proposals]'))
ALTER TABLE [rrhh].[pgo_improvement_proposals]  WITH CHECK ADD FOREIGN KEY([pillar_id])
REFERENCES [master].[pgo_pillars] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK__pgo_impro__propo__6522C3C0]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_improvement_proposals]'))
ALTER TABLE [rrhh].[pgo_improvement_proposals]  WITH CHECK ADD FOREIGN KEY([proposer_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK__pgo_impro__revie__69E778DD]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_improvement_proposals]'))
ALTER TABLE [rrhh].[pgo_improvement_proposals]  WITH CHECK ADD FOREIGN KEY([reviewer_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_rrhh_pgo_improvement_proposals_company]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_improvement_proposals]'))
ALTER TABLE [rrhh].[pgo_improvement_proposals]  WITH CHECK ADD  CONSTRAINT [FK_rrhh_pgo_improvement_proposals_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_rrhh_pgo_improvement_proposals_company]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_improvement_proposals]'))
ALTER TABLE [rrhh].[pgo_improvement_proposals] CHECK CONSTRAINT [FK_rrhh_pgo_improvement_proposals_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_improvement_proposals_category]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_improvement_proposals]'))
ALTER TABLE [rrhh].[pgo_improvement_proposals]  WITH CHECK ADD  CONSTRAINT [CK_improvement_proposals_category] CHECK  (([category]='general' OR [category]='logistica' OR [category]='produccion' OR [category]='mantenimiento' OR [category]='it' OR [category]='base_de_datos' OR [category]='training' OR [category]='communication' OR [category]='cost_reduction' OR [category]='environment' OR [category]='ergonomics' OR [category]='productivity' OR [category]='quality' OR [category]='safety'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_improvement_proposals_category]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_improvement_proposals]'))
ALTER TABLE [rrhh].[pgo_improvement_proposals] CHECK CONSTRAINT [CK_improvement_proposals_category]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_improvement_proposals_status]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_improvement_proposals]'))
ALTER TABLE [rrhh].[pgo_improvement_proposals]  WITH CHECK ADD  CONSTRAINT [CK_improvement_proposals_status] CHECK  (([status]='rejected' OR [status]='completed' OR [status]='implementing' OR [status]='in_progress' OR [status]='approved' OR [status]='under_review' OR [status]='submitted'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_improvement_proposals_status]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_improvement_proposals]'))
ALTER TABLE [rrhh].[pgo_improvement_proposals] CHECK CONSTRAINT [CK_improvement_proposals_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_pgo_improvement_proposals_actual_saving_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_improvement_proposals]'))
ALTER TABLE [rrhh].[pgo_improvement_proposals]  WITH CHECK ADD  CONSTRAINT [CK_pgo_improvement_proposals_actual_saving_eur_nonneg] CHECK  (([actual_saving_eur] IS NULL OR [actual_saving_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_pgo_improvement_proposals_actual_saving_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_improvement_proposals]'))
ALTER TABLE [rrhh].[pgo_improvement_proposals] CHECK CONSTRAINT [CK_pgo_improvement_proposals_actual_saving_eur_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_pgo_improvement_proposals_estimated_saving_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_improvement_proposals]'))
ALTER TABLE [rrhh].[pgo_improvement_proposals]  WITH CHECK ADD  CONSTRAINT [CK_pgo_improvement_proposals_estimated_saving_eur_nonneg] CHECK  (([estimated_saving_eur] IS NULL OR [estimated_saving_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_pgo_improvement_proposals_estimated_saving_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_improvement_proposals]'))
ALTER TABLE [rrhh].[pgo_improvement_proposals] CHECK CONSTRAINT [CK_pgo_improvement_proposals_estimated_saving_eur_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_pgo_improvement_proposals_proposal_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_improvement_proposals]'))
ALTER TABLE [rrhh].[pgo_improvement_proposals]  WITH CHECK ADD  CONSTRAINT [CK_pgo_improvement_proposals_proposal_number_nonneg] CHECK  (([proposal_number] IS NULL OR [proposal_number]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_pgo_improvement_proposals_proposal_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_improvement_proposals]'))
ALTER TABLE [rrhh].[pgo_improvement_proposals] CHECK CONSTRAINT [CK_pgo_improvement_proposals_proposal_number_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[tr_pgo_improvement_proposals_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[tr_pgo_improvement_proposals_audit] ON [rrhh].[pgo_improvement_proposals]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''pgo_improvement_proposals'', @id, @op, SYSTEM_USER, N''rrhh'')
        END' 
GO
ALTER TABLE [rrhh].[pgo_improvement_proposals] ENABLE TRIGGER [tr_pgo_improvement_proposals_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[TR_pgo_improvement_proposals_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[TR_pgo_improvement_proposals_modified_at] ON [rrhh].[pgo_improvement_proposals] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [rrhh].[pgo_improvement_proposals] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [rrhh].[pgo_improvement_proposals] ENABLE TRIGGER [TR_pgo_improvement_proposals_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[trg_audit_rrhh_pgo_improvement_proposals]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_rrhh_pgo_improvement_proposals] ON [rrhh].[pgo_improvement_proposals]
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
                    ''rrhh.pgo_improvement_proposals'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [rrhh].[pgo_improvement_proposals] ENABLE TRIGGER [trg_audit_rrhh_pgo_improvement_proposals]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[pgo_knowledge_shares]') AND type in (N'U'))
BEGIN
CREATE TABLE [rrhh].[pgo_knowledge_shares](
	[id] [uniqueidentifier] NOT NULL,
	[teacher_id] [uniqueidentifier] NOT NULL,
	[learner_id] [uniqueidentifier] NOT NULL,
	[skill_category] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[topic] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[duration_hours] [decimal](5, 2) NOT NULL,
	[iluo_before] [char](1) COLLATE Modern_Spanish_CI_AS NULL,
	[iluo_after] [char](1) COLLATE Modern_Spanish_CI_AS NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[verified_by] [uniqueidentifier] NULL,
	[verified_at] [datetime2](7) NULL,
	[created_at] [datetime2](7) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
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
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[pgo_knowledge_shares]') AND name = N'idx_FK__pgo_knowl__learn__5C8D7DBF')
CREATE NONCLUSTERED INDEX [idx_FK__pgo_knowl__learn__5C8D7DBF] ON [rrhh].[pgo_knowledge_shares]
(
	[learner_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[pgo_knowledge_shares]') AND name = N'idx_FK__pgo_knowl__verif__605E0EA3')
CREATE NONCLUSTERED INDEX [idx_FK__pgo_knowl__verif__605E0EA3] ON [rrhh].[pgo_knowledge_shares]
(
	[verified_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[pgo_knowledge_shares]') AND name = N'idx_FK_rrhh_pgo_knowledge_shares_company')
CREATE NONCLUSTERED INDEX [idx_FK_rrhh_pgo_knowledge_shares_company] ON [rrhh].[pgo_knowledge_shares]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[pgo_knowledge_shares]') AND name = N'ix_pgo_ks_teacher')
CREATE NONCLUSTERED INDEX [ix_pgo_ks_teacher] ON [rrhh].[pgo_knowledge_shares]
(
	[teacher_id] ASC,
	[created_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__pgo_knowledg__id__5AA5354D]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[pgo_knowledge_shares] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__pgo_knowl__creat__615232DC]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[pgo_knowledge_shares] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__pgo_knowl__modif__03949E4C]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[pgo_knowledge_shares] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__pgo_knowl__is_de__2AFA1ADE]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[pgo_knowledge_shares] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK__pgo_knowl__learn__5C8D7DBF]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_knowledge_shares]'))
ALTER TABLE [rrhh].[pgo_knowledge_shares]  WITH CHECK ADD FOREIGN KEY([learner_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK__pgo_knowl__teach__5B995986]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_knowledge_shares]'))
ALTER TABLE [rrhh].[pgo_knowledge_shares]  WITH CHECK ADD FOREIGN KEY([teacher_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK__pgo_knowl__verif__605E0EA3]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_knowledge_shares]'))
ALTER TABLE [rrhh].[pgo_knowledge_shares]  WITH CHECK ADD FOREIGN KEY([verified_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_rrhh_pgo_knowledge_shares_company]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_knowledge_shares]'))
ALTER TABLE [rrhh].[pgo_knowledge_shares]  WITH CHECK ADD  CONSTRAINT [FK_rrhh_pgo_knowledge_shares_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_rrhh_pgo_knowledge_shares_company]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_knowledge_shares]'))
ALTER TABLE [rrhh].[pgo_knowledge_shares] CHECK CONSTRAINT [FK_rrhh_pgo_knowledge_shares_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK__pgo_knowl__durat__5D81A1F8]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_knowledge_shares]'))
ALTER TABLE [rrhh].[pgo_knowledge_shares]  WITH CHECK ADD CHECK  (([duration_hours]>(0)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK__pgo_knowl__iluo___5E75C631]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_knowledge_shares]'))
ALTER TABLE [rrhh].[pgo_knowledge_shares]  WITH CHECK ADD CHECK  (([iluo_before]='O' OR [iluo_before]='U' OR [iluo_before]='L' OR [iluo_before]='I'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK__pgo_knowl__iluo___5F69EA6A]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_knowledge_shares]'))
ALTER TABLE [rrhh].[pgo_knowledge_shares]  WITH CHECK ADD CHECK  (([iluo_after]='O' OR [iluo_after]='U' OR [iluo_after]='L' OR [iluo_after]='I'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_pgo_knowledge_shares_duration_hours_nonneg]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_knowledge_shares]'))
ALTER TABLE [rrhh].[pgo_knowledge_shares]  WITH CHECK ADD  CONSTRAINT [CK_pgo_knowledge_shares_duration_hours_nonneg] CHECK  (([duration_hours] IS NULL OR [duration_hours]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_pgo_knowledge_shares_duration_hours_nonneg]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_knowledge_shares]'))
ALTER TABLE [rrhh].[pgo_knowledge_shares] CHECK CONSTRAINT [CK_pgo_knowledge_shares_duration_hours_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[tr_pgo_knowledge_shares_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[tr_pgo_knowledge_shares_audit] ON [rrhh].[pgo_knowledge_shares]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''pgo_knowledge_shares'', @id, @op, SYSTEM_USER, N''rrhh'')
        END' 
GO
ALTER TABLE [rrhh].[pgo_knowledge_shares] ENABLE TRIGGER [tr_pgo_knowledge_shares_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[TR_pgo_knowledge_shares_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[TR_pgo_knowledge_shares_modified_at] ON [rrhh].[pgo_knowledge_shares] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [rrhh].[pgo_knowledge_shares] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [rrhh].[pgo_knowledge_shares] ENABLE TRIGGER [TR_pgo_knowledge_shares_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[trg_audit_rrhh_pgo_knowledge_shares]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_rrhh_pgo_knowledge_shares] ON [rrhh].[pgo_knowledge_shares]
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
                    ''rrhh.pgo_knowledge_shares'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [rrhh].[pgo_knowledge_shares] ENABLE TRIGGER [trg_audit_rrhh_pgo_knowledge_shares]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[pgo_recognitions]') AND type in (N'U'))
BEGIN
CREATE TABLE [rrhh].[pgo_recognitions](
	[id] [uniqueidentifier] NOT NULL,
	[from_staff_id] [uniqueidentifier] NOT NULL,
	[to_staff_id] [uniqueidentifier] NOT NULL,
	[pillar_id] [tinyint] NOT NULL,
	[recognition_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[message] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[expert_id] [tinyint] NULL,
	[points] [int] NOT NULL,
	[is_public] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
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
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[pgo_recognitions]') AND name = N'idx_FK__pgo_recog__exper__53F837BE')
CREATE NONCLUSTERED INDEX [idx_FK__pgo_recog__exper__53F837BE] ON [rrhh].[pgo_recognitions]
(
	[expert_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[pgo_recognitions]') AND name = N'idx_FK_rrhh_pgo_recognitions_company')
CREATE NONCLUSTERED INDEX [idx_FK_rrhh_pgo_recognitions_company] ON [rrhh].[pgo_recognitions]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[pgo_recognitions]') AND name = N'ix_pgo_rec_from')
CREATE NONCLUSTERED INDEX [ix_pgo_rec_from] ON [rrhh].[pgo_recognitions]
(
	[from_staff_id] ASC,
	[created_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[pgo_recognitions]') AND name = N'ix_pgo_rec_pillar')
CREATE NONCLUSTERED INDEX [ix_pgo_rec_pillar] ON [rrhh].[pgo_recognitions]
(
	[pillar_id] ASC,
	[created_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[pgo_recognitions]') AND name = N'ix_pgo_rec_to')
CREATE NONCLUSTERED INDEX [ix_pgo_rec_to] ON [rrhh].[pgo_recognitions]
(
	[to_staff_id] ASC,
	[created_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__pgo_recognit__id__4E3F5E68]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[pgo_recognitions] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__pgo_recog__recog__520FEF4C]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[pgo_recognitions] ADD  DEFAULT ('thanks') FOR [recognition_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__pgo_recog__point__54EC5BF7]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[pgo_recognitions] ADD  DEFAULT ((10)) FOR [points]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__pgo_recog__is_pu__55E08030]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[pgo_recognitions] ADD  DEFAULT ((1)) FOR [is_public]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__pgo_recog__creat__56D4A469]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[pgo_recognitions] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__pgo_recog__modif__54D9AF63]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[pgo_recognitions] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__pgo_recog__is_de__2BEE3F17]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[pgo_recognitions] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK__pgo_recog__exper__53F837BE]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_recognitions]'))
ALTER TABLE [rrhh].[pgo_recognitions]  WITH CHECK ADD FOREIGN KEY([expert_id])
REFERENCES [master].[pgo_expert_obsessions] ([expert_id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK__pgo_recog__from___4F3382A1]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_recognitions]'))
ALTER TABLE [rrhh].[pgo_recognitions]  WITH CHECK ADD FOREIGN KEY([from_staff_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK__pgo_recog__pilla__511BCB13]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_recognitions]'))
ALTER TABLE [rrhh].[pgo_recognitions]  WITH CHECK ADD FOREIGN KEY([pillar_id])
REFERENCES [master].[pgo_pillars] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK__pgo_recog__to_st__5027A6DA]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_recognitions]'))
ALTER TABLE [rrhh].[pgo_recognitions]  WITH CHECK ADD FOREIGN KEY([to_staff_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_rrhh_pgo_recognitions_company]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_recognitions]'))
ALTER TABLE [rrhh].[pgo_recognitions]  WITH CHECK ADD  CONSTRAINT [FK_rrhh_pgo_recognitions_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_rrhh_pgo_recognitions_company]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_recognitions]'))
ALTER TABLE [rrhh].[pgo_recognitions] CHECK CONSTRAINT [FK_rrhh_pgo_recognitions_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK__pgo_recog__recog__53041385]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_recognitions]'))
ALTER TABLE [rrhh].[pgo_recognitions]  WITH CHECK ADD CHECK  (([recognition_type]='client_hero' OR [recognition_type]='teamwork' OR [recognition_type]='process_improvement' OR [recognition_type]='safety_alert' OR [recognition_type]='knowledge_share' OR [recognition_type]='mentoring' OR [recognition_type]='thanks'))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_pgo_rec_no_self]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_recognitions]'))
ALTER TABLE [rrhh].[pgo_recognitions]  WITH CHECK ADD  CONSTRAINT [ck_pgo_rec_no_self] CHECK  (([from_staff_id]<>[to_staff_id]))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_pgo_rec_no_self]') AND parent_object_id = OBJECT_ID(N'[rrhh].[pgo_recognitions]'))
ALTER TABLE [rrhh].[pgo_recognitions] CHECK CONSTRAINT [ck_pgo_rec_no_self]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[TR_pgo_recognition_badge]'))
EXEC dbo.sp_executesql @statement = N'
CREATE   TRIGGER [rrhh].[TR_pgo_recognition_badge] ON [rrhh].[pgo_recognitions]
AFTER INSERT AS
BEGIN
  SET NOCOUNT ON;
  DECLARE @to_id UNIQUEIDENTIFIER, @badge_id UNIQUEIDENTIFIER;
  SELECT @to_id = to_staff_id FROM inserted;
  IF (SELECT COUNT(*) FROM rrhh.pgo_recognitions WHERE to_staff_id = @to_id AND created_at >= DATEADD(DAY, -30, SYSDATETIME())) >= 3
  BEGIN
    SELECT @badge_id = id FROM rrhh.reputation_badges WHERE badge_code = ''PGO-SPIRIT'';
    IF @badge_id IS NOT NULL AND NOT EXISTS (
      SELECT 1 FROM rrhh.staff_badges WHERE staff_id = @to_id AND badge_id = @badge_id AND is_active = 1
    )
    BEGIN
      INSERT INTO rrhh.staff_badges (staff_id, badge_id, award_context, awarded_by)
      VALUES (@to_id, @badge_id, ''Reconocido por 3+ companeros en 30 dias - Espiritu PGO automatico'', NULL);
    END
  END
END;
' 
GO
ALTER TABLE [rrhh].[pgo_recognitions] ENABLE TRIGGER [TR_pgo_recognition_badge]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[tr_pgo_recognitions_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[tr_pgo_recognitions_audit] ON [rrhh].[pgo_recognitions]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''pgo_recognitions'', @id, @op, SYSTEM_USER, N''rrhh'')
        END' 
GO
ALTER TABLE [rrhh].[pgo_recognitions] ENABLE TRIGGER [tr_pgo_recognitions_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[TR_pgo_recognitions_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[TR_pgo_recognitions_modified_at] ON [rrhh].[pgo_recognitions] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [rrhh].[pgo_recognitions] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [rrhh].[pgo_recognitions] ENABLE TRIGGER [TR_pgo_recognitions_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[trg_audit_rrhh_pgo_recognitions]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_rrhh_pgo_recognitions] ON [rrhh].[pgo_recognitions]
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
                    ''rrhh.pgo_recognitions'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [rrhh].[pgo_recognitions] ENABLE TRIGGER [trg_audit_rrhh_pgo_recognitions]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[proposal_collaborators]') AND type in (N'U'))
BEGIN
CREATE TABLE [rrhh].[proposal_collaborators](
	[id] [uniqueidentifier] NOT NULL,
	[proposal_id] [uniqueidentifier] NOT NULL,
	[staff_id] [uniqueidentifier] NOT NULL,
	[share_pct] [decimal](5, 2) NOT NULL,
	[role_description] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NULL,
 CONSTRAINT [PK_proposal_collaborators] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_pc] UNIQUE NONCLUSTERED 
(
	[proposal_id] ASC,
	[staff_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[proposal_collaborators]') AND name = N'IX_proposal_collaborators_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_proposal_collaborators_company_id_fk] ON [rrhh].[proposal_collaborators]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[proposal_collaborators]') AND name = N'IX_proposal_collaborators_staff_id_fk')
CREATE NONCLUSTERED INDEX [IX_proposal_collaborators_staff_id_fk] ON [rrhh].[proposal_collaborators]
(
	[staff_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__proposal_col__id__32581828]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[proposal_collaborators] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__proposal___share__334C3C61]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[proposal_collaborators] ADD  DEFAULT ((0)) FOR [share_pct]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__proposal___creat__3440609A]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[proposal_collaborators] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__proposal___creat__52D0A009]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[proposal_collaborators] ADD  DEFAULT (suser_sname()) FOR [created_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__proposal___modif__5BBBB71C]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[proposal_collaborators] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__proposal___modif__54B8E87B]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[proposal_collaborators] ADD  DEFAULT (suser_sname()) FOR [modified_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_pc_proposal]') AND parent_object_id = OBJECT_ID(N'[rrhh].[proposal_collaborators]'))
ALTER TABLE [rrhh].[proposal_collaborators]  WITH CHECK ADD  CONSTRAINT [FK_pc_proposal] FOREIGN KEY([proposal_id])
REFERENCES [rrhh].[pgo_improvement_proposals] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_pc_proposal]') AND parent_object_id = OBJECT_ID(N'[rrhh].[proposal_collaborators]'))
ALTER TABLE [rrhh].[proposal_collaborators] CHECK CONSTRAINT [FK_pc_proposal]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_pc_staff]') AND parent_object_id = OBJECT_ID(N'[rrhh].[proposal_collaborators]'))
ALTER TABLE [rrhh].[proposal_collaborators]  WITH CHECK ADD  CONSTRAINT [FK_pc_staff] FOREIGN KEY([staff_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_pc_staff]') AND parent_object_id = OBJECT_ID(N'[rrhh].[proposal_collaborators]'))
ALTER TABLE [rrhh].[proposal_collaborators] CHECK CONSTRAINT [FK_pc_staff]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_proposal_collaborators_company_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[proposal_collaborators]'))
ALTER TABLE [rrhh].[proposal_collaborators]  WITH CHECK ADD  CONSTRAINT [FK_proposal_collaborators_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_proposal_collaborators_company_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[proposal_collaborators]'))
ALTER TABLE [rrhh].[proposal_collaborators] CHECK CONSTRAINT [FK_proposal_collaborators_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_proposal_collaborators_share_pct_pct]') AND parent_object_id = OBJECT_ID(N'[rrhh].[proposal_collaborators]'))
ALTER TABLE [rrhh].[proposal_collaborators]  WITH CHECK ADD  CONSTRAINT [CK_proposal_collaborators_share_pct_pct] CHECK  (([share_pct] IS NULL OR [share_pct]>=(0) AND [share_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_proposal_collaborators_share_pct_pct]') AND parent_object_id = OBJECT_ID(N'[rrhh].[proposal_collaborators]'))
ALTER TABLE [rrhh].[proposal_collaborators] CHECK CONSTRAINT [CK_proposal_collaborators_share_pct_pct]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[tr_proposal_collaborators_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[tr_proposal_collaborators_audit] ON [rrhh].[proposal_collaborators]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''proposal_collaborators'', @id, @op, SYSTEM_USER, N''rrhh'')
        END' 
GO
ALTER TABLE [rrhh].[proposal_collaborators] ENABLE TRIGGER [tr_proposal_collaborators_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[TR_proposal_collaborators_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[TR_proposal_collaborators_modified_at] ON [rrhh].[proposal_collaborators] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [rrhh].[proposal_collaborators] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [rrhh].[proposal_collaborators] ENABLE TRIGGER [TR_proposal_collaborators_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[trg_audit_rrhh_proposal_collaborators]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_rrhh_proposal_collaborators] ON [rrhh].[proposal_collaborators]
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
                    ''rrhh.proposal_collaborators'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [rrhh].[proposal_collaborators] ENABLE TRIGGER [trg_audit_rrhh_proposal_collaborators]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[proposal_impact_assessments]') AND type in (N'U'))
BEGIN
CREATE TABLE [rrhh].[proposal_impact_assessments](
	[id] [uniqueidentifier] NOT NULL,
	[proposal_id] [uniqueidentifier] NOT NULL,
	[assessment_date] [date] NOT NULL,
	[efficacy_level] [varchar](25) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[comments] [nvarchar](2000) COLLATE Modern_Spanish_CI_AS NULL,
	[savings_type] [varchar](25) COLLATE Modern_Spanish_CI_AS NULL,
	[base_quantity] [decimal](10, 2) NULL,
	[unit_cost_eur] [decimal](10, 2) NULL,
	[investment_eur] [decimal](10, 2) NOT NULL,
	[annual_impact_eur] [decimal](12, 2) NULL,
	[assessed_by] [uniqueidentifier] NOT NULL,
	[validated_by] [uniqueidentifier] NULL,
	[validated_at] [datetime2](3) NULL,
	[requires_cfo_approval] [bit] NOT NULL,
	[cfo_approved] [bit] NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NULL,
 CONSTRAINT [PK_proposal_impact] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[proposal_impact_assessments]') AND name = N'idx_FK_pia_proposal')
CREATE NONCLUSTERED INDEX [idx_FK_pia_proposal] ON [rrhh].[proposal_impact_assessments]
(
	[proposal_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[proposal_impact_assessments]') AND name = N'IX_proposal_impact_assessments_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_proposal_impact_assessments_company_id_fk] ON [rrhh].[proposal_impact_assessments]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__proposal_imp__id__17A421EC]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[proposal_impact_assessments] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__proposal___asses__18984625]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[proposal_impact_assessments] ADD  DEFAULT (CONVERT([date],getdate())) FOR [assessment_date]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__proposal___effic__198C6A5E]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[proposal_impact_assessments] ADD  DEFAULT ('pendiente') FOR [efficacy_level]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__proposal___inves__1A808E97]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[proposal_impact_assessments] ADD  DEFAULT ((0)) FOR [investment_eur]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__proposal___requi__1B74B2D0]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[proposal_impact_assessments] ADD  DEFAULT ((0)) FOR [requires_cfo_approval]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__proposal___is_ac__1C68D709]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[proposal_impact_assessments] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__proposal___creat__1D5CFB42]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[proposal_impact_assessments] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__proposal___creat__40B1EFCE]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[proposal_impact_assessments] ADD  DEFAULT (suser_sname()) FOR [created_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__proposal___modif__0B9FD468]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[proposal_impact_assessments] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__proposal___modif__429A3840]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[proposal_impact_assessments] ADD  DEFAULT (suser_sname()) FOR [modified_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_pia_proposal]') AND parent_object_id = OBJECT_ID(N'[rrhh].[proposal_impact_assessments]'))
ALTER TABLE [rrhh].[proposal_impact_assessments]  WITH CHECK ADD  CONSTRAINT [FK_pia_proposal] FOREIGN KEY([proposal_id])
REFERENCES [rrhh].[pgo_improvement_proposals] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_pia_proposal]') AND parent_object_id = OBJECT_ID(N'[rrhh].[proposal_impact_assessments]'))
ALTER TABLE [rrhh].[proposal_impact_assessments] CHECK CONSTRAINT [FK_pia_proposal]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_proposal_impact_assessments_company_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[proposal_impact_assessments]'))
ALTER TABLE [rrhh].[proposal_impact_assessments]  WITH CHECK ADD  CONSTRAINT [FK_proposal_impact_assessments_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_proposal_impact_assessments_company_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[proposal_impact_assessments]'))
ALTER TABLE [rrhh].[proposal_impact_assessments] CHECK CONSTRAINT [FK_proposal_impact_assessments_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CHK_rrhh_proposal_impact_assessments_base_quantity_nn]') AND parent_object_id = OBJECT_ID(N'[rrhh].[proposal_impact_assessments]'))
ALTER TABLE [rrhh].[proposal_impact_assessments]  WITH CHECK ADD  CONSTRAINT [CHK_rrhh_proposal_impact_assessments_base_quantity_nn] CHECK  (([base_quantity]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CHK_rrhh_proposal_impact_assessments_base_quantity_nn]') AND parent_object_id = OBJECT_ID(N'[rrhh].[proposal_impact_assessments]'))
ALTER TABLE [rrhh].[proposal_impact_assessments] CHECK CONSTRAINT [CHK_rrhh_proposal_impact_assessments_base_quantity_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CHK_rrhh_proposal_impact_assessments_unit_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[rrhh].[proposal_impact_assessments]'))
ALTER TABLE [rrhh].[proposal_impact_assessments]  WITH CHECK ADD  CONSTRAINT [CHK_rrhh_proposal_impact_assessments_unit_cost_eur_nn] CHECK  (([unit_cost_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CHK_rrhh_proposal_impact_assessments_unit_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[rrhh].[proposal_impact_assessments]'))
ALTER TABLE [rrhh].[proposal_impact_assessments] CHECK CONSTRAINT [CHK_rrhh_proposal_impact_assessments_unit_cost_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_pia_efficacy]') AND parent_object_id = OBJECT_ID(N'[rrhh].[proposal_impact_assessments]'))
ALTER TABLE [rrhh].[proposal_impact_assessments]  WITH CHECK ADD  CONSTRAINT [CK_pia_efficacy] CHECK  (([efficacy_level]='supera_expectativas' OR [efficacy_level]='total' OR [efficacy_level]='parcial' OR [efficacy_level]='nula' OR [efficacy_level]='pendiente'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_pia_efficacy]') AND parent_object_id = OBJECT_ID(N'[rrhh].[proposal_impact_assessments]'))
ALTER TABLE [rrhh].[proposal_impact_assessments] CHECK CONSTRAINT [CK_pia_efficacy]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_pia_savings]') AND parent_object_id = OBJECT_ID(N'[rrhh].[proposal_impact_assessments]'))
ALTER TABLE [rrhh].[proposal_impact_assessments]  WITH CHECK ADD  CONSTRAINT [CK_pia_savings] CHECK  (([savings_type] IS NULL OR ([savings_type]='quality_improvement' OR [savings_type]='risk_avoidance' OR [savings_type]='scrap_reduction' OR [savings_type]='soft_savings_horas' OR [savings_type]='hard_savings')))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_pia_savings]') AND parent_object_id = OBJECT_ID(N'[rrhh].[proposal_impact_assessments]'))
ALTER TABLE [rrhh].[proposal_impact_assessments] CHECK CONSTRAINT [CK_pia_savings]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_proposal_impact_assessments_investment_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[rrhh].[proposal_impact_assessments]'))
ALTER TABLE [rrhh].[proposal_impact_assessments]  WITH CHECK ADD  CONSTRAINT [CK_proposal_impact_assessments_investment_eur_nonneg] CHECK  (([investment_eur] IS NULL OR [investment_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_proposal_impact_assessments_investment_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[rrhh].[proposal_impact_assessments]'))
ALTER TABLE [rrhh].[proposal_impact_assessments] CHECK CONSTRAINT [CK_proposal_impact_assessments_investment_eur_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[tr_proposal_impact_assessments_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[tr_proposal_impact_assessments_audit] ON [rrhh].[proposal_impact_assessments] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''proposal_impact_assessments'', @op, SYSTEM_USER, ''rrhh'';
END' 
GO
ALTER TABLE [rrhh].[proposal_impact_assessments] ENABLE TRIGGER [tr_proposal_impact_assessments_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[TR_proposal_impact_assessments_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[TR_proposal_impact_assessments_modified_at] ON [rrhh].[proposal_impact_assessments] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [rrhh].[proposal_impact_assessments] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [rrhh].[proposal_impact_assessments] ENABLE TRIGGER [TR_proposal_impact_assessments_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[trg_audit_rrhh_proposal_impact_assessments]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_rrhh_proposal_impact_assessments] ON [rrhh].[proposal_impact_assessments]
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
                    ''rrhh.proposal_impact_assessments'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [rrhh].[proposal_impact_assessments] ENABLE TRIGGER [trg_audit_rrhh_proposal_impact_assessments]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[puestos]') AND type in (N'U'))
BEGIN
CREATE TABLE [rrhh].[puestos](
	[codigo] [varchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[nombre] [varchar](255) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[descripcion] [varchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[departamento] [varchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[salario_base_minimo] [decimal](10, 2) NULL,
	[salario_base_maximo] [decimal](10, 2) NULL,
	[iluo_requerida] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[horas_semanales_standard] [decimal](5, 2) NULL,
	[pagas_extras_anuales] [int] NULL,
	[bonus_iluo_percent] [decimal](5, 2) NULL,
	[created_at] [datetime2](3) NOT NULL,
	[updated_at] [datetime2](7) NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[codigo] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[puestos]') AND name = N'idx_puestos_departamento')
CREATE NONCLUSTERED INDEX [idx_puestos_departamento] ON [rrhh].[puestos]
(
	[departamento] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[puestos]') AND name = N'IX_puestos_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_puestos_company_id_fk] ON [rrhh].[puestos]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__puestos__horas_s__20E43EBA]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[puestos] ADD  DEFAULT ((40.00)) FOR [horas_semanales_standard]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__puestos__pagas_e__21D862F3]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[puestos] ADD  DEFAULT ((14)) FOR [pagas_extras_anuales]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__puestos__bonus_i__22CC872C]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[puestos] ADD  DEFAULT ((5.00)) FOR [bonus_iluo_percent]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__puestos__created__283C1316]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[puestos] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__puestos__updated__2930374F]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[puestos] ADD  DEFAULT (sysutcdatetime()) FOR [updated_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__puestos__created__4C23A27A]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[puestos] ADD  DEFAULT (suser_sname()) FOR [created_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__puestos__modifie__2A245B88]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[puestos] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__puestos__modifie__4E0BEAEC]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[puestos] ADD  DEFAULT (suser_sname()) FOR [modified_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__puestos__is_demo__2CE26350]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[puestos] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_puestos_company_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[puestos]'))
ALTER TABLE [rrhh].[puestos]  WITH CHECK ADD  CONSTRAINT [FK_puestos_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_puestos_company_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[puestos]'))
ALTER TABLE [rrhh].[puestos] CHECK CONSTRAINT [FK_puestos_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[chk_puestos_horas]') AND parent_object_id = OBJECT_ID(N'[rrhh].[puestos]'))
ALTER TABLE [rrhh].[puestos]  WITH CHECK ADD  CONSTRAINT [chk_puestos_horas] CHECK  (([horas_semanales_standard]>(0) AND [horas_semanales_standard]<=(40)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[chk_puestos_horas]') AND parent_object_id = OBJECT_ID(N'[rrhh].[puestos]'))
ALTER TABLE [rrhh].[puestos] CHECK CONSTRAINT [chk_puestos_horas]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[chk_puestos_iluo]') AND parent_object_id = OBJECT_ID(N'[rrhh].[puestos]'))
ALTER TABLE [rrhh].[puestos]  WITH CHECK ADD  CONSTRAINT [chk_puestos_iluo] CHECK  (([iluo_requerida] IS NULL OR ([iluo_requerida]='ILUO-P' OR [iluo_requerida]='ILUO-R' OR [iluo_requerida]='ILUO-O')))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[chk_puestos_iluo]') AND parent_object_id = OBJECT_ID(N'[rrhh].[puestos]'))
ALTER TABLE [rrhh].[puestos] CHECK CONSTRAINT [chk_puestos_iluo]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[chk_puestos_salario]') AND parent_object_id = OBJECT_ID(N'[rrhh].[puestos]'))
ALTER TABLE [rrhh].[puestos]  WITH CHECK ADD  CONSTRAINT [chk_puestos_salario] CHECK  (([salario_base_minimo] IS NULL OR [salario_base_maximo] IS NULL OR [salario_base_minimo]<=[salario_base_maximo]))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[chk_puestos_salario]') AND parent_object_id = OBJECT_ID(N'[rrhh].[puestos]'))
ALTER TABLE [rrhh].[puestos] CHECK CONSTRAINT [chk_puestos_salario]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_puestos_bonus_iluo_percent_pct]') AND parent_object_id = OBJECT_ID(N'[rrhh].[puestos]'))
ALTER TABLE [rrhh].[puestos]  WITH CHECK ADD  CONSTRAINT [CK_puestos_bonus_iluo_percent_pct] CHECK  (([bonus_iluo_percent] IS NULL OR [bonus_iluo_percent]>=(0) AND [bonus_iluo_percent]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_puestos_bonus_iluo_percent_pct]') AND parent_object_id = OBJECT_ID(N'[rrhh].[puestos]'))
ALTER TABLE [rrhh].[puestos] CHECK CONSTRAINT [CK_puestos_bonus_iluo_percent_pct]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[tr_puestos_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[tr_puestos_audit] ON [rrhh].[puestos] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''puestos'', @op, SYSTEM_USER, ''rrhh'';
END' 
GO
ALTER TABLE [rrhh].[puestos] ENABLE TRIGGER [tr_puestos_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[TR_puestos_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[TR_puestos_modified_at] ON [rrhh].[puestos] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [rrhh].[puestos] t
        INNER JOIN inserted i ON i.[codigo] = t.[codigo];
    END
END' 
GO
ALTER TABLE [rrhh].[puestos] ENABLE TRIGGER [TR_puestos_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[trg_audit_rrhh_puestos]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_rrhh_puestos] ON [rrhh].[puestos]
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
                    ''rrhh.puestos'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [rrhh].[puestos] ENABLE TRIGGER [trg_audit_rrhh_puestos]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[reputation_badges]') AND type in (N'U'))
BEGIN
CREATE TABLE [rrhh].[reputation_badges](
	[id] [uniqueidentifier] NOT NULL,
	[badge_code] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[badge_name] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[badge_category] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[award_trigger] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[icon_code] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[points_value] [int] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[modified_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_reputation_badges] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_badge_code] UNIQUE NONCLUSTERED 
(
	[badge_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[reputation_badges]') AND name = N'IX_reputation_badges_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_reputation_badges_company_id_fk] ON [rrhh].[reputation_badges]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[reputation_badges]') AND name = N'IX_reputation_badges_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_reputation_badges_created_by_fk] ON [rrhh].[reputation_badges]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__reputation_b__id__3414ACBA]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[reputation_badges] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__reputatio__point__3508D0F3]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[reputation_badges] ADD  DEFAULT ((0)) FOR [points_value]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__reputatio__creat__35FCF52C]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[reputation_badges] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__reputatio__modif__36F11965]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[reputation_badges] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__reputatio__is_ac__37E53D9E]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[reputation_badges] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__reputatio__is_de__2DD68789]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[reputation_badges] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_reputation_badges_company_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[reputation_badges]'))
ALTER TABLE [rrhh].[reputation_badges]  WITH CHECK ADD  CONSTRAINT [FK_reputation_badges_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_reputation_badges_company_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[reputation_badges]'))
ALTER TABLE [rrhh].[reputation_badges] CHECK CONSTRAINT [FK_reputation_badges_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_reputation_badges_created_by]') AND parent_object_id = OBJECT_ID(N'[rrhh].[reputation_badges]'))
ALTER TABLE [rrhh].[reputation_badges]  WITH CHECK ADD  CONSTRAINT [FK_reputation_badges_created_by] FOREIGN KEY([created_by])
REFERENCES [dome_iam].[users] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_reputation_badges_created_by]') AND parent_object_id = OBJECT_ID(N'[rrhh].[reputation_badges]'))
ALTER TABLE [rrhh].[reputation_badges] CHECK CONSTRAINT [FK_reputation_badges_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_badge_category]') AND parent_object_id = OBJECT_ID(N'[rrhh].[reputation_badges]'))
ALTER TABLE [rrhh].[reputation_badges]  WITH CHECK ADD  CONSTRAINT [ck_badge_category] CHECK  (([badge_category]='pgo' OR [badge_category]='wellbeing' OR [badge_category]='teamwork' OR [badge_category]='generosity' OR [badge_category]='quality' OR [badge_category]='knowledge' OR [badge_category]='reliability' OR [badge_category]='safety' OR [badge_category]='innovation' OR [badge_category]='mentoring'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_badge_category]') AND parent_object_id = OBJECT_ID(N'[rrhh].[reputation_badges]'))
ALTER TABLE [rrhh].[reputation_badges] CHECK CONSTRAINT [ck_badge_category]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_badge_points]') AND parent_object_id = OBJECT_ID(N'[rrhh].[reputation_badges]'))
ALTER TABLE [rrhh].[reputation_badges]  WITH CHECK ADD  CONSTRAINT [ck_badge_points] CHECK  (([points_value]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_badge_points]') AND parent_object_id = OBJECT_ID(N'[rrhh].[reputation_badges]'))
ALTER TABLE [rrhh].[reputation_badges] CHECK CONSTRAINT [ck_badge_points]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_badge_trigger]') AND parent_object_id = OBJECT_ID(N'[rrhh].[reputation_badges]'))
ALTER TABLE [rrhh].[reputation_badges]  WITH CHECK ADD  CONSTRAINT [ck_badge_trigger] CHECK  (([award_trigger]='client_mention' OR [award_trigger]='ifc_excellent_30d' OR [award_trigger]='recognitions_given_10' OR [award_trigger]='teaching_hours_20' OR [award_trigger]='kaizen_completed' OR [award_trigger]='auto_recognition_3' OR [award_trigger]='peer_vote' OR [award_trigger]='manual' OR [award_trigger]='automatic'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_badge_trigger]') AND parent_object_id = OBJECT_ID(N'[rrhh].[reputation_badges]'))
ALTER TABLE [rrhh].[reputation_badges] CHECK CONSTRAINT [ck_badge_trigger]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[tr_reputation_badges_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[tr_reputation_badges_audit] ON [rrhh].[reputation_badges]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''reputation_badges'', @id, @op, SYSTEM_USER, N''rrhh'')
        END' 
GO
ALTER TABLE [rrhh].[reputation_badges] ENABLE TRIGGER [tr_reputation_badges_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[TR_reputation_badges_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[TR_reputation_badges_modified_at] ON [rrhh].[reputation_badges] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [rrhh].[reputation_badges] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [rrhh].[reputation_badges] ENABLE TRIGGER [TR_reputation_badges_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[trg_audit_rrhh_reputation_badges]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_rrhh_reputation_badges] ON [rrhh].[reputation_badges]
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
                    ''rrhh.reputation_badges'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [rrhh].[reputation_badges] ENABLE TRIGGER [trg_audit_rrhh_reputation_badges]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[risk_assessments]') AND type in (N'U'))
BEGIN
CREATE TABLE [rrhh].[risk_assessments](
	[id] [uniqueidentifier] NOT NULL,
	[assessment_code] [varchar](15) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[assessment_date] [date] NOT NULL,
	[area] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[workstation] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[machine_id] [uniqueidentifier] NULL,
	[hazard_description] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[hazard_category] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[probability] [tinyint] NOT NULL,
	[severity_score] [tinyint] NOT NULL,
	[exposure] [tinyint] NOT NULL,
	[risk_score]  AS (([probability]*[severity_score])*[exposure]) PERSISTED,
	[risk_level]  AS (case when ([probability]*[severity_score])*[exposure]>=(60) then 'intolerable' when ([probability]*[severity_score])*[exposure]>=(30) then 'high' when ([probability]*[severity_score])*[exposure]>=(10) then 'medium' else 'low' end) PERSISTED NOT NULL,
	[existing_controls] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[control_hierarchy] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[proposed_controls] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[responsible_id] [uniqueidentifier] NULL,
	[implementation_date] [date] NULL,
	[residual_probability] [tinyint] NULL,
	[residual_severity] [tinyint] NULL,
	[residual_risk_score]  AS ([residual_probability]*[residual_severity]),
	[status] [varchar](15) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[assessed_by] [uniqueidentifier] NULL,
	[next_review_date] [date] NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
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
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[risk_assessments]') AND name = N'idx_FK__risk_asse__asses__231FF639')
CREATE NONCLUSTERED INDEX [idx_FK__risk_asse__asses__231FF639] ON [rrhh].[risk_assessments]
(
	[assessed_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[risk_assessments]') AND name = N'idx_FK__risk_asse__machi__19968BFF')
CREATE NONCLUSTERED INDEX [idx_FK__risk_asse__machi__19968BFF] ON [rrhh].[risk_assessments]
(
	[machine_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[risk_assessments]') AND name = N'idx_FK__risk_asse__respo__2043898E')
CREATE NONCLUSTERED INDEX [idx_FK__risk_asse__respo__2043898E] ON [rrhh].[risk_assessments]
(
	[responsible_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[risk_assessments]') AND name = N'ix_ra_area')
CREATE NONCLUSTERED INDEX [ix_ra_area] ON [rrhh].[risk_assessments]
(
	[area] ASC,
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[risk_assessments]') AND name = N'ix_ra_review')
CREATE NONCLUSTERED INDEX [ix_ra_review] ON [rrhh].[risk_assessments]
(
	[next_review_date] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ARITHABORT ON
SET CONCAT_NULL_YIELDS_NULL ON
SET QUOTED_IDENTIFIER ON
SET ANSI_NULLS ON
SET ANSI_PADDING ON
SET ANSI_WARNINGS ON
SET NUMERIC_ROUNDABORT OFF

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[risk_assessments]') AND name = N'ix_ra_risk')
CREATE NONCLUSTERED INDEX [ix_ra_risk] ON [rrhh].[risk_assessments]
(
	[risk_score] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[risk_assessments]') AND name = N'IX_risk_assessments_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_risk_assessments_company_id_fk] ON [rrhh].[risk_assessments]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__risk_assessm__id__17AE438D]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[risk_assessments] ADD  DEFAULT (newid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__risk_asse__expos__1D671CE3]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[risk_assessments] ADD  DEFAULT ((1)) FOR [exposure]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__risk_asse__statu__2137ADC7]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[risk_assessments] ADD  DEFAULT ('identified') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__risk_asse__is_ac__24141A72]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[risk_assessments] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__risk_asse__creat__25083EAB]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[risk_assessments] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__risk_asse__modif__25FC62E4]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[risk_assessments] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__risk_asse__creat__438E5C79]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[risk_assessments] ADD  DEFAULT (suser_sname()) FOR [created_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__risk_asse__modif__448280B2]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[risk_assessments] ADD  DEFAULT (suser_sname()) FOR [modified_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__risk_asse__is_de__2ECAABC2]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[risk_assessments] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK__risk_asse__asses__231FF639]') AND parent_object_id = OBJECT_ID(N'[rrhh].[risk_assessments]'))
ALTER TABLE [rrhh].[risk_assessments]  WITH CHECK ADD FOREIGN KEY([assessed_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK__risk_asse__machi__19968BFF]') AND parent_object_id = OBJECT_ID(N'[rrhh].[risk_assessments]'))
ALTER TABLE [rrhh].[risk_assessments]  WITH CHECK ADD FOREIGN KEY([machine_id])
REFERENCES [master].[machines] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK__risk_asse__respo__2043898E]') AND parent_object_id = OBJECT_ID(N'[rrhh].[risk_assessments]'))
ALTER TABLE [rrhh].[risk_assessments]  WITH CHECK ADD FOREIGN KEY([responsible_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_rrhh_risk_assessments_company]') AND parent_object_id = OBJECT_ID(N'[rrhh].[risk_assessments]'))
ALTER TABLE [rrhh].[risk_assessments]  WITH CHECK ADD  CONSTRAINT [FK_rrhh_risk_assessments_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_rrhh_risk_assessments_company]') AND parent_object_id = OBJECT_ID(N'[rrhh].[risk_assessments]'))
ALTER TABLE [rrhh].[risk_assessments] CHECK CONSTRAINT [FK_rrhh_risk_assessments_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_ra_exp]') AND parent_object_id = OBJECT_ID(N'[rrhh].[risk_assessments]'))
ALTER TABLE [rrhh].[risk_assessments]  WITH CHECK ADD  CONSTRAINT [ck_ra_exp] CHECK  (([exposure]>=(1) AND [exposure]<=(5)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_ra_exp]') AND parent_object_id = OBJECT_ID(N'[rrhh].[risk_assessments]'))
ALTER TABLE [rrhh].[risk_assessments] CHECK CONSTRAINT [ck_ra_exp]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_ra_hazcat]') AND parent_object_id = OBJECT_ID(N'[rrhh].[risk_assessments]'))
ALTER TABLE [rrhh].[risk_assessments]  WITH CHECK ADD  CONSTRAINT [ck_ra_hazcat] CHECK  (([hazard_category]='other' OR [hazard_category]='explosion' OR [hazard_category]='fire' OR [hazard_category]='confined_space' OR [hazard_category]='fall_level' OR [hazard_category]='fall_height' OR [hazard_category]='radiation' OR [hazard_category]='vibration' OR [hazard_category]='noise' OR [hazard_category]='thermal' OR [hazard_category]='psychosocial' OR [hazard_category]='ergonomic' OR [hazard_category]='biological' OR [hazard_category]='chemical' OR [hazard_category]='electrical' OR [hazard_category]='mechanical'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_ra_hazcat]') AND parent_object_id = OBJECT_ID(N'[rrhh].[risk_assessments]'))
ALTER TABLE [rrhh].[risk_assessments] CHECK CONSTRAINT [ck_ra_hazcat]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_ra_hierarchy]') AND parent_object_id = OBJECT_ID(N'[rrhh].[risk_assessments]'))
ALTER TABLE [rrhh].[risk_assessments]  WITH CHECK ADD  CONSTRAINT [ck_ra_hierarchy] CHECK  (([control_hierarchy]='ppe' OR [control_hierarchy]='administrative' OR [control_hierarchy]='engineering' OR [control_hierarchy]='substitution' OR [control_hierarchy]='elimination'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_ra_hierarchy]') AND parent_object_id = OBJECT_ID(N'[rrhh].[risk_assessments]'))
ALTER TABLE [rrhh].[risk_assessments] CHECK CONSTRAINT [ck_ra_hierarchy]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_ra_prob]') AND parent_object_id = OBJECT_ID(N'[rrhh].[risk_assessments]'))
ALTER TABLE [rrhh].[risk_assessments]  WITH CHECK ADD  CONSTRAINT [ck_ra_prob] CHECK  (([probability]>=(1) AND [probability]<=(5)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_ra_prob]') AND parent_object_id = OBJECT_ID(N'[rrhh].[risk_assessments]'))
ALTER TABLE [rrhh].[risk_assessments] CHECK CONSTRAINT [ck_ra_prob]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_ra_sev]') AND parent_object_id = OBJECT_ID(N'[rrhh].[risk_assessments]'))
ALTER TABLE [rrhh].[risk_assessments]  WITH CHECK ADD  CONSTRAINT [ck_ra_sev] CHECK  (([severity_score]>=(1) AND [severity_score]<=(5)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_ra_sev]') AND parent_object_id = OBJECT_ID(N'[rrhh].[risk_assessments]'))
ALTER TABLE [rrhh].[risk_assessments] CHECK CONSTRAINT [ck_ra_sev]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_ra_status]') AND parent_object_id = OBJECT_ID(N'[rrhh].[risk_assessments]'))
ALTER TABLE [rrhh].[risk_assessments]  WITH CHECK ADD  CONSTRAINT [ck_ra_status] CHECK  (([status]='closed' OR [status]='verified' OR [status]='implemented' OR [status]='controls_planned' OR [status]='assessed' OR [status]='identified'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_ra_status]') AND parent_object_id = OBJECT_ID(N'[rrhh].[risk_assessments]'))
ALTER TABLE [rrhh].[risk_assessments] CHECK CONSTRAINT [ck_ra_status]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[tr_risk_assessments_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[tr_risk_assessments_audit] ON [rrhh].[risk_assessments] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''risk_assessments'', @op, SYSTEM_USER, ''rrhh'';
END' 
GO
ALTER TABLE [rrhh].[risk_assessments] ENABLE TRIGGER [tr_risk_assessments_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[TR_risk_assessments_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[TR_risk_assessments_modified_at] ON [rrhh].[risk_assessments] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [rrhh].[risk_assessments] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [rrhh].[risk_assessments] ENABLE TRIGGER [TR_risk_assessments_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[trg_audit_rrhh_risk_assessments]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_rrhh_risk_assessments] ON [rrhh].[risk_assessments]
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
                    ''rrhh.risk_assessments'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [rrhh].[risk_assessments] ENABLE TRIGGER [trg_audit_rrhh_risk_assessments]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[safety_training_attendees]') AND type in (N'U'))
BEGIN
CREATE TABLE [rrhh].[safety_training_attendees](
	[id] [uniqueidentifier] NOT NULL,
	[training_id] [uniqueidentifier] NOT NULL,
	[staff_id] [uniqueidentifier] NOT NULL,
	[attended] [bit] NOT NULL,
	[passed] [bit] NULL,
	[score] [decimal](5, 2) NULL,
	[certificate_code] [varchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[certificate_expiry] [date] NULL,
	[notes] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_training_staff] UNIQUE NONCLUSTERED 
(
	[training_id] ASC,
	[staff_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[safety_training_attendees]') AND name = N'IX_safety_training_attendees_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_safety_training_attendees_company_id_fk] ON [rrhh].[safety_training_attendees]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[safety_training_attendees]') AND name = N'ix_sta_staff')
CREATE NONCLUSTERED INDEX [ix_sta_staff] ON [rrhh].[safety_training_attendees]
(
	[staff_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__safety_train__id__3632CAAD]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[safety_training_attendees] ADD  DEFAULT (newid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__safety_tr__atten__390F3758]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[safety_training_attendees] ADD  DEFAULT ((0)) FOR [attended]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__safety_tr__creat__3A035B91]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[safety_training_attendees] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__safety_tr__creat__57955526]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[safety_training_attendees] ADD  DEFAULT (suser_sname()) FOR [created_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__safety_tr__modif__6ECE8B90]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[safety_training_attendees] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__safety_tr__modif__597D9D98]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[safety_training_attendees] ADD  DEFAULT (suser_sname()) FOR [modified_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__safety_tr__is_de__2FBECFFB]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[safety_training_attendees] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK__safety_tr__staff__381B131F]') AND parent_object_id = OBJECT_ID(N'[rrhh].[safety_training_attendees]'))
ALTER TABLE [rrhh].[safety_training_attendees]  WITH CHECK ADD FOREIGN KEY([staff_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK__safety_tr__train__3726EEE6]') AND parent_object_id = OBJECT_ID(N'[rrhh].[safety_training_attendees]'))
ALTER TABLE [rrhh].[safety_training_attendees]  WITH CHECK ADD FOREIGN KEY([training_id])
REFERENCES [rrhh].[safety_trainings] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_safety_training_attendees_company_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[safety_training_attendees]'))
ALTER TABLE [rrhh].[safety_training_attendees]  WITH CHECK ADD  CONSTRAINT [FK_safety_training_attendees_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_safety_training_attendees_company_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[safety_training_attendees]'))
ALTER TABLE [rrhh].[safety_training_attendees] CHECK CONSTRAINT [FK_safety_training_attendees_company_id]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[tr_safety_training_attendees_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[tr_safety_training_attendees_audit] ON [rrhh].[safety_training_attendees]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''safety_training_attendees'', @id, @op, SYSTEM_USER, N''rrhh'')
        END' 
GO
ALTER TABLE [rrhh].[safety_training_attendees] ENABLE TRIGGER [tr_safety_training_attendees_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[TR_safety_training_attendees_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[TR_safety_training_attendees_modified_at] ON [rrhh].[safety_training_attendees] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [rrhh].[safety_training_attendees] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [rrhh].[safety_training_attendees] ENABLE TRIGGER [TR_safety_training_attendees_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[trg_audit_rrhh_safety_training_attendees]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_rrhh_safety_training_attendees] ON [rrhh].[safety_training_attendees]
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
                    ''rrhh.safety_training_attendees'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [rrhh].[safety_training_attendees] ENABLE TRIGGER [trg_audit_rrhh_safety_training_attendees]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[safety_trainings]') AND type in (N'U'))
BEGIN
CREATE TABLE [rrhh].[safety_trainings](
	[id] [uniqueidentifier] NOT NULL,
	[training_code] [varchar](15) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[training_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[title] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NULL,
	[scheduled_date] [date] NOT NULL,
	[duration_hours] [decimal](4, 1) NOT NULL,
	[trainer_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[trainer_external] [bit] NOT NULL,
	[location] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[max_participants] [int] NULL,
	[is_mandatory] [bit] NOT NULL,
	[recurrence_months] [int] NULL,
	[status] [varchar](15) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[completed_at] [datetime2](7) NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[created_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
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
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[safety_trainings]') AND name = N'idx_FK__safety_tr__creat__2F85CD1E')
CREATE NONCLUSTERED INDEX [idx_FK__safety_tr__creat__2F85CD1E] ON [rrhh].[safety_trainings]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[safety_trainings]') AND name = N'idx_FK_rrhh_safety_trainings_company')
CREATE NONCLUSTERED INDEX [idx_FK_rrhh_safety_trainings_company] ON [rrhh].[safety_trainings]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__safety_train__id__28D8CF8F]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[safety_trainings] ADD  DEFAULT (newid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__safety_tr__train__2BB53C3A]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[safety_trainings] ADD  DEFAULT ((0)) FOR [trainer_external]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__safety_tr__is_ma__2CA96073]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[safety_trainings] ADD  DEFAULT ((1)) FOR [is_mandatory]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__safety_tr__statu__2D9D84AC]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[safety_trainings] ADD  DEFAULT ('planned') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__safety_tr__is_ac__3079F157]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[safety_trainings] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__safety_tr__creat__316E1590]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[safety_trainings] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__safety_tr__modif__326239C9]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[safety_trainings] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__safety_tr__modif__51DC7BD0]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[safety_trainings] ADD  DEFAULT (suser_sname()) FOR [modified_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__safety_tr__is_de__30B2F434]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[safety_trainings] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK__safety_tr__creat__2F85CD1E]') AND parent_object_id = OBJECT_ID(N'[rrhh].[safety_trainings]'))
ALTER TABLE [rrhh].[safety_trainings]  WITH CHECK ADD FOREIGN KEY([created_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_rrhh_safety_trainings_company]') AND parent_object_id = OBJECT_ID(N'[rrhh].[safety_trainings]'))
ALTER TABLE [rrhh].[safety_trainings]  WITH CHECK ADD  CONSTRAINT [FK_rrhh_safety_trainings_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_rrhh_safety_trainings_company]') AND parent_object_id = OBJECT_ID(N'[rrhh].[safety_trainings]'))
ALTER TABLE [rrhh].[safety_trainings] CHECK CONSTRAINT [FK_rrhh_safety_trainings_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_safety_trainings_duration_hours_nonneg]') AND parent_object_id = OBJECT_ID(N'[rrhh].[safety_trainings]'))
ALTER TABLE [rrhh].[safety_trainings]  WITH CHECK ADD  CONSTRAINT [CK_safety_trainings_duration_hours_nonneg] CHECK  (([duration_hours] IS NULL OR [duration_hours]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_safety_trainings_duration_hours_nonneg]') AND parent_object_id = OBJECT_ID(N'[rrhh].[safety_trainings]'))
ALTER TABLE [rrhh].[safety_trainings] CHECK CONSTRAINT [CK_safety_trainings_duration_hours_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_st_status]') AND parent_object_id = OBJECT_ID(N'[rrhh].[safety_trainings]'))
ALTER TABLE [rrhh].[safety_trainings]  WITH CHECK ADD  CONSTRAINT [ck_st_status] CHECK  (([status]='cancelled' OR [status]='completed' OR [status]='confirmed' OR [status]='planned'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_st_status]') AND parent_object_id = OBJECT_ID(N'[rrhh].[safety_trainings]'))
ALTER TABLE [rrhh].[safety_trainings] CHECK CONSTRAINT [ck_st_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_st_type]') AND parent_object_id = OBJECT_ID(N'[rrhh].[safety_trainings]'))
ALTER TABLE [rrhh].[safety_trainings]  WITH CHECK ADD  CONSTRAINT [ck_st_type] CHECK  (([training_type]='general_induction' OR [training_type]='manual_handling' OR [training_type]='noise_protection' OR [training_type]='environmental' OR [training_type]='risk_assessment' OR [training_type]='emergency_response' OR [training_type]='crane_operation' OR [training_type]='forklift' OR [training_type]='machine_safety' OR [training_type]='ergonomics' OR [training_type]='ppe_usage' OR [training_type]='electrical_safety' OR [training_type]='work_at_height' OR [training_type]='confined_space' OR [training_type]='loto' OR [training_type]='chemical_hazard' OR [training_type]='fire_evacuation' OR [training_type]='first_aid'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_st_type]') AND parent_object_id = OBJECT_ID(N'[rrhh].[safety_trainings]'))
ALTER TABLE [rrhh].[safety_trainings] CHECK CONSTRAINT [ck_st_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[tr_safety_trainings_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[tr_safety_trainings_audit] ON [rrhh].[safety_trainings] AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    DECLARE @op VARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op = ''INSERT'';
    ELSE IF EXISTS(SELECT 1 FROM deleted) SET @op = ''DELETE'';
    INSERT INTO dbo.audit_ledger (table_name, operation, user_name, schema_name)
    SELECT ''safety_trainings'', @op, SYSTEM_USER, ''rrhh'';
END' 
GO
ALTER TABLE [rrhh].[safety_trainings] ENABLE TRIGGER [tr_safety_trainings_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[TR_safety_trainings_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[TR_safety_trainings_modified_at] ON [rrhh].[safety_trainings] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [rrhh].[safety_trainings] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [rrhh].[safety_trainings] ENABLE TRIGGER [TR_safety_trainings_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[trg_audit_rrhh_safety_trainings]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_rrhh_safety_trainings] ON [rrhh].[safety_trainings]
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
                    ''rrhh.safety_trainings'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [rrhh].[safety_trainings] ENABLE TRIGGER [trg_audit_rrhh_safety_trainings]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[salary_groups]') AND type in (N'U'))
BEGIN
CREATE TABLE [rrhh].[salary_groups](
	[id] [uniqueidentifier] NOT NULL,
	[group_code] [varchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[group_name] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[category_description] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[base_salary_annual_eur] [decimal](10, 2) NOT NULL,
	[extra_payments_count] [tinyint] NOT NULL,
	[extra_payment_amount_eur] [decimal](10, 2) NOT NULL,
	[total_annual_eur]  AS ([base_salary_annual_eur]+[extra_payment_amount_eur]*[extra_payments_count]) PERSISTED,
	[effective_date] [date] NOT NULL,
	[expiry_date] [date] NULL,
	[convenio_reference] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[seniority_plus_per_year_eur] [decimal](10, 2) NULL,
	[extra_payments_eur] [decimal](10, 2) NULL,
	[transport_plus_eur] [decimal](10, 2) NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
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
	[group_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[salary_groups]') AND name = N'IX_salary_groups_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_salary_groups_company_id_fk] ON [rrhh].[salary_groups]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__salary_group__id__79DF8032]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[salary_groups] ADD  DEFAULT (newid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__salary_gr__extra__7BC7C8A4]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[salary_groups] ADD  DEFAULT ((2)) FOR [extra_payments_count]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__salary_gr__extra__7DB01116]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[salary_groups] ADD  DEFAULT ((0)) FOR [extra_payment_amount_eur]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__salary_gr__is_ac__7F985988]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[salary_groups] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__salary_gr__creat__008C7DC1]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[salary_groups] ADD  DEFAULT (getutcdate()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__salary_gr__senio__72FD7879]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[salary_groups] ADD  DEFAULT ((0)) FOR [seniority_plus_per_year_eur]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__salary_gr__extra__73F19CB2]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[salary_groups] ADD  DEFAULT ((0)) FOR [extra_payments_eur]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__salary_gr__trans__74E5C0EB]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[salary_groups] ADD  DEFAULT ((0)) FOR [transport_plus_eur]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__salary_gr__modif__61FEA057]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[salary_groups] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__salary_gr__is_de__31A7186D]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[salary_groups] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_salary_groups_company_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[salary_groups]'))
ALTER TABLE [rrhh].[salary_groups]  WITH CHECK ADD  CONSTRAINT [FK_salary_groups_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_salary_groups_company_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[salary_groups]'))
ALTER TABLE [rrhh].[salary_groups] CHECK CONSTRAINT [FK_salary_groups_company_id]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK__salary_gr__base___7AD3A46B]') AND parent_object_id = OBJECT_ID(N'[rrhh].[salary_groups]'))
ALTER TABLE [rrhh].[salary_groups]  WITH CHECK ADD CHECK  (([base_salary_annual_eur]>(0)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK__salary_gr__extra__7CBBECDD]') AND parent_object_id = OBJECT_ID(N'[rrhh].[salary_groups]'))
ALTER TABLE [rrhh].[salary_groups]  WITH CHECK ADD CHECK  (([extra_payments_count]>=(2)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK__salary_gr__extra__7EA4354F]') AND parent_object_id = OBJECT_ID(N'[rrhh].[salary_groups]'))
ALTER TABLE [rrhh].[salary_groups]  WITH CHECK ADD CHECK  (([extra_payment_amount_eur]>=(0)))
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_salary_groups_base_salary_annual_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[rrhh].[salary_groups]'))
ALTER TABLE [rrhh].[salary_groups]  WITH CHECK ADD  CONSTRAINT [CK_salary_groups_base_salary_annual_eur_nonneg] CHECK  (([base_salary_annual_eur] IS NULL OR [base_salary_annual_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_salary_groups_base_salary_annual_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[rrhh].[salary_groups]'))
ALTER TABLE [rrhh].[salary_groups] CHECK CONSTRAINT [CK_salary_groups_base_salary_annual_eur_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_salary_groups_extra_payments_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[rrhh].[salary_groups]'))
ALTER TABLE [rrhh].[salary_groups]  WITH CHECK ADD  CONSTRAINT [CK_salary_groups_extra_payments_eur_nonneg] CHECK  (([extra_payments_eur] IS NULL OR [extra_payments_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_salary_groups_extra_payments_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[rrhh].[salary_groups]'))
ALTER TABLE [rrhh].[salary_groups] CHECK CONSTRAINT [CK_salary_groups_extra_payments_eur_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_salary_groups_seniority_plus_per_year_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[rrhh].[salary_groups]'))
ALTER TABLE [rrhh].[salary_groups]  WITH CHECK ADD  CONSTRAINT [CK_salary_groups_seniority_plus_per_year_eur_nonneg] CHECK  (([seniority_plus_per_year_eur] IS NULL OR [seniority_plus_per_year_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_salary_groups_seniority_plus_per_year_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[rrhh].[salary_groups]'))
ALTER TABLE [rrhh].[salary_groups] CHECK CONSTRAINT [CK_salary_groups_seniority_plus_per_year_eur_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_salary_groups_total_nonneg]') AND parent_object_id = OBJECT_ID(N'[rrhh].[salary_groups]'))
ALTER TABLE [rrhh].[salary_groups]  WITH CHECK ADD  CONSTRAINT [CK_salary_groups_total_nonneg] CHECK  (([total_annual_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_salary_groups_total_nonneg]') AND parent_object_id = OBJECT_ID(N'[rrhh].[salary_groups]'))
ALTER TABLE [rrhh].[salary_groups] CHECK CONSTRAINT [CK_salary_groups_total_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_salary_groups_transport_plus_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[rrhh].[salary_groups]'))
ALTER TABLE [rrhh].[salary_groups]  WITH CHECK ADD  CONSTRAINT [CK_salary_groups_transport_plus_eur_nonneg] CHECK  (([transport_plus_eur] IS NULL OR [transport_plus_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_salary_groups_transport_plus_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[rrhh].[salary_groups]'))
ALTER TABLE [rrhh].[salary_groups] CHECK CONSTRAINT [CK_salary_groups_transport_plus_eur_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[tr_salary_groups_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[tr_salary_groups_audit] ON [rrhh].[salary_groups]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''salary_groups'', @id, @op, SYSTEM_USER, N''rrhh'')
        END' 
GO
ALTER TABLE [rrhh].[salary_groups] ENABLE TRIGGER [tr_salary_groups_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[TR_salary_groups_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[TR_salary_groups_modified_at] ON [rrhh].[salary_groups] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [rrhh].[salary_groups] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [rrhh].[salary_groups] ENABLE TRIGGER [TR_salary_groups_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[trg_audit_rrhh_salary_groups]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_rrhh_salary_groups] ON [rrhh].[salary_groups]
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
                    ''rrhh.salary_groups'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [rrhh].[salary_groups] ENABLE TRIGGER [trg_audit_rrhh_salary_groups]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[sensitive_data_access_log]') AND type in (N'U'))
BEGIN
CREATE TABLE [rrhh].[sensitive_data_access_log](
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[access_uuid] [uniqueidentifier] NOT NULL,
	[accessor_user_id] [uniqueidentifier] NOT NULL,
	[accessed_staff_id] [uniqueidentifier] NOT NULL,
	[data_category] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[access_reason] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[accessed_at_utc] [datetime2](7) NOT NULL,
	[caja_id] [uniqueidentifier] NOT NULL,
	[cosign_signature] [varbinary](max) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[is_demo_data] [bit] NOT NULL,
	[created_at_utc] [datetime2](7) NOT NULL,
 CONSTRAINT [PK_sensitive_data_access_log] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_sensitive_data_access_log_uuid] UNIQUE NONCLUSTERED 
(
	[access_uuid] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[sensitive_data_access_log]') AND name = N'IX_sdal_accessed')
CREATE NONCLUSTERED INDEX [IX_sdal_accessed] ON [rrhh].[sensitive_data_access_log]
(
	[accessed_staff_id] ASC,
	[data_category] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[sensitive_data_access_log]') AND name = N'IX_sdal_accessor_ts')
CREATE NONCLUSTERED INDEX [IX_sdal_accessor_ts] ON [rrhh].[sensitive_data_access_log]
(
	[accessor_user_id] ASC,
	[accessed_at_utc] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[sensitive_data_access_log]') AND name = N'IX_sdal_company')
CREATE NONCLUSTERED INDEX [IX_sdal_company] ON [rrhh].[sensitive_data_access_log]
(
	[company_id] ASC,
	[accessed_at_utc] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF_sdal_is_demo]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[sensitive_data_access_log] ADD  CONSTRAINT [DF_sdal_is_demo]  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF_sdal_created_at]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[sensitive_data_access_log] ADD  CONSTRAINT [DF_sdal_created_at]  DEFAULT (sysutcdatetime()) FOR [created_at_utc]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_sdal_box]') AND parent_object_id = OBJECT_ID(N'[rrhh].[sensitive_data_access_log]'))
ALTER TABLE [rrhh].[sensitive_data_access_log]  WITH CHECK ADD  CONSTRAINT [FK_sdal_box] FOREIGN KEY([caja_id])
REFERENCES [nexus].[boxes] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_sdal_box]') AND parent_object_id = OBJECT_ID(N'[rrhh].[sensitive_data_access_log]'))
ALTER TABLE [rrhh].[sensitive_data_access_log] CHECK CONSTRAINT [FK_sdal_box]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_sdal_accessed_not_future]') AND parent_object_id = OBJECT_ID(N'[rrhh].[sensitive_data_access_log]'))
ALTER TABLE [rrhh].[sensitive_data_access_log]  WITH CHECK ADD  CONSTRAINT [CK_sdal_accessed_not_future] CHECK  (([accessed_at_utc]<=dateadd(minute,(5),sysutcdatetime())))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_sdal_accessed_not_future]') AND parent_object_id = OBJECT_ID(N'[rrhh].[sensitive_data_access_log]'))
ALTER TABLE [rrhh].[sensitive_data_access_log] CHECK CONSTRAINT [CK_sdal_accessed_not_future]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_sdal_data_category]') AND parent_object_id = OBJECT_ID(N'[rrhh].[sensitive_data_access_log]'))
ALTER TABLE [rrhh].[sensitive_data_access_log]  WITH CHECK ADD  CONSTRAINT [CK_sdal_data_category] CHECK  (([data_category]=N'EVAL_PGO' OR [data_category]=N'BIOMETRICO' OR [data_category]=N'SALARIAL' OR [data_category]=N'MEDICO'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_sdal_data_category]') AND parent_object_id = OBJECT_ID(N'[rrhh].[sensitive_data_access_log]'))
ALTER TABLE [rrhh].[sensitive_data_access_log] CHECK CONSTRAINT [CK_sdal_data_category]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[trg_audit_rrhh_sensitive_data_access_log]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[trg_audit_rrhh_sensitive_data_access_log] ON [rrhh].[sensitive_data_access_log]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''rrhh.sensitive_data_access_log'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [rrhh].[sensitive_data_access_log] ENABLE TRIGGER [trg_audit_rrhh_sensitive_data_access_log]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[sensitive_data_access_log_outbox]') AND type in (N'U'))
BEGIN
CREATE TABLE [rrhh].[sensitive_data_access_log_outbox](
	[id] [bigint] IDENTITY(1,1) NOT NULL,
	[access_uuid] [uniqueidentifier] NOT NULL,
	[accessor_user_id] [uniqueidentifier] NOT NULL,
	[accessed_staff_id] [uniqueidentifier] NOT NULL,
	[data_category] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[access_reason] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[accessed_at_utc] [datetime2](7) NOT NULL,
	[caja_id] [uniqueidentifier] NOT NULL,
	[cosign_signature] [varbinary](max) NOT NULL,
	[sync_status] [nvarchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[synced_at_hub_utc] [datetime2](7) NULL,
	[hub_access_id] [bigint] NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[is_demo_data] [bit] NOT NULL,
	[created_at_utc] [datetime2](7) NOT NULL,
 CONSTRAINT [PK_sensitive_data_access_log_outbox] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_sensitive_data_access_log_outbox_uuid] UNIQUE NONCLUSTERED 
(
	[access_uuid] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[sensitive_data_access_log_outbox]') AND name = N'IX_sdalo_box')
CREATE NONCLUSTERED INDEX [IX_sdalo_box] ON [rrhh].[sensitive_data_access_log_outbox]
(
	[caja_id] ASC,
	[sync_status] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[sensitive_data_access_log_outbox]') AND name = N'IX_sdalo_status_ts')
CREATE NONCLUSTERED INDEX [IX_sdalo_status_ts] ON [rrhh].[sensitive_data_access_log_outbox]
(
	[sync_status] ASC,
	[accessed_at_utc] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF_sdalo_status]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[sensitive_data_access_log_outbox] ADD  CONSTRAINT [DF_sdalo_status]  DEFAULT (N'PENDING') FOR [sync_status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF_sdalo_is_demo]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[sensitive_data_access_log_outbox] ADD  CONSTRAINT [DF_sdalo_is_demo]  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF_sdalo_created_at]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[sensitive_data_access_log_outbox] ADD  CONSTRAINT [DF_sdalo_created_at]  DEFAULT (sysutcdatetime()) FOR [created_at_utc]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_sdalo_box]') AND parent_object_id = OBJECT_ID(N'[rrhh].[sensitive_data_access_log_outbox]'))
ALTER TABLE [rrhh].[sensitive_data_access_log_outbox]  WITH CHECK ADD  CONSTRAINT [FK_sdalo_box] FOREIGN KEY([caja_id])
REFERENCES [nexus].[boxes] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_sdalo_box]') AND parent_object_id = OBJECT_ID(N'[rrhh].[sensitive_data_access_log_outbox]'))
ALTER TABLE [rrhh].[sensitive_data_access_log_outbox] CHECK CONSTRAINT [FK_sdalo_box]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_sdalo_data_category]') AND parent_object_id = OBJECT_ID(N'[rrhh].[sensitive_data_access_log_outbox]'))
ALTER TABLE [rrhh].[sensitive_data_access_log_outbox]  WITH CHECK ADD  CONSTRAINT [CK_sdalo_data_category] CHECK  (([data_category]=N'EVAL_PGO' OR [data_category]=N'BIOMETRICO' OR [data_category]=N'SALARIAL' OR [data_category]=N'MEDICO'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_sdalo_data_category]') AND parent_object_id = OBJECT_ID(N'[rrhh].[sensitive_data_access_log_outbox]'))
ALTER TABLE [rrhh].[sensitive_data_access_log_outbox] CHECK CONSTRAINT [CK_sdalo_data_category]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_sdalo_status]') AND parent_object_id = OBJECT_ID(N'[rrhh].[sensitive_data_access_log_outbox]'))
ALTER TABLE [rrhh].[sensitive_data_access_log_outbox]  WITH CHECK ADD  CONSTRAINT [CK_sdalo_status] CHECK  (([sync_status]=N'CONFLICT_REVIEW' OR [sync_status]=N'REJECTED' OR [sync_status]=N'SYNCED' OR [sync_status]=N'PENDING'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_sdalo_status]') AND parent_object_id = OBJECT_ID(N'[rrhh].[sensitive_data_access_log_outbox]'))
ALTER TABLE [rrhh].[sensitive_data_access_log_outbox] CHECK CONSTRAINT [CK_sdalo_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_sdalo_synced_coherence]') AND parent_object_id = OBJECT_ID(N'[rrhh].[sensitive_data_access_log_outbox]'))
ALTER TABLE [rrhh].[sensitive_data_access_log_outbox]  WITH CHECK ADD  CONSTRAINT [CK_sdalo_synced_coherence] CHECK  (([sync_status]=N'SYNCED' AND [synced_at_hub_utc] IS NOT NULL AND [hub_access_id] IS NOT NULL OR [sync_status]<>N'SYNCED'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_sdalo_synced_coherence]') AND parent_object_id = OBJECT_ID(N'[rrhh].[sensitive_data_access_log_outbox]'))
ALTER TABLE [rrhh].[sensitive_data_access_log_outbox] CHECK CONSTRAINT [CK_sdalo_synced_coherence]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[trg_audit_rrhh_sensitive_data_access_log_outbox]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[trg_audit_rrhh_sensitive_data_access_log_outbox] ON [rrhh].[sensitive_data_access_log_outbox]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''rrhh.sensitive_data_access_log_outbox'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [rrhh].[sensitive_data_access_log_outbox] ENABLE TRIGGER [trg_audit_rrhh_sensitive_data_access_log_outbox]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[skill_categories]') AND type in (N'U'))
BEGIN
CREATE TABLE [rrhh].[skill_categories](
	[id] [uniqueidentifier] NOT NULL,
	[code] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[name] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[sort_order] [int] NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[company_id] [uniqueidentifier] NULL,
	[is_demo_data] [bit] NOT NULL,
	[category] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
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
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[skill_categories]') AND name = N'IX_skill_categories_company_id_fk')
CREATE NONCLUSTERED INDEX [IX_skill_categories_company_id_fk] ON [rrhh].[skill_categories]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__skill_catego__id__7A8729A3]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[skill_categories] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__skill_cat__sort___7B7B4DDC]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[skill_categories] ADD  DEFAULT ((0)) FOR [sort_order]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__skill_cat__is_ac__7C6F7215]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[skill_categories] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__skill_cat__creat__7D63964E]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[skill_categories] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__skill_cat__modif__1A89E4E1]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[skill_categories] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__skill_cat__is_de__329B3CA6]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[skill_categories] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_skill_categories_company_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[skill_categories]'))
ALTER TABLE [rrhh].[skill_categories]  WITH CHECK ADD  CONSTRAINT [FK_skill_categories_company_id] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_skill_categories_company_id]') AND parent_object_id = OBJECT_ID(N'[rrhh].[skill_categories]'))
ALTER TABLE [rrhh].[skill_categories] CHECK CONSTRAINT [FK_skill_categories_company_id]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[tr_skill_categories_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[tr_skill_categories_audit] ON [rrhh].[skill_categories]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''skill_categories'', @id, @op, SYSTEM_USER, N''rrhh'')
        END' 
GO
ALTER TABLE [rrhh].[skill_categories] ENABLE TRIGGER [tr_skill_categories_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[TR_skill_categories_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[TR_skill_categories_modified_at] ON [rrhh].[skill_categories] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [rrhh].[skill_categories] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [rrhh].[skill_categories] ENABLE TRIGGER [TR_skill_categories_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[trg_audit_rrhh_skill_categories]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_rrhh_skill_categories] ON [rrhh].[skill_categories]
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
                    ''rrhh.skill_categories'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [rrhh].[skill_categories] ENABLE TRIGGER [trg_audit_rrhh_skill_categories]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[staff_badges]') AND type in (N'U'))
BEGIN
CREATE TABLE [rrhh].[staff_badges](
	[id] [uniqueidentifier] NOT NULL,
	[staff_id] [uniqueidentifier] NOT NULL,
	[badge_id] [uniqueidentifier] NOT NULL,
	[awarded_at] [datetime2](3) NOT NULL,
	[awarded_by] [uniqueidentifier] NULL,
	[award_context] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[related_entity_type] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[related_entity_id] [uniqueidentifier] NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[modified_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_staff_badges] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[staff_badges]') AND name = N'ix_staff_badges_awarded_at')
CREATE NONCLUSTERED INDEX [ix_staff_badges_awarded_at] ON [rrhh].[staff_badges]
(
	[awarded_at] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[staff_badges]') AND name = N'IX_staff_badges_awarded_by')
CREATE NONCLUSTERED INDEX [IX_staff_badges_awarded_by] ON [rrhh].[staff_badges]
(
	[awarded_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[staff_badges]') AND name = N'ix_staff_badges_badge')
CREATE NONCLUSTERED INDEX [ix_staff_badges_badge] ON [rrhh].[staff_badges]
(
	[badge_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[staff_badges]') AND name = N'IX_staff_badges_company_id')
CREATE NONCLUSTERED INDEX [IX_staff_badges_company_id] ON [rrhh].[staff_badges]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[staff_badges]') AND name = N'IX_staff_badges_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_staff_badges_created_by_fk] ON [rrhh].[staff_badges]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[staff_badges]') AND name = N'ix_staff_badges_staff')
CREATE NONCLUSTERED INDEX [ix_staff_badges_staff] ON [rrhh].[staff_badges]
(
	[staff_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__staff_badges__id__3D9E16F4]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[staff_badges] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__staff_bad__award__3E923B2D]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[staff_badges] ADD  DEFAULT (sysdatetime()) FOR [awarded_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__staff_bad__creat__3F865F66]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[staff_badges] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__staff_bad__modif__407A839F]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[staff_badges] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__staff_bad__is_ac__416EA7D8]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[staff_badges] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__staff_bad__is_de__338F60DF]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[staff_badges] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_rrhh_staff_badges_company]') AND parent_object_id = OBJECT_ID(N'[rrhh].[staff_badges]'))
ALTER TABLE [rrhh].[staff_badges]  WITH CHECK ADD  CONSTRAINT [FK_rrhh_staff_badges_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_rrhh_staff_badges_company]') AND parent_object_id = OBJECT_ID(N'[rrhh].[staff_badges]'))
ALTER TABLE [rrhh].[staff_badges] CHECK CONSTRAINT [FK_rrhh_staff_badges_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[fk_staff_badges_awarded_by]') AND parent_object_id = OBJECT_ID(N'[rrhh].[staff_badges]'))
ALTER TABLE [rrhh].[staff_badges]  WITH CHECK ADD  CONSTRAINT [fk_staff_badges_awarded_by] FOREIGN KEY([awarded_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[fk_staff_badges_awarded_by]') AND parent_object_id = OBJECT_ID(N'[rrhh].[staff_badges]'))
ALTER TABLE [rrhh].[staff_badges] CHECK CONSTRAINT [fk_staff_badges_awarded_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[fk_staff_badges_badge]') AND parent_object_id = OBJECT_ID(N'[rrhh].[staff_badges]'))
ALTER TABLE [rrhh].[staff_badges]  WITH CHECK ADD  CONSTRAINT [fk_staff_badges_badge] FOREIGN KEY([badge_id])
REFERENCES [rrhh].[reputation_badges] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[fk_staff_badges_badge]') AND parent_object_id = OBJECT_ID(N'[rrhh].[staff_badges]'))
ALTER TABLE [rrhh].[staff_badges] CHECK CONSTRAINT [fk_staff_badges_badge]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_staff_badges_created_by]') AND parent_object_id = OBJECT_ID(N'[rrhh].[staff_badges]'))
ALTER TABLE [rrhh].[staff_badges]  WITH CHECK ADD  CONSTRAINT [FK_staff_badges_created_by] FOREIGN KEY([created_by])
REFERENCES [dome_iam].[users] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_staff_badges_created_by]') AND parent_object_id = OBJECT_ID(N'[rrhh].[staff_badges]'))
ALTER TABLE [rrhh].[staff_badges] CHECK CONSTRAINT [FK_staff_badges_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[fk_staff_badges_staff]') AND parent_object_id = OBJECT_ID(N'[rrhh].[staff_badges]'))
ALTER TABLE [rrhh].[staff_badges]  WITH CHECK ADD  CONSTRAINT [fk_staff_badges_staff] FOREIGN KEY([staff_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[fk_staff_badges_staff]') AND parent_object_id = OBJECT_ID(N'[rrhh].[staff_badges]'))
ALTER TABLE [rrhh].[staff_badges] CHECK CONSTRAINT [fk_staff_badges_staff]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_staff_badges_related_entity_id_uuid_or_null]') AND parent_object_id = OBJECT_ID(N'[rrhh].[staff_badges]'))
ALTER TABLE [rrhh].[staff_badges]  WITH CHECK ADD  CONSTRAINT [CK_staff_badges_related_entity_id_uuid_or_null] CHECK  (([related_entity_id] IS NULL OR [related_entity_id]<>'00000000-0000-0000-0000-000000000000'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_staff_badges_related_entity_id_uuid_or_null]') AND parent_object_id = OBJECT_ID(N'[rrhh].[staff_badges]'))
ALTER TABLE [rrhh].[staff_badges] CHECK CONSTRAINT [CK_staff_badges_related_entity_id_uuid_or_null]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[tr_staff_badges_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[tr_staff_badges_audit] ON [rrhh].[staff_badges]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''staff_badges'', @id, @op, SYSTEM_USER, N''rrhh'')
        END' 
GO
ALTER TABLE [rrhh].[staff_badges] ENABLE TRIGGER [tr_staff_badges_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[TR_staff_badges_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[TR_staff_badges_modified_at] ON [rrhh].[staff_badges] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [rrhh].[staff_badges] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [rrhh].[staff_badges] ENABLE TRIGGER [TR_staff_badges_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[TR_staff_badges_no_delete]'))
EXEC dbo.sp_executesql @statement = N'
CREATE TRIGGER TR_staff_badges_no_delete
ON rrhh.staff_badges
AFTER DELETE
AS
BEGIN
    SET NOCOUNT ON;
    RAISERROR(''staff_badges es APPEND ONLY. Los badges otorgados no pueden eliminarse. Constitucion PGO.'', 16, 1);
    ROLLBACK TRANSACTION;
END;
' 
GO
ALTER TABLE [rrhh].[staff_badges] ENABLE TRIGGER [TR_staff_badges_no_delete]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[TR_staff_badges_no_update]'))
EXEC dbo.sp_executesql @statement = N'
-- APPEND ONLY â€” los badges otorgados son inmutables (trazabilidad forense)
CREATE TRIGGER TR_staff_badges_no_update
ON rrhh.staff_badges
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    RAISERROR(''staff_badges es APPEND ONLY. Los badges otorgados no pueden modificarse. Constitucion PGO.'', 16, 1);
    ROLLBACK TRANSACTION;
END;
' 
GO
ALTER TABLE [rrhh].[staff_badges] ENABLE TRIGGER [TR_staff_badges_no_update]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[trg_audit_rrhh_staff_badges]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_rrhh_staff_badges] ON [rrhh].[staff_badges]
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
                    ''rrhh.staff_badges'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [rrhh].[staff_badges] ENABLE TRIGGER [trg_audit_rrhh_staff_badges]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[wellbeing_surveys]') AND type in (N'U'))
BEGIN
CREATE TABLE [rrhh].[wellbeing_surveys](
	[id] [uniqueidentifier] NOT NULL,
	[staff_id] [uniqueidentifier] NULL,
	[survey_date] [date] NOT NULL,
	[enps_score] [int] NULL,
	[stress_level] [int] NULL,
	[engagement_score] [int] NULL,
	[work_life_balance] [int] NULL,
	[growth_satisfaction] [int] NULL,
	[team_collaboration] [int] NULL,
	[comments] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[is_anonymous] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NULL,
	[created_at] [datetime2](7) NOT NULL,
 CONSTRAINT [PK_wellbeing_surveys] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__wellbeing_su__id__63695C8A]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[wellbeing_surveys] ADD  DEFAULT (newid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF_wbs_anon]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[wellbeing_surveys] ADD  CONSTRAINT [DF_wbs_anon]  DEFAULT ((0)) FOR [is_anonymous]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF_wbs_created]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[wellbeing_surveys] ADD  CONSTRAINT [DF_wbs_created]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[trg_audit_rrhh_wellbeing_surveys]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[trg_audit_rrhh_wellbeing_surveys] ON [rrhh].[wellbeing_surveys]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''rrhh.wellbeing_surveys'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [rrhh].[wellbeing_surveys] ENABLE TRIGGER [trg_audit_rrhh_wellbeing_surveys]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[work_calendars]') AND type in (N'U'))
BEGIN
CREATE TABLE [rrhh].[work_calendars](
	[id] [uniqueidentifier] NOT NULL,
	[calendar_year] [int] NOT NULL,
	[calendar_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[version] [varchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[total_work_days] [int] NOT NULL,
	[total_hours] [decimal](8, 2) NOT NULL,
	[days_8h] [int] NOT NULL,
	[days_7h] [int] NOT NULL,
	[days_6h] [int] NOT NULL,
	[special_days] [int] NOT NULL,
	[vacation_days] [int] NOT NULL,
	[holiday_days] [int] NOT NULL,
	[agreement_reference] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[approved_by] [uniqueidentifier] NULL,
	[approved_at] [datetime2](3) NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_work_cal_company_year] UNIQUE NONCLUSTERED 
(
	[company_id] ASC,
	[calendar_year] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[work_calendars]') AND name = N'IX_work_calendars_approved_by_fk')
CREATE NONCLUSTERED INDEX [IX_work_calendars_approved_by_fk] ON [rrhh].[work_calendars]
(
	[approved_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__work_calenda__id__59BBFE0C]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[work_calendars] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__work_cale__versi__5AB02245]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[work_calendars] ADD  DEFAULT ('v1') FOR [version]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__work_cale__days___5BA4467E]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[work_calendars] ADD  DEFAULT ((0)) FOR [days_8h]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__work_cale__days___5C986AB7]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[work_calendars] ADD  DEFAULT ((0)) FOR [days_7h]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__work_cale__days___5D8C8EF0]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[work_calendars] ADD  DEFAULT ((0)) FOR [days_6h]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__work_cale__speci__5E80B329]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[work_calendars] ADD  DEFAULT ((0)) FOR [special_days]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__work_cale__vacat__5F74D762]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[work_calendars] ADD  DEFAULT ((0)) FOR [vacation_days]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__work_cale__holid__6068FB9B]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[work_calendars] ADD  DEFAULT ((0)) FOR [holiday_days]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__work_cale__is_ac__615D1FD4]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[work_calendars] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__work_cale__creat__6251440D]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[work_calendars] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__work_cale__modif__63456846]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[work_calendars] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__work_cale__is_de__34838518]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[work_calendars] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_rrhh_work_calendars_company]') AND parent_object_id = OBJECT_ID(N'[rrhh].[work_calendars]'))
ALTER TABLE [rrhh].[work_calendars]  WITH CHECK ADD  CONSTRAINT [FK_rrhh_work_calendars_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_rrhh_work_calendars_company]') AND parent_object_id = OBJECT_ID(N'[rrhh].[work_calendars]'))
ALTER TABLE [rrhh].[work_calendars] CHECK CONSTRAINT [FK_rrhh_work_calendars_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_work_calendars_approved_by]') AND parent_object_id = OBJECT_ID(N'[rrhh].[work_calendars]'))
ALTER TABLE [rrhh].[work_calendars]  WITH CHECK ADD  CONSTRAINT [FK_work_calendars_approved_by] FOREIGN KEY([approved_by])
REFERENCES [dome_iam].[users] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_work_calendars_approved_by]') AND parent_object_id = OBJECT_ID(N'[rrhh].[work_calendars]'))
ALTER TABLE [rrhh].[work_calendars] CHECK CONSTRAINT [FK_work_calendars_approved_by]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CHK_rrhh_work_calendars_total_hours_nn]') AND parent_object_id = OBJECT_ID(N'[rrhh].[work_calendars]'))
ALTER TABLE [rrhh].[work_calendars]  WITH CHECK ADD  CONSTRAINT [CHK_rrhh_work_calendars_total_hours_nn] CHECK  (([total_hours]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CHK_rrhh_work_calendars_total_hours_nn]') AND parent_object_id = OBJECT_ID(N'[rrhh].[work_calendars]'))
ALTER TABLE [rrhh].[work_calendars] CHECK CONSTRAINT [CHK_rrhh_work_calendars_total_hours_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CHK_rrhh_work_calendars_total_work_days_nn]') AND parent_object_id = OBJECT_ID(N'[rrhh].[work_calendars]'))
ALTER TABLE [rrhh].[work_calendars]  WITH CHECK ADD  CONSTRAINT [CHK_rrhh_work_calendars_total_work_days_nn] CHECK  (([total_work_days]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CHK_rrhh_work_calendars_total_work_days_nn]') AND parent_object_id = OBJECT_ID(N'[rrhh].[work_calendars]'))
ALTER TABLE [rrhh].[work_calendars] CHECK CONSTRAINT [CHK_rrhh_work_calendars_total_work_days_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_work_calendars_holiday_days_nonneg]') AND parent_object_id = OBJECT_ID(N'[rrhh].[work_calendars]'))
ALTER TABLE [rrhh].[work_calendars]  WITH CHECK ADD  CONSTRAINT [CK_work_calendars_holiday_days_nonneg] CHECK  (([holiday_days] IS NULL OR [holiday_days]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_work_calendars_holiday_days_nonneg]') AND parent_object_id = OBJECT_ID(N'[rrhh].[work_calendars]'))
ALTER TABLE [rrhh].[work_calendars] CHECK CONSTRAINT [CK_work_calendars_holiday_days_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_work_calendars_special_days_nonneg]') AND parent_object_id = OBJECT_ID(N'[rrhh].[work_calendars]'))
ALTER TABLE [rrhh].[work_calendars]  WITH CHECK ADD  CONSTRAINT [CK_work_calendars_special_days_nonneg] CHECK  (([special_days] IS NULL OR [special_days]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_work_calendars_special_days_nonneg]') AND parent_object_id = OBJECT_ID(N'[rrhh].[work_calendars]'))
ALTER TABLE [rrhh].[work_calendars] CHECK CONSTRAINT [CK_work_calendars_special_days_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_work_calendars_vacation_days_nonneg]') AND parent_object_id = OBJECT_ID(N'[rrhh].[work_calendars]'))
ALTER TABLE [rrhh].[work_calendars]  WITH CHECK ADD  CONSTRAINT [CK_work_calendars_vacation_days_nonneg] CHECK  (([vacation_days] IS NULL OR [vacation_days]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[CK_work_calendars_vacation_days_nonneg]') AND parent_object_id = OBJECT_ID(N'[rrhh].[work_calendars]'))
ALTER TABLE [rrhh].[work_calendars] CHECK CONSTRAINT [CK_work_calendars_vacation_days_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[tr_work_calendars_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[tr_work_calendars_audit] ON [rrhh].[work_calendars]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''work_calendars'', @id, @op, SYSTEM_USER, N''rrhh'')
        END' 
GO
ALTER TABLE [rrhh].[work_calendars] ENABLE TRIGGER [tr_work_calendars_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[TR_work_calendars_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[TR_work_calendars_modified_at] ON [rrhh].[work_calendars] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [rrhh].[work_calendars] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [rrhh].[work_calendars] ENABLE TRIGGER [TR_work_calendars_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[trg_audit_rrhh_work_calendars]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_rrhh_work_calendars] ON [rrhh].[work_calendars]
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
                    ''rrhh.work_calendars'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [rrhh].[work_calendars] ENABLE TRIGGER [trg_audit_rrhh_work_calendars]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[workplace_incidents]') AND type in (N'U'))
BEGIN
CREATE TABLE [rrhh].[workplace_incidents](
	[id] [uniqueidentifier] NOT NULL,
	[incident_code] [varchar](15) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[incident_date] [datetime2](7) NOT NULL,
	[incident_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[severity] [varchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[staff_id] [uniqueidentifier] NULL,
	[external_person_name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[area] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[machine_id] [uniqueidentifier] NULL,
	[specific_location] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[description] [nvarchar](2000) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[immediate_cause] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[root_cause] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[root_cause_category] [varchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[body_part_affected] [varchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[injury_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[days_lost] [int] NULL,
	[investigated_by] [uniqueidentifier] NULL,
	[investigation_date] [date] NULL,
	[investigation_notes] [nvarchar](2000) COLLATE Modern_Spanish_CI_AS NULL,
	[corrective_actions] [nvarchar](2000) COLLATE Modern_Spanish_CI_AS NULL,
	[preventive_actions] [nvarchar](2000) COLLATE Modern_Spanish_CI_AS NULL,
	[actions_deadline] [date] NULL,
	[actions_completed] [bit] NOT NULL,
	[actions_verified_by] [uniqueidentifier] NULL,
	[actions_verified_at] [datetime2](7) NULL,
	[status] [varchar](15) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[reported_by] [uniqueidentifier] NULL,
	[notified_authority] [bit] NOT NULL,
	[authority_reference] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[modified_at] [datetime2](7) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[deleted_at] [datetime2](7) NULL,
	[deleted_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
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
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[workplace_incidents]') AND name = N'idx_FK__workplace__actio__0E24D953')
CREATE NONCLUSTERED INDEX [idx_FK__workplace__actio__0E24D953] ON [rrhh].[workplace_incidents]
(
	[actions_verified_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[workplace_incidents]') AND name = N'idx_FK__workplace__inves__0C3C90E1')
CREATE NONCLUSTERED INDEX [idx_FK__workplace__inves__0C3C90E1] ON [rrhh].[workplace_incidents]
(
	[investigated_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[workplace_incidents]') AND name = N'idx_FK__workplace__machi__0777DBC4')
CREATE NONCLUSTERED INDEX [idx_FK__workplace__machi__0777DBC4] ON [rrhh].[workplace_incidents]
(
	[machine_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[workplace_incidents]') AND name = N'idx_FK__workplace__repor__110145FE')
CREATE NONCLUSTERED INDEX [idx_FK__workplace__repor__110145FE] ON [rrhh].[workplace_incidents]
(
	[reported_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[workplace_incidents]') AND name = N'ix_wpi_company')
CREATE NONCLUSTERED INDEX [ix_wpi_company] ON [rrhh].[workplace_incidents]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[workplace_incidents]') AND name = N'ix_wpi_date')
CREATE NONCLUSTERED INDEX [ix_wpi_date] ON [rrhh].[workplace_incidents]
(
	[incident_date] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[workplace_incidents]') AND name = N'ix_wpi_staff')
CREATE NONCLUSTERED INDEX [ix_wpi_staff] ON [rrhh].[workplace_incidents]
(
	[staff_id] ASC
)
WHERE ([staff_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[rrhh].[workplace_incidents]') AND name = N'ix_wpi_type')
CREATE NONCLUSTERED INDEX [ix_wpi_type] ON [rrhh].[workplace_incidents]
(
	[incident_type] ASC,
	[severity] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__workplace_in__id__01BF026E]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[workplace_incidents] ADD  DEFAULT (newid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__workplace__sever__049B6F19]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[workplace_incidents] ADD  DEFAULT ('low') FOR [severity]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__workplace__days___0B486CA8]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[workplace_incidents] ADD  DEFAULT ((0)) FOR [days_lost]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__workplace__actio__0D30B51A]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[workplace_incidents] ADD  DEFAULT ((0)) FOR [actions_completed]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__workplace__statu__0F18FD8C]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[workplace_incidents] ADD  DEFAULT ('reported') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__workplace__notif__11F56A37]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[workplace_incidents] ADD  DEFAULT ((0)) FOR [notified_authority]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__workplace__is_ac__12E98E70]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[workplace_incidents] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__workplace__creat__13DDB2A9]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[workplace_incidents] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__workplace__modif__14D1D6E2]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[workplace_incidents] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[DF__workplace__is_de__3577A951]') AND type = 'D')
BEGIN
ALTER TABLE [rrhh].[workplace_incidents] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK__workplace__actio__0E24D953]') AND parent_object_id = OBJECT_ID(N'[rrhh].[workplace_incidents]'))
ALTER TABLE [rrhh].[workplace_incidents]  WITH CHECK ADD FOREIGN KEY([actions_verified_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK__workplace__inves__0C3C90E1]') AND parent_object_id = OBJECT_ID(N'[rrhh].[workplace_incidents]'))
ALTER TABLE [rrhh].[workplace_incidents]  WITH CHECK ADD FOREIGN KEY([investigated_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK__workplace__machi__0777DBC4]') AND parent_object_id = OBJECT_ID(N'[rrhh].[workplace_incidents]'))
ALTER TABLE [rrhh].[workplace_incidents]  WITH CHECK ADD FOREIGN KEY([machine_id])
REFERENCES [master].[machines] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK__workplace__repor__110145FE]') AND parent_object_id = OBJECT_ID(N'[rrhh].[workplace_incidents]'))
ALTER TABLE [rrhh].[workplace_incidents]  WITH CHECK ADD FOREIGN KEY([reported_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK__workplace__staff__0683B78B]') AND parent_object_id = OBJECT_ID(N'[rrhh].[workplace_incidents]'))
ALTER TABLE [rrhh].[workplace_incidents]  WITH CHECK ADD FOREIGN KEY([staff_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_rrhh_workplace_incidents_company]') AND parent_object_id = OBJECT_ID(N'[rrhh].[workplace_incidents]'))
ALTER TABLE [rrhh].[workplace_incidents]  WITH CHECK ADD  CONSTRAINT [FK_rrhh_workplace_incidents_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[rrhh].[FK_rrhh_workplace_incidents_company]') AND parent_object_id = OBJECT_ID(N'[rrhh].[workplace_incidents]'))
ALTER TABLE [rrhh].[workplace_incidents] CHECK CONSTRAINT [FK_rrhh_workplace_incidents_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_wpi_body]') AND parent_object_id = OBJECT_ID(N'[rrhh].[workplace_incidents]'))
ALTER TABLE [rrhh].[workplace_incidents]  WITH CHECK ADD  CONSTRAINT [ck_wpi_body] CHECK  (([body_part_affected]='other' OR [body_part_affected]='hearing' OR [body_part_affected]='respiratory' OR [body_part_affected]='skin' OR [body_part_affected]='internal' OR [body_part_affected]='multiple' OR [body_part_affected]='toes' OR [body_part_affected]='foot' OR [body_part_affected]='knee' OR [body_part_affected]='leg' OR [body_part_affected]='hip' OR [body_part_affected]='abdomen' OR [body_part_affected]='back' OR [body_part_affected]='chest' OR [body_part_affected]='fingers' OR [body_part_affected]='hand' OR [body_part_affected]='arm' OR [body_part_affected]='shoulder' OR [body_part_affected]='neck' OR [body_part_affected]='face' OR [body_part_affected]='eyes' OR [body_part_affected]='head'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_wpi_body]') AND parent_object_id = OBJECT_ID(N'[rrhh].[workplace_incidents]'))
ALTER TABLE [rrhh].[workplace_incidents] CHECK CONSTRAINT [ck_wpi_body]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_wpi_injury]') AND parent_object_id = OBJECT_ID(N'[rrhh].[workplace_incidents]'))
ALTER TABLE [rrhh].[workplace_incidents]  WITH CHECK ADD  CONSTRAINT [ck_wpi_injury] CHECK  (([injury_type]='other' OR [injury_type]='psychological' OR [injury_type]='ergonomic' OR [injury_type]='eye_injury' OR [injury_type]='hearing_loss' OR [injury_type]='inhalation' OR [injury_type]='chemical_exposure' OR [injury_type]='electric_shock' OR [injury_type]='dislocation' OR [injury_type]='sprain' OR [injury_type]='amputation' OR [injury_type]='crush' OR [injury_type]='burn' OR [injury_type]='fracture' OR [injury_type]='bruise' OR [injury_type]='cut'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_wpi_injury]') AND parent_object_id = OBJECT_ID(N'[rrhh].[workplace_incidents]'))
ALTER TABLE [rrhh].[workplace_incidents] CHECK CONSTRAINT [ck_wpi_injury]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_wpi_root_cat]') AND parent_object_id = OBJECT_ID(N'[rrhh].[workplace_incidents]'))
ALTER TABLE [rrhh].[workplace_incidents]  WITH CHECK ADD  CONSTRAINT [ck_wpi_root_cat] CHECK  (([root_cause_category]='other' OR [root_cause_category]='environmental' OR [root_cause_category]='design_flaw' OR [root_cause_category]='housekeeping' OR [root_cause_category]='ppe_failure' OR [root_cause_category]='training_gap' OR [root_cause_category]='procedure_gap' OR [root_cause_category]='equipment_failure' OR [root_cause_category]='human_error'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_wpi_root_cat]') AND parent_object_id = OBJECT_ID(N'[rrhh].[workplace_incidents]'))
ALTER TABLE [rrhh].[workplace_incidents] CHECK CONSTRAINT [ck_wpi_root_cat]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_wpi_severity]') AND parent_object_id = OBJECT_ID(N'[rrhh].[workplace_incidents]'))
ALTER TABLE [rrhh].[workplace_incidents]  WITH CHECK ADD  CONSTRAINT [ck_wpi_severity] CHECK  (([severity]='critical' OR [severity]='high' OR [severity]='medium' OR [severity]='low'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_wpi_severity]') AND parent_object_id = OBJECT_ID(N'[rrhh].[workplace_incidents]'))
ALTER TABLE [rrhh].[workplace_incidents] CHECK CONSTRAINT [ck_wpi_severity]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_wpi_status]') AND parent_object_id = OBJECT_ID(N'[rrhh].[workplace_incidents]'))
ALTER TABLE [rrhh].[workplace_incidents]  WITH CHECK ADD  CONSTRAINT [ck_wpi_status] CHECK  (([status]='closed' OR [status]='actions_completed' OR [status]='actions_pending' OR [status]='investigating' OR [status]='reported'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_wpi_status]') AND parent_object_id = OBJECT_ID(N'[rrhh].[workplace_incidents]'))
ALTER TABLE [rrhh].[workplace_incidents] CHECK CONSTRAINT [ck_wpi_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_wpi_type]') AND parent_object_id = OBJECT_ID(N'[rrhh].[workplace_incidents]'))
ALTER TABLE [rrhh].[workplace_incidents]  WITH CHECK ADD  CONSTRAINT [ck_wpi_type] CHECK  (([incident_type]='property_damage' OR [incident_type]='occupational_disease' OR [incident_type]='fatality' OR [incident_type]='lost_time' OR [incident_type]='medical_treatment' OR [incident_type]='first_aid' OR [incident_type]='near_miss' OR [incident_type]='accident'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[rrhh].[ck_wpi_type]') AND parent_object_id = OBJECT_ID(N'[rrhh].[workplace_incidents]'))
ALTER TABLE [rrhh].[workplace_incidents] CHECK CONSTRAINT [ck_wpi_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[tr_workplace_incidents_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[tr_workplace_incidents_audit] ON [rrhh].[workplace_incidents]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''workplace_incidents'', @id, @op, SYSTEM_USER, N''rrhh'')
        END' 
GO
ALTER TABLE [rrhh].[workplace_incidents] ENABLE TRIGGER [tr_workplace_incidents_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[TR_workplace_incidents_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [rrhh].[TR_workplace_incidents_modified_at] ON [rrhh].[workplace_incidents] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [rrhh].[workplace_incidents] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [rrhh].[workplace_incidents] ENABLE TRIGGER [TR_workplace_incidents_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[rrhh].[trg_audit_rrhh_workplace_incidents]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_rrhh_workplace_incidents] ON [rrhh].[workplace_incidents]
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
                    ''rrhh.workplace_incidents'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [rrhh].[workplace_incidents] ENABLE TRIGGER [trg_audit_rrhh_workplace_incidents]
GO

-- ##### VISTAS (18) — IF NOT EXISTS #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[rrhh].[pgo_customer_satisfaction]'))
EXEC dbo.sp_executesql @statement = N'-- Alias mÃƒÂ­nimo: P7 VDA cuenta evaluaciones PGO (proxy customer satisfaction).
CREATE VIEW [rrhh].[pgo_customer_satisfaction] AS
SELECT id, company_id, created_at, CAST(1 AS BIT) AS is_active
FROM rrhh.pgo_evaluations;

' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[rrhh].[staff]'))
EXEC dbo.sp_executesql @statement = N'
CREATE   VIEW rrhh.staff AS
SELECT
    s.*,
    CAST(ISNULL(s.first_name, N'''') + N'' '' + ISNULL(s.last_name, N'''') AS NVARCHAR(401)) AS full_name
FROM box00_adn.staff s;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[rrhh].[v_cet_por_empleado]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW rrhh.v_cet_por_empleado AS
WITH
seguros AS (
    SELECT
        CAST(ISNULL(SUM(importe_anual), 0) AS DECIMAL(18,6)) AS total_anual
    FROM rrhh.gct_gastos_indirectos
    WHERE concepto LIKE ''%segur%'' AND is_active = 1
),
headcount AS (
    SELECT COUNT(*) AS total FROM rrhh.gct_personal WHERE is_active = 1
)
SELECT
    gp.id                                               AS gct_personal_id,
    gp.staff_id,
    s.employee_code,
    s.first_name + N'' '' + s.last_name                  AS nombre_completo,
    s.company_id,

    -- Componentes CET
    CAST(gp.sueldo_bruto_anual AS DECIMAL(18,6))        AS salario_bruto_anual,

    CAST(gp.sueldo_bruto_anual * 0.304600
        AS DECIMAL(18,6))                               AS seguridad_social_empresa,

    CAST(
        CASE WHEN h.total > 0
             THEN seg.total_anual / CAST(h.total AS DECIMAL(18,6))
             ELSE 0
        END
    AS DECIMAL(18,6))                                   AS prorrateo_seguros,

    CAST(0 AS DECIMAL(18,6))                            AS amortizacion_epis,

    CAST(gp.coste_formacion_anual AS DECIMAL(18,6))     AS coste_formacion_anual,

    -- CET Total (incluye formaciÃ³n)
    CAST(
        gp.sueldo_bruto_anual
      + (gp.sueldo_bruto_anual * 0.304600)
      + CASE WHEN h.total > 0 THEN seg.total_anual / CAST(h.total AS DECIMAL(18,6)) ELSE 0 END
      + 0                                               -- amortizacion_epis
      + gp.coste_formacion_anual
    AS DECIMAL(18,6))                                   AS cet_anual,

    -- CHR individual: CET / horas facturables individuales
    CAST(
        CASE WHEN (par.dias_trabajados * par.horas_diarias * par.porcentaje_eficiencia) > 0
        THEN (
            gp.sueldo_bruto_anual
          + (gp.sueldo_bruto_anual * 0.304600)
          + CASE WHEN h.total > 0 THEN seg.total_anual / CAST(h.total AS DECIMAL(18,6)) ELSE 0 END
          + gp.coste_formacion_anual
        ) / (par.dias_trabajados * par.horas_diarias * par.porcentaje_eficiencia)
        ELSE 0
        END
    AS DECIMAL(18,6))                                   AS chr_individual,

    gp.es_directo,
    gp.es_indirecto

FROM rrhh.gct_personal gp
INNER JOIN box00_adn.staff s
    ON gp.staff_id = s.id
CROSS JOIN seguros seg
CROSS JOIN headcount h
CROSS JOIN (SELECT TOP 1 dias_trabajados, horas_diarias, porcentaje_eficiencia
            FROM rrhh.gct_parametros ORDER BY id) par
WHERE gp.is_active = 1;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[rrhh].[v_chr_by_department]'))
EXEC dbo.sp_executesql @statement = N'
-- ============================================================
-- FEATURE 2: CHR by Department (aggregated view)
-- ============================================================

CREATE   VIEW rrhh.v_chr_by_department AS
SELECT
    d.id AS department_id,
    d.name AS department_name,
    d.code AS department_code,
    COUNT(DISTINCT s.id) AS staff_count,
    -- Average CHR from staff (rrhh.chr_snapshots latest per staff in this dept)
    ISNULL(
        (SELECT AVG(cs.chr_eur_hour)
         FROM rrhh.chr_snapshots cs
         JOIN box00_adn.staff st ON st.id = cs.staff_id
         WHERE st.department_id = d.id AND st.is_active = 1
           AND cs.snapshot_date = (
               SELECT MAX(cs2.snapshot_date) FROM rrhh.chr_snapshots cs2 WHERE cs2.staff_id = cs.staff_id
           )
        ),
        -- Fallback: from work orders if no CHR snapshots
        ISNULL(
            (SELECT AVG(wo.chr_snapshot_eur_hour)
             FROM maintenance.work_orders wo
             WHERE wo.department_id = d.id AND wo.chr_snapshot_eur_hour > 0),
            45.00 -- default 45 EUR/h
        )
    ) AS avg_chr_eur_hour,
    -- Machine average purchase cost (no cost_per_hour column exists)
    ISNULL(
        (SELECT AVG(m.purchase_cost_eur)
         FROM master.machines m
         WHERE m.department_id = d.id AND m.purchase_cost_eur > 0),
        0
    ) AS avg_machine_purchase_cost_eur,
    -- Combined rate: staff CHR + amortized machine cost (rough: purchase / 5 years / 1800h)
    ISNULL(
        (SELECT AVG(cs.chr_eur_hour)
         FROM rrhh.chr_snapshots cs
         JOIN box00_adn.staff st ON st.id = cs.staff_id
         WHERE st.department_id = d.id AND st.is_active = 1
           AND cs.snapshot_date = (
               SELECT MAX(cs2.snapshot_date) FROM rrhh.chr_snapshots cs2 WHERE cs2.staff_id = cs.staff_id
           )
        ),
        ISNULL(
            (SELECT AVG(wo.chr_snapshot_eur_hour)
             FROM maintenance.work_orders wo
             WHERE wo.department_id = d.id AND wo.chr_snapshot_eur_hour > 0),
            45.00
        )
    ) + ISNULL(
        (SELECT AVG(m.purchase_cost_eur) / 5.0 / 1800.0
         FROM master.machines m
         WHERE m.department_id = d.id AND m.purchase_cost_eur > 0),
        0
    ) AS combined_rate_eur_hour
FROM box00_adn.departments d
LEFT JOIN box00_adn.staff s ON s.department_id = d.id AND s.is_active = 1
WHERE d.is_active = 1
GROUP BY d.id, d.name, d.code;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[rrhh].[v_chr_dinamico]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW rrhh.v_chr_dinamico AS
WITH salary_data AS (
    SELECT
        s.id AS staff_id,
        s.first_name + '' '' + s.last_name AS staff_name,
        s.employee_number,
        s.company_id,
        sg.group_code,
        sg.group_name,
        -- Salario bruto total anual (convenio + extras + transporte + mejora voluntaria)
        sg.base_salary_annual_eur
            + ISNULL(sg.extra_payments_eur, 0)
            + ISNULL(sg.transport_plus_eur, 0)
            + ISNULL(s.voluntary_improvement_eur, 0) AS salario_bruto_total,
        -- Coste SS empresa (~32% sobre bruto base + extras)
        CAST((sg.base_salary_annual_eur + ISNULL(sg.extra_payments_eur, 0)) * 0.32 AS DECIMAL(10,2)) AS ss_empresa_eur,
        -- Coste formacion (si existe en gct_personal)
        ISNULL(gp.coste_formacion_anual, 0) AS formacion_eur,
        -- Tipo: directo (toca pieza) o indirecto
        ISNULL(gp.es_directo, 1) AS es_directo
    FROM box00_adn.staff s
    LEFT JOIN rrhh.salary_groups sg ON sg.id = s.salary_group_id AND sg.is_active = 1
    LEFT JOIN rrhh.gct_personal gp ON gp.staff_id = s.id AND gp.is_active = 1
    WHERE s.is_active = 1
),
calendar_data AS (
    SELECT
        company_id,
        calendar_year,
        total_hours,
        total_work_days
    FROM rrhh.work_calendars
    WHERE is_active = 1 AND calendar_year = YEAR(SYSUTCDATETIME())
),
absence_data AS (
    SELECT
        staff_id,
        SUM(hours_absent) AS horas_ausencia,
        COUNT(*) AS dias_ausencia
    FROM rrhh.employee_absences
    WHERE is_active = 1 AND YEAR(absence_date) = YEAR(SYSUTCDATETIME())
    GROUP BY staff_id
)
SELECT
    sd.staff_id,
    sd.staff_name,
    sd.employee_number,
    sd.company_id,
    sd.group_code,
    sd.group_name,
    sd.es_directo,
    -- Costes desglosados
    sd.salario_bruto_total,
    sd.ss_empresa_eur,
    sd.formacion_eur,
    sd.salario_bruto_total + sd.ss_empresa_eur + sd.formacion_eur AS coste_empresa_total,
    -- Horas
    ISNULL(cd.total_hours, 1750) AS horas_convenio,
    ISNULL(ad.horas_ausencia, 0) AS horas_ausencia,
    ISNULL(cd.total_hours, 1750) - ISNULL(ad.horas_ausencia, 0) AS horas_reales,
    ISNULL(ad.dias_ausencia, 0) AS dias_ausencia,
    -- CHR Convenio (sin ausencias ni SS)
    CASE WHEN ISNULL(cd.total_hours, 1750) > 0
        THEN CAST(sd.salario_bruto_total / ISNULL(cd.total_hours, 1750) AS DECIMAL(8,2))
        ELSE 0 END AS chr_convenio_eur_h,
    -- CHR Real (con ausencias + SS empresa + formaciÃ³n)
    CASE WHEN (ISNULL(cd.total_hours, 1750) - ISNULL(ad.horas_ausencia, 0)) > 0
        THEN CAST(
            (sd.salario_bruto_total + sd.ss_empresa_eur + sd.formacion_eur)
            / (ISNULL(cd.total_hours, 1750) - ISNULL(ad.horas_ausencia, 0))
            AS DECIMAL(8,2))
        ELSE 0 END AS chr_real_eur_h,
    -- Absentismo
    CAST(ISNULL(ad.horas_ausencia, 0) * 100.0 / NULLIF(ISNULL(cd.total_hours, 1750), 0) AS DECIMAL(5,2)) AS absentismo_pct
FROM salary_data sd
LEFT JOIN calendar_data cd ON cd.company_id = sd.company_id
LEFT JOIN absence_data ad ON ad.staff_id = sd.staff_id;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[rrhh].[v_chr_por_grupo]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW rrhh.v_chr_por_grupo AS
SELECT
    group_code,
    group_name,
    COUNT(*) AS num_empleados,
    AVG(chr_convenio_eur_h) AS chr_convenio_medio,
    AVG(chr_real_eur_h) AS chr_real_medio,
    MIN(chr_real_eur_h) AS chr_real_min,
    MAX(chr_real_eur_h) AS chr_real_max,
    AVG(absentismo_pct) AS absentismo_medio_pct,
    AVG(coste_empresa_total) AS coste_empresa_medio
FROM rrhh.v_chr_dinamico
WHERE group_code IS NOT NULL
GROUP BY group_code, group_name;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[rrhh].[v_chr_real]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW rrhh.v_chr_real AS
SELECT
    gp.staff_id,
    s.employee_code,
    s.first_name + '' '' + s.last_name AS nombre,
    gp.es_directo,
    gp.sueldo_bruto_anual,
    ISNULL(gp.coste_formacion_anual, 0) AS coste_formacion,
    wc.calendar_year,
    wc.total_hours AS horas_convenio,
    ISNULL(abs_sum.horas_ausencia, 0) AS horas_ausencia,
    ISNULL(abs_sum.dias_ausencia, 0) AS dias_ausencia,
    wc.total_hours - ISNULL(abs_sum.horas_ausencia, 0) AS horas_reales,
    CAST(gp.sueldo_bruto_anual / NULLIF(wc.total_hours, 0) AS DECIMAL(8,2)) AS chr_convenio_eur_h,
    CASE
        WHEN (wc.total_hours - ISNULL(abs_sum.horas_ausencia, 0)) > 0
        THEN CAST((gp.sueldo_bruto_anual + ISNULL(gp.coste_formacion_anual, 0))
             / (wc.total_hours - ISNULL(abs_sum.horas_ausencia, 0)) AS DECIMAL(8,2))
        ELSE 0
    END AS chr_real_eur_h,
    CAST(ISNULL(abs_sum.horas_ausencia, 0) * 100.0 / NULLIF(wc.total_hours, 0) AS DECIMAL(5,2)) AS absentismo_pct
FROM rrhh.gct_personal gp
JOIN box00_adn.staff s ON s.id = gp.staff_id
JOIN rrhh.work_calendars wc ON wc.company_id = s.company_id AND wc.is_active = 1
LEFT JOIN (
    SELECT staff_id, YEAR(absence_date) AS yr,
           SUM(hours_absent) AS horas_ausencia,
           COUNT(*) AS dias_ausencia
    FROM rrhh.employee_absences WHERE is_active = 1
    GROUP BY staff_id, YEAR(absence_date)
) abs_sum ON abs_sum.staff_id = gp.staff_id AND abs_sum.yr = wc.calendar_year
WHERE gp.is_active = 1;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[rrhh].[v_gct_precio_hora]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW rrhh.v_gct_precio_hora AS
SELECT
    p.personal_directo_num,
    p.personal_indirecto_num,
    p.dias_trabajados,
    p.horas_diarias,
    p.beneficio_objetivo,
    p.porcentaje_eficiencia,

    -- Sueldos
    ISNULL((SELECT SUM(sueldo_bruto_anual) FROM rrhh.gct_personal WHERE es_directo   = 1 AND is_active = 1), 0) AS sueldos_directos,
    ISNULL((SELECT SUM(sueldo_bruto_anual) FROM rrhh.gct_personal WHERE es_indirecto = 1 AND is_active = 1), 0) AS sueldos_indirectos,

    -- AmortizaciÃ³n maquinaria
    ISNULL((SELECT SUM(CASE WHEN anos_amortizacion > 0 THEN CAST(precio_compra AS DECIMAL(18,6)) / anos_amortizacion ELSE 0 END)
            FROM rrhh.gct_costes_directos WHERE es_maquinaria = 1 AND is_active = 1), 0) AS amortizacion_anual,

    -- Otros costes directos (herramientas, fungibles)
    ISNULL((SELECT SUM(CASE WHEN anos_amortizacion > 0 THEN CAST(precio_compra AS DECIMAL(18,6)) / anos_amortizacion ELSE precio_compra END)
            FROM rrhh.gct_costes_directos WHERE es_maquinaria = 0 AND is_active = 1), 0) AS otros_directos,

    -- Gastos indirectos (estructura)
    ISNULL((SELECT SUM(importe_anual) FROM rrhh.gct_gastos_indirectos WHERE is_active = 1), 0) AS gastos_indirectos,

    -- Horas facturables (base del denominador CHR)
    CAST(p.personal_directo_num AS DECIMAL(18,6))
        * CAST(p.dias_trabajados   AS DECIMAL(18,6))
        * CAST(p.horas_diarias     AS DECIMAL(18,6))
        * CAST(p.porcentaje_eficiencia AS DECIMAL(18,6))        AS horas_facturables,

    -- Total estructura
    CAST(
        ISNULL((SELECT SUM(sueldo_bruto_anual) FROM rrhh.gct_personal WHERE es_directo   = 1 AND is_active = 1), 0)
      + ISNULL((SELECT SUM(sueldo_bruto_anual) FROM rrhh.gct_personal WHERE es_indirecto = 1 AND is_active = 1), 0)
      + ISNULL((SELECT SUM(CASE WHEN anos_amortizacion > 0 THEN CAST(precio_compra AS DECIMAL(18,6)) / anos_amortizacion ELSE 0 END)
                FROM rrhh.gct_costes_directos WHERE es_maquinaria = 1 AND is_active = 1), 0)
      + ISNULL((SELECT SUM(CASE WHEN anos_amortizacion > 0 THEN CAST(precio_compra AS DECIMAL(18,6)) / anos_amortizacion ELSE precio_compra END)
                FROM rrhh.gct_costes_directos WHERE es_maquinaria = 0 AND is_active = 1), 0)
      + ISNULL((SELECT SUM(importe_anual) FROM rrhh.gct_gastos_indirectos WHERE is_active = 1), 0)
      + p.beneficio_objetivo
    AS DECIMAL(18,6))                                           AS total_estructura,

    -- CHR â€” Coste Hora Real â€” precisiÃ³n micrÃ³nica DECIMAL(18,6)
    CAST(
        CASE
            WHEN (   CAST(p.personal_directo_num   AS DECIMAL(18,6))
                   * CAST(p.dias_trabajados         AS DECIMAL(18,6))
                   * CAST(p.horas_diarias           AS DECIMAL(18,6))
                   * CAST(p.porcentaje_eficiencia   AS DECIMAL(18,6))
                 ) > 0
            THEN (
                ISNULL((SELECT SUM(sueldo_bruto_anual) FROM rrhh.gct_personal WHERE es_directo   = 1 AND is_active = 1), 0)
              + ISNULL((SELECT SUM(sueldo_bruto_anual) FROM rrhh.gct_personal WHERE es_indirecto = 1 AND is_active = 1), 0)
              + ISNULL((SELECT SUM(CASE WHEN anos_amortizacion > 0 THEN CAST(precio_compra AS DECIMAL(18,6)) / anos_amortizacion ELSE 0 END)
                        FROM rrhh.gct_costes_directos WHERE es_maquinaria = 1 AND is_active = 1), 0)
              + ISNULL((SELECT SUM(CASE WHEN anos_amortizacion > 0 THEN CAST(precio_compra AS DECIMAL(18,6)) / anos_amortizacion ELSE precio_compra END)
                        FROM rrhh.gct_costes_directos WHERE es_maquinaria = 0 AND is_active = 1), 0)
              + ISNULL((SELECT SUM(importe_anual) FROM rrhh.gct_gastos_indirectos WHERE is_active = 1), 0)
              + p.beneficio_objetivo
            ) / (
                  CAST(p.personal_directo_num   AS DECIMAL(18,6))
                * CAST(p.dias_trabajados         AS DECIMAL(18,6))
                * CAST(p.horas_diarias           AS DECIMAL(18,6))
                * CAST(p.porcentaje_eficiencia   AS DECIMAL(18,6))
            )
            ELSE 0
        END
    AS DECIMAL(18,6))                                           AS chr_hora
FROM rrhh.gct_parametros p;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[rrhh].[v_ifc_completo]'))
EXEC dbo.sp_executesql @statement = N'
-- Vista: Ãndice de Fatiga Cognitiva completo (8 variables)
-- FÃ³rmula ponderada: cada componente aporta un score 0-100 normalizado.
-- Pesos diseÃ±ados con input de Experto #7 (Mto Predictivo) y #6 (PLC/SCADA).
CREATE VIEW rrhh.v_ifc_completo AS
SELECT
    fr.id,
    fr.staff_id,
    s.employee_code,
    s.first_name + N'' '' + s.last_name  AS nombre_completo,
    fr.record_date,
    fr.shift,

    -- Variables base (siempre presentes)
    fr.cognitive_load,
    fr.physical_load,
    fr.hours_worked,
    fr.consecutive_days,

    -- Variables ambientales/fisiolÃ³gicas (opcionales)
    fr.ambient_noise_db,
    fr.ambient_temp_c,
    fr.hydration_level,
    fr.commute_distance_km,

    -- IFC Score: 0-100 (mayor = mÃ¡s fatigado = mÃ¡s riesgo)
    -- Pesos: cognitiva 25%, fÃ­sica 20%, horas 15%, dÃ­as consecutivos 15%,
    --         ruido 8%, temperatura 7%, hidrataciÃ³n 5%, desplazamiento 5%
    CAST(
        (fr.cognitive_load * 2.5)                                                    -- 0-25
      + (fr.physical_load * 2.0)                                                     -- 0-20
      + (CASE WHEN fr.hours_worked > 8 THEN LEAST((fr.hours_worked - 8) * 5, 15)
              ELSE 0 END)                                                            -- 0-15
      + (CASE WHEN fr.consecutive_days > 5 THEN LEAST((fr.consecutive_days - 5) * 3, 15)
              ELSE 0 END)                                                            -- 0-15
      + ISNULL(CASE WHEN fr.ambient_noise_db > 80 THEN LEAST((fr.ambient_noise_db - 80) * 0.2, 8)
                    ELSE 0 END, 0)                                                   -- 0-8
      + ISNULL(CASE WHEN fr.ambient_temp_c > 30 THEN LEAST((fr.ambient_temp_c - 30) * 0.7, 7)
                    WHEN fr.ambient_temp_c < 10 THEN LEAST((10 - fr.ambient_temp_c) * 0.7, 7)
                    ELSE 0 END, 0)                                                   -- 0-7
      + ISNULL(CASE WHEN fr.hydration_level < 5 THEN (5 - fr.hydration_level) * 1.0
                    ELSE 0 END, 0)                                                   -- 0-5
      + ISNULL(CASE WHEN fr.commute_distance_km > 30 THEN LEAST((fr.commute_distance_km - 30) * 0.1, 5)
                    ELSE 0 END, 0)                                                   -- 0-5
    AS DECIMAL(5,2))                                AS ifc_score,                    -- 0-100

    -- Risk level calculado (reemplaza el manual)
    CASE
        WHEN (
            (fr.cognitive_load * 2.5)
          + (fr.physical_load * 2.0)
          + (CASE WHEN fr.hours_worked > 8 THEN LEAST((fr.hours_worked - 8) * 5, 15) ELSE 0 END)
          + (CASE WHEN fr.consecutive_days > 5 THEN LEAST((fr.consecutive_days - 5) * 3, 15) ELSE 0 END)
          + ISNULL(CASE WHEN fr.ambient_noise_db > 80 THEN LEAST((fr.ambient_noise_db - 80) * 0.2, 8) ELSE 0 END, 0)
          + ISNULL(CASE WHEN fr.ambient_temp_c > 30 THEN LEAST((fr.ambient_temp_c - 30) * 0.7, 7)
                        WHEN fr.ambient_temp_c < 10 THEN LEAST((10 - fr.ambient_temp_c) * 0.7, 7) ELSE 0 END, 0)
          + ISNULL(CASE WHEN fr.hydration_level < 5 THEN (5 - fr.hydration_level) * 1.0 ELSE 0 END, 0)
          + ISNULL(CASE WHEN fr.commute_distance_km > 30 THEN LEAST((fr.commute_distance_km - 30) * 0.1, 5) ELSE 0 END, 0)
        ) >= 70 THEN ''critical''
        WHEN (
            (fr.cognitive_load * 2.5)
          + (fr.physical_load * 2.0)
          + (CASE WHEN fr.hours_worked > 8 THEN LEAST((fr.hours_worked - 8) * 5, 15) ELSE 0 END)
          + (CASE WHEN fr.consecutive_days > 5 THEN LEAST((fr.consecutive_days - 5) * 3, 15) ELSE 0 END)
          + ISNULL(CASE WHEN fr.ambient_noise_db > 80 THEN LEAST((fr.ambient_noise_db - 80) * 0.2, 8) ELSE 0 END, 0)
          + ISNULL(CASE WHEN fr.ambient_temp_c > 30 THEN LEAST((fr.ambient_temp_c - 30) * 0.7, 7)
                        WHEN fr.ambient_temp_c < 10 THEN LEAST((10 - fr.ambient_temp_c) * 0.7, 7) ELSE 0 END, 0)
          + ISNULL(CASE WHEN fr.hydration_level < 5 THEN (5 - fr.hydration_level) * 1.0 ELSE 0 END, 0)
          + ISNULL(CASE WHEN fr.commute_distance_km > 30 THEN LEAST((fr.commute_distance_km - 30) * 0.1, 5) ELSE 0 END, 0)
        ) >= 50 THEN ''high''
        WHEN (
            (fr.cognitive_load * 2.5)
          + (fr.physical_load * 2.0)
          + (CASE WHEN fr.hours_worked > 8 THEN LEAST((fr.hours_worked - 8) * 5, 15) ELSE 0 END)
          + (CASE WHEN fr.consecutive_days > 5 THEN LEAST((fr.consecutive_days - 5) * 3, 15) ELSE 0 END)
          + ISNULL(CASE WHEN fr.ambient_noise_db > 80 THEN LEAST((fr.ambient_noise_db - 80) * 0.2, 8) ELSE 0 END, 0)
          + ISNULL(CASE WHEN fr.ambient_temp_c > 30 THEN LEAST((fr.ambient_temp_c - 30) * 0.7, 7)
                        WHEN fr.ambient_temp_c < 10 THEN LEAST((10 - fr.ambient_temp_c) * 0.7, 7) ELSE 0 END, 0)
          + ISNULL(CASE WHEN fr.hydration_level < 5 THEN (5 - fr.hydration_level) * 1.0 ELSE 0 END, 0)
          + ISNULL(CASE WHEN fr.commute_distance_km > 30 THEN LEAST((fr.commute_distance_km - 30) * 0.1, 5) ELSE 0 END, 0)
        ) >= 30 THEN ''elevated''
        ELSE ''normal''
    END                                             AS ifc_risk_level,

    -- NÃºmero de sensores activos (de 8 posibles)
    4 + CASE WHEN fr.ambient_noise_db IS NOT NULL THEN 1 ELSE 0 END
      + CASE WHEN fr.ambient_temp_c IS NOT NULL THEN 1 ELSE 0 END
      + CASE WHEN fr.hydration_level IS NOT NULL THEN 1 ELSE 0 END
      + CASE WHEN fr.commute_distance_km IS NOT NULL THEN 1 ELSE 0 END
                                                    AS sensors_active

FROM rrhh.fatigue_records fr
INNER JOIN box00_adn.staff s ON fr.staff_id = s.id;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[rrhh].[v_iluo_compliance_by_machine]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW rrhh.v_iluo_compliance_by_machine
AS
/*
  Vista    : rrhh.v_iluo_compliance_by_machine
  PropÃ³sito: Muestra para cada mÃ¡quina con requisito genÃ©rico ILUO configurado
             el nivel mÃ­nimo requerido, total de operarios activos evaluados,
             cuÃ¡ntos cumplen y cuÃ¡ntos no, y el ratio de cobertura.
  Creada en: V232

  ImplementaciÃ³n set-based con CTEs precalculadas:
    - requisitos:          requisitos genÃ©ricos (phase_type_id IS NULL) por mÃ¡quina
    - operarios:           operarios activos
    - mejor_nivel_operario: mejor rango ILUO vigente por operario (MAX de rango)
    - cumplimiento:        cruce (mÃ¡quina Ã— operario) con indicador cumple/no cumple

  Sin CROSS JOIN + funciÃ³n escalar por fila (escala mal con miles de operarios).
  ERR-4: expiry_date DATE (columna real en rrhh.iluo_qualifications).
  ERR-3: asset_code (columna real en master.machines).
*/
WITH
-- Requisitos genÃ©ricos por mÃ¡quina (phase_type_id IS NULL â€” un registro por mÃ¡quina)
requisitos AS (
    SELECT
        mir.machine_id,
        mir.minimum_level,
        mir.is_critical,
        dbo.fn_iluo_level_rank(mir.minimum_level) AS rango_minimo
    FROM master.machine_iluo_requirements AS mir
    WHERE mir.phase_type_id IS NULL
),
-- Operarios activos
operarios AS (
    SELECT id AS operator_id
    FROM   box00_adn.staff
    WHERE  is_active = 1
),
-- Para cada operario: mejor nivel ILUO vigente (mÃ¡ximo rango entre sus cualificaciones activas)
-- ERR-4: expiry_date DATE (no expires_at)
mejor_nivel_operario AS (
    SELECT
        iq.staff_id                                   AS operator_id,
        MAX(dbo.fn_iluo_level_rank(iq.level))         AS mejor_rango
    FROM rrhh.iluo_qualifications AS iq
    WHERE iq.is_active   = 1
      AND (iq.expiry_date IS NULL OR iq.expiry_date > CAST(GETDATE() AS DATE))
    GROUP BY iq.staff_id
),
-- Cruce set-based: para cada (requisito, operario) determinar si cumple
cumplimiento AS (
    SELECT
        r.machine_id,
        r.minimum_level,
        r.is_critical,
        r.rango_minimo,
        o.operator_id,
        CASE
            WHEN ISNULL(mno.mejor_rango, 0) >= r.rango_minimo THEN 1
            ELSE 0
        END AS cumple
    FROM   requisitos   AS r
    CROSS JOIN operarios AS o
    LEFT JOIN mejor_nivel_operario AS mno ON mno.operator_id = o.operator_id
)
SELECT
    c.machine_id,
    m.name                                          AS maquina_nombre,
    -- ERR-3: asset_code (no machine_code)
    m.asset_code                                    AS maquina_codigo,
    c.minimum_level                                 AS nivel_requerido,
    c.rango_minimo                                  AS rango_requerido,
    c.is_critical,
    COUNT(*)                                        AS total_operarios_activos,
    SUM(CASE WHEN c.cumple = 1 THEN 1 ELSE 0 END)  AS operarios_cualificados,
    SUM(CASE WHEN c.cumple = 0 THEN 1 ELSE 0 END)  AS operarios_sin_nivel,
    CAST(
        SUM(CASE WHEN c.cumple = 1 THEN 1.0 ELSE 0.0 END)
        / NULLIF(COUNT(*), 0)
    AS DECIMAL(5, 2))                               AS ratio_cobertura
FROM cumplimiento AS c
INNER JOIN master.machines AS m ON m.id = c.machine_id
GROUP BY
    c.machine_id,
    m.name,
    m.asset_code,
    c.minimum_level,
    c.rango_minimo,
    c.is_critical;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[rrhh].[v_operator_fatigue_realtime]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW rrhh.v_operator_fatigue_realtime AS
WITH work_7d AS (
    SELECT
        ptl.operator_id,
        SUM(ptl.duration_minutes) / 60.0 AS hours_7d,
        COUNT(DISTINCT CAST(ptl.started_at AS DATE)) AS days_worked_7d,
        SUM(CASE WHEN ptl.checkout_reason IS NOT NULL AND ptl.checkout_reason <> ''normal'' THEN 1 ELSE 0 END) AS pause_count_7d,
        MAX(ptl.ended_at) AS last_activity
    FROM maintenance.phase_time_logs ptl
    WHERE ptl.is_active = 1 AND ptl.started_at >= DATEADD(DAY, -7, SYSDATETIME()) AND ptl.duration_minutes IS NOT NULL
    GROUP BY ptl.operator_id
),
underruns_7d AS (
    SELECT qf.created_by AS operator_id, COUNT(*) AS underrun_count_7d
    FROM maintenance.quality_flags qf
    WHERE qf.flag_type = ''time_underrun'' AND qf.is_active = 1 AND qf.created_at >= DATEADD(DAY, -7, SYSDATETIME())
    GROUP BY qf.created_by
),
consecutive AS (
    SELECT ptl.operator_id,
        COUNT(DISTINCT CAST(ptl.started_at AS DATE)) AS consecutive_days
    FROM maintenance.phase_time_logs ptl
    WHERE ptl.is_active = 1 AND ptl.duration_minutes IS NOT NULL
      AND ptl.started_at >= DATEADD(DAY, -14, SYSDATETIME())
      AND CAST(ptl.started_at AS DATE) >= (
          SELECT ISNULL(DATEADD(DAY, 1,
              (SELECT TOP 1 d.dt FROM (
                  SELECT DATEADD(DAY, -n.n, CAST(SYSDATETIME() AS DATE)) AS dt
                  FROM (VALUES (0),(1),(2),(3),(4),(5),(6),(7),(8),(9),(10),(11),(12),(13)) n(n)
              ) d WHERE d.dt NOT IN (
                  SELECT DISTINCT CAST(p2.started_at AS DATE) FROM maintenance.phase_time_logs p2
                  WHERE p2.operator_id = ptl.operator_id AND p2.is_active = 1 AND p2.duration_minutes IS NOT NULL
              ) AND d.dt < CAST(SYSDATETIME() AS DATE) ORDER BY d.dt DESC)
          ), DATEADD(DAY, -14, CAST(SYSDATETIME() AS DATE)))
      )
    GROUP BY ptl.operator_id
)
SELECT
    s.id AS staff_id, s.employee_code,
    s.first_name + N'' '' + s.last_name AS staff_name,
    s.company_id,
    ISNULL(w.hours_7d, 0) AS hours_7d,
    ISNULL(w.days_worked_7d, 0) AS days_worked_7d,
    ISNULL(c.consecutive_days, 0) AS consecutive_days,
    ISNULL(w.pause_count_7d, 0) AS pause_count_7d,
    ISNULL(u.underrun_count_7d, 0) AS underrun_count_7d,
    w.last_activity,
    CAST(
        LEAST(CASE WHEN ISNULL(w.hours_7d, 0) > 40 THEN (ISNULL(w.hours_7d, 0) - 40) * 2.0 ELSE 0 END, 30)
      + LEAST(CASE WHEN ISNULL(c.consecutive_days, 0) > 5 THEN (ISNULL(c.consecutive_days, 0) - 5) * 5.0 ELSE 0 END, 25)
      + LEAST(ISNULL(w.pause_count_7d, 0) * 4.0, 20)
      + LEAST(ISNULL(u.underrun_count_7d, 0) * 5.0, 15)
      + LEAST(CASE WHEN ISNULL(w.days_worked_7d, 0) > 0 AND (ISNULL(w.hours_7d, 0) / ISNULL(w.days_worked_7d, 1)) > 8
                   THEN ((ISNULL(w.hours_7d, 0) / ISNULL(w.days_worked_7d, 1)) - 8) * 3.0 ELSE 0 END, 10)
    AS DECIMAL(5,2)) AS auto_ifc_score,
    CASE
        WHEN LEAST(CASE WHEN ISNULL(w.hours_7d, 0) > 40 THEN (ISNULL(w.hours_7d, 0) - 40) * 2.0 ELSE 0 END, 30) + LEAST(CASE WHEN ISNULL(c.consecutive_days, 0) > 5 THEN (ISNULL(c.consecutive_days, 0) - 5) * 5.0 ELSE 0 END, 25) + LEAST(ISNULL(w.pause_count_7d, 0) * 4.0, 20) + LEAST(ISNULL(u.underrun_count_7d, 0) * 5.0, 15) + LEAST(CASE WHEN ISNULL(w.days_worked_7d, 0) > 0 AND (ISNULL(w.hours_7d, 0) / ISNULL(w.days_worked_7d, 1)) > 8 THEN ((ISNULL(w.hours_7d, 0) / ISNULL(w.days_worked_7d, 1)) - 8) * 3.0 ELSE 0 END, 10) >= 70 THEN ''critical''
        WHEN LEAST(CASE WHEN ISNULL(w.hours_7d, 0) > 40 THEN (ISNULL(w.hours_7d, 0) - 40) * 2.0 ELSE 0 END, 30) + LEAST(CASE WHEN ISNULL(c.consecutive_days, 0) > 5 THEN (ISNULL(c.consecutive_days, 0) - 5) * 5.0 ELSE 0 END, 25) + LEAST(ISNULL(w.pause_count_7d, 0) * 4.0, 20) + LEAST(ISNULL(u.underrun_count_7d, 0) * 5.0, 15) + LEAST(CASE WHEN ISNULL(w.days_worked_7d, 0) > 0 AND (ISNULL(w.hours_7d, 0) / ISNULL(w.days_worked_7d, 1)) > 8 THEN ((ISNULL(w.hours_7d, 0) / ISNULL(w.days_worked_7d, 1)) - 8) * 3.0 ELSE 0 END, 10) >= 50 THEN ''high''
        WHEN LEAST(CASE WHEN ISNULL(w.hours_7d, 0) > 40 THEN (ISNULL(w.hours_7d, 0) - 40) * 2.0 ELSE 0 END, 30) + LEAST(CASE WHEN ISNULL(c.consecutive_days, 0) > 5 THEN (ISNULL(c.consecutive_days, 0) - 5) * 5.0 ELSE 0 END, 25) + LEAST(ISNULL(w.pause_count_7d, 0) * 4.0, 20) + LEAST(ISNULL(u.underrun_count_7d, 0) * 5.0, 15) + LEAST(CASE WHEN ISNULL(w.days_worked_7d, 0) > 0 AND (ISNULL(w.hours_7d, 0) / ISNULL(w.days_worked_7d, 1)) > 8 THEN ((ISNULL(w.hours_7d, 0) / ISNULL(w.days_worked_7d, 1)) - 8) * 3.0 ELSE 0 END, 10) >= 30 THEN ''elevated''
        ELSE ''normal''
    END AS auto_risk_level
FROM box00_adn.staff s
LEFT JOIN work_7d w ON w.operator_id = s.id
LEFT JOIN underruns_7d u ON u.operator_id = s.id
LEFT JOIN consecutive c ON c.operator_id = s.id
WHERE s.is_active = 1;' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[rrhh].[v_pgo_companero]'))
EXEC dbo.sp_executesql @statement = N'
CREATE   VIEW rrhh.v_pgo_companero AS
SELECT
  s.id as staff_id,
  s.first_name + '' '' + s.last_name as companero,
  s.company_id,
  (SELECT COUNT(*) FROM rrhh.pgo_recognitions pr WHERE pr.to_staff_id = s.id AND pr.created_at >= DATEADD(DAY, -90, SYSDATETIME())) as recognitions_received_90d,
  (SELECT COUNT(*) FROM rrhh.pgo_recognitions pr WHERE pr.from_staff_id = s.id AND pr.created_at >= DATEADD(DAY, -90, SYSDATETIME())) as recognitions_given_90d,
  (SELECT ISNULL(SUM(pr.points), 0) FROM rrhh.pgo_recognitions pr WHERE pr.to_staff_id = s.id) as total_points_received,
  (SELECT COUNT(*) FROM rrhh.staff_badges sb WHERE sb.staff_id = s.id AND sb.is_active = 1) as badges_count,
  (SELECT ISNULL(SUM(ks.duration_hours), 0) FROM rrhh.pgo_knowledge_shares ks WHERE ks.teacher_id = s.id) as teaching_hours,
  (SELECT COUNT(*) FROM rrhh.pgo_improvement_proposals ip WHERE ip.proposer_id = s.id) as proposals_total,
  (SELECT COUNT(*) FROM rrhh.pgo_improvement_proposals ip WHERE ip.proposer_id = s.id AND ip.status = ''completed'') as proposals_completed,
  (SELECT MAX(iq.level) FROM rrhh.iluo_qualifications iq WHERE iq.staff_id = s.id AND iq.is_active = 1) as max_iluo_level
FROM box00_adn.staff s
WHERE s.is_active = 1;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[rrhh].[v_pgo_ranking]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW rrhh.v_pgo_ranking AS
SELECT TOP 100
  s.id as staff_id,
  s.first_name + '' '' + s.last_name as companero,
  s.company_id,
  ISNULL((SELECT SUM(pr.points) FROM rrhh.pgo_recognitions pr WHERE pr.to_staff_id = s.id), 0)
  + ISNULL((SELECT COUNT(*) * 5 FROM rrhh.pgo_recognitions pr WHERE pr.from_staff_id = s.id), 0)
  + ISNULL((SELECT SUM(ip.points_awarded) FROM rrhh.pgo_improvement_proposals ip WHERE ip.proposer_id = s.id), 0)
  + ISNULL((SELECT CAST(SUM(ks.duration_hours) * 10 AS INT) FROM rrhh.pgo_knowledge_shares ks WHERE ks.teacher_id = s.id), 0)
  + ISNULL((SELECT COUNT(*) * 20 FROM rrhh.staff_badges sb WHERE sb.staff_id = s.id AND sb.is_active = 1), 0)
  as pgo_total_score,
  (SELECT COUNT(*) FROM rrhh.staff_badges sb WHERE sb.staff_id = s.id AND sb.is_active = 1) as badges,
  ISNULL((SELECT SUM(ks.duration_hours) FROM rrhh.pgo_knowledge_shares ks WHERE ks.teacher_id = s.id), 0) as hours_teaching,
  (SELECT COUNT(*) FROM rrhh.pgo_improvement_proposals ip WHERE ip.proposer_id = s.id AND ip.status = ''completed'') as kaizens_completed
FROM box00_adn.staff s
WHERE s.is_active = 1
ORDER BY pgo_total_score DESC;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[rrhh].[v_public_suggestion_wall]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW rrhh.v_public_suggestion_wall AS
SELECT
    p.id,
    p.proposal_code,
    p.entry_type,
    p.priority,
    p.category,
    ISNULL(p.public_title, p.title) AS display_title,
    ISNULL(p.public_description, LEFT(p.description, 200)) AS display_description,
    p.status,
    p.action_taken,
    p.response_text,
    p.actual_saving_eur,
    p.created_at,
    p.completion_date,
    p.responded_at,
    CASE WHEN p.is_anonymous = 1 THEN N''AnÃ³nimo'' ELSE s.first_name + '' '' + s.last_name END AS proposer_display,
    d.name AS affected_department,
    pia.efficacy_level,
    pia.annual_impact_eur,
    CASE
        WHEN p.status = ''completed'' AND pia.efficacy_level IN (''total'',''supera_expectativas'') THEN ''success''
        WHEN p.status = ''completed'' THEN ''resolved''
        WHEN p.status = ''rejected'' THEN ''rejected''
        WHEN p.status IN (''in_progress'',''implementing'') THEN ''in_progress''
        ELSE ''pending''
    END AS wall_status
FROM rrhh.pgo_improvement_proposals p
LEFT JOIN box00_adn.staff s ON s.id = p.proposer_id
LEFT JOIN box00_adn.departments d ON d.id = p.affected_department_id
LEFT JOIN rrhh.proposal_impact_assessments pia ON pia.proposal_id = p.id AND pia.is_active = 1
WHERE p.is_public = 1
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[rrhh].[v_safety_dashboard]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW rrhh.v_safety_dashboard AS
SELECT
  c.id AS company_id,
  (SELECT COUNT(*) FROM rrhh.workplace_incidents wi
   WHERE wi.company_id = c.id AND wi.incident_type = ''accident''
   AND wi.incident_date >= DATEADD(YEAR, -1, SYSDATETIME())) as accidents_12m,
  (SELECT COUNT(*) FROM rrhh.workplace_incidents wi
   WHERE wi.company_id = c.id AND wi.incident_type = ''near_miss''
   AND wi.incident_date >= DATEADD(YEAR, -1, SYSDATETIME())) as near_misses_12m,
  (SELECT ISNULL(SUM(wi.days_lost), 0) FROM rrhh.workplace_incidents wi
   WHERE wi.company_id = c.id
   AND wi.incident_date >= DATEADD(YEAR, -1, SYSDATETIME())) as days_lost_12m,
  (SELECT COUNT(*) FROM rrhh.risk_assessments ra
   WHERE ra.company_id = c.id AND ra.is_active = 1
   AND ra.risk_score >= 60) as intolerable_risks,
  (SELECT COUNT(*) FROM rrhh.risk_assessments ra
   WHERE ra.company_id = c.id AND ra.is_active = 1
   AND ra.risk_score >= 30 AND ra.risk_score < 60) as high_risks,
  (SELECT COUNT(*) FROM rrhh.safety_trainings st
   WHERE st.company_id = c.id AND st.status = ''completed''
   AND st.completed_at >= DATEADD(YEAR, -1, SYSDATETIME())) as trainings_completed_12m,
  (SELECT COUNT(*) FROM rrhh.safety_trainings st
   WHERE st.company_id = c.id AND st.status = ''planned''
   AND st.scheduled_date >= CAST(SYSDATETIME() AS DATE)) as trainings_upcoming,
  (SELECT COUNT(*) FROM rrhh.workplace_incidents wi
   WHERE wi.company_id = c.id AND wi.status = ''actions_pending''
   AND wi.is_active = 1) as actions_pending
FROM box00_adn.companies c;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[rrhh].[v_staff_assignments_active]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW rrhh.v_staff_assignments_active AS
SELECT sa.id AS assignment_id, sa.staff_id,
    s.first_name + '' '' + s.last_name AS staff_name,
    s.employee_code,
    sa.home_company_id, hc.name AS home_company_name,
    sa.working_company_id, wc.name AS working_company_name,
    sa.assignment_type, sa.start_date, sa.end_date,
    DATEDIFF(DAY, sa.start_date, ISNULL(sa.end_date, CAST(SYSDATETIME() AS DATE))) AS days_assigned,
    sa.notes, sa.created_at
FROM box00_adn.staff_assignments sa
INNER JOIN box00_adn.staff s ON s.id = sa.staff_id
INNER JOIN box00_adn.companies hc ON hc.id = sa.home_company_id
INNER JOIN box00_adn.companies wc ON wc.id = sa.working_company_id
WHERE sa.is_active = 1 AND (sa.end_date IS NULL OR sa.end_date >= CAST(SYSDATETIME() AS DATE));
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[rrhh].[v_staff_iluo_phase_summary]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW rrhh.v_staff_iluo_phase_summary AS
SELECT iq.staff_id, s.first_name+'' ''+s.last_name AS staff_name, s.company_id,
    iq.phase_type_id, pt.name AS phase_name, pt.code AS phase_code,
    iq.level AS iluo_level, iq.required_level,
    CASE
        WHEN iq.required_level IS NULL THEN 1
        WHEN iq.level=''O'' THEN 1
        WHEN iq.level=''U'' AND iq.required_level IN (''I'',''L'',''U'') THEN 1
        WHEN iq.level=''L'' AND iq.required_level IN (''I'',''L'') THEN 1
        WHEN iq.level=''I'' AND iq.required_level=''I'' THEN 1
        ELSE 0
    END AS is_sufficient,
    iq.certified_at, iq.expiry_date,
    CASE WHEN iq.expiry_date IS NOT NULL AND iq.expiry_date<CAST(SYSDATETIME() AS DATE) THEN 1 ELSE 0 END AS is_expired,
    iq.created_at, iq.modified_at
FROM rrhh.iluo_qualifications iq
INNER JOIN box00_adn.staff s ON s.id=iq.staff_id
INNER JOIN master.manufacturing_phase_types pt ON pt.id=iq.phase_type_id
WHERE iq.is_active=1 AND s.is_active=1;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[rrhh].[v_staff_salary_breakdown]'))
EXEC dbo.sp_executesql @statement = N'CREATE   VIEW rrhh.v_staff_salary_breakdown AS
SELECT s.id AS staff_id, s.first_name + '' '' + s.last_name AS staff_name, s.employee_number, s.company_id,
    s.department_id, d.name AS department_name, sg.group_code, sg.group_name, sg.base_salary_annual_eur,
    sg.extra_payments_eur, sg.transport_plus_eur, sg.seniority_plus_per_year_eur,
    ISNULL(s.voluntary_improvement_eur,0) AS voluntary_improvement_eur,
    sg.base_salary_annual_eur + ISNULL(sg.extra_payments_eur,0) + ISNULL(sg.transport_plus_eur,0) + ISNULL(s.voluntary_improvement_eur,0) AS total_annual_package_eur,
    sg.convenio_reference, sg.effective_date, sg.expiry_date
FROM box00_adn.staff s
LEFT JOIN rrhh.salary_groups sg ON sg.id = s.salary_group_id
LEFT JOIN box00_adn.departments d ON d.id = s.department_id
WHERE s.is_active = 1;
' 
GO

-- ##### FUNCIONES (2) — IF NOT EXISTS #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[fn_empleados_rls_block]') AND type in (N'FN', N'IF', N'TF', N'FS', N'FT'))
BEGIN
execute dbo.sp_executesql @statement = N'
-- â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•
-- STEP 3: Create BLOCK predicate function (for INSERT/UPDATE/DELETE)
-- Denies operations if company_id doesn''t match session context
-- â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•

CREATE FUNCTION rrhh.fn_empleados_rls_block(@company_id UNIQUEIDENTIFIER)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
    SELECT 1 AS block_result
    WHERE @company_id <> CAST(SESSION_CONTEXT(N''company_id'') AS UNIQUEIDENTIFIER)
       AND CAST(SESSION_CONTEXT(N''is_admin'') AS BIT) <> 1
' 
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[rrhh].[fn_empleados_rls_filter]') AND type in (N'FN', N'IF', N'TF', N'FS', N'FT'))
BEGIN
execute dbo.sp_executesql @statement = N'
-- â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•
-- STEP 2: Create FILTER predicate function (for SELECT)
-- Uses SESSION_CONTEXT to get current user''s company_id
-- â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•

CREATE FUNCTION rrhh.fn_empleados_rls_filter(@company_id UNIQUEIDENTIFIER)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
    SELECT 1 AS filter_result
    WHERE @company_id = CAST(SESSION_CONTEXT(N''company_id'') AS UNIQUEIDENTIFIER)
       OR CAST(SESSION_CONTEXT(N''is_admin'') AS BIT) = 1
' 
END

GO

-- ##### PROCEDIMIENTOS (5) — CREATE OR ALTER #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE OR ALTER PROCEDURE rrhh.sp_generar_numero_empleado
    @empresa_id UNIQUEIDENTIFIER,
    @numero_empleado_out VARCHAR(50) OUTPUT
AS
BEGIN
    SET NOCOUNT ON

    DECLARE @date_prefix VARCHAR(10) = FORMAT(GETUTCDATE(), 'yyyyMMdd')
    DECLARE @sequence INT
    DECLARE @max_seq INT

    SELECT @max_seq = ISNULL(MAX(CAST(SUBSTRING(numero_empleado, 13, 5) AS INT)), 0)
    FROM rrhh.empleados
    WHERE empresa_id = @empresa_id
      AND numero_empleado LIKE 'EMP-' + @date_prefix + '-%'

    SET @sequence = @max_seq + 1

    IF @sequence > 99999
    BEGIN
        RAISERROR('Maximum employees per day exceeded', 16, 1)
        RETURN -1
    END

    SET @numero_empleado_out = 'EMP-' + @date_prefix + '-' + RIGHT('00000' + CAST(@sequence AS VARCHAR(5)), 5)

    PRINT 'Generated numero_empleado: ' + @numero_empleado_out
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE OR ALTER PROCEDURE rrhh.sp_generate_knowledge_transfer_plan
    @company_id UNIQUEIDENTIFIER = NULL,
    @seniority_years INT = 20,
    @dry_run BIT = 0
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        
    SET NOCOUNT ON;

    /*
    Generates knowledge transfer requirements for employees with high seniority.
    Criteria: hire_date > @seniority_years ago (default 20 years).
    For each qualifying employee, creates transfer requirements for their
    ILUO-qualified skills at level U or O (highest expertise).

    @company_id: Filter by company (NULL = all companies)
    @seniority_years: Minimum years of seniority to trigger (default 20)
    @dry_run: 1 = only show what would be created, 0 = actually insert
    */

    DECLARE @seniors TABLE (
        staff_id UNIQUEIDENTIFIER,
        first_name NVARCHAR(100),
        last_name NVARCHAR(100),
        hire_date DATE,
        years_seniority INT,
        company_id UNIQUEIDENTIFIER
    );

    INSERT INTO @seniors
    SELECT
        s.id, s.first_name, s.last_name, s.hire_date,
        DATEDIFF(YEAR, s.hire_date, SYSDATETIME()),
        s.company_id
    FROM box00_adn.staff s
    WHERE s.is_active = 1
      AND s.hire_date IS NOT NULL
      AND DATEDIFF(YEAR, s.hire_date, SYSDATETIME()) >= @seniority_years
      AND (@company_id IS NULL OR s.company_id = @company_id);

    SELECT
        sr.staff_id,
        sr.first_name + ' ' + sr.last_name AS employee_name,
        sr.years_seniority,
        COUNT(iq.id) AS high_skills_count
    FROM @seniors sr
    LEFT JOIN rrhh.iluo_qualifications iq
        ON iq.staff_id = sr.staff_id
        AND iq.level IN ('U', 'O')
    GROUP BY sr.staff_id, sr.first_name, sr.last_name, sr.years_seniority
    ORDER BY sr.years_seniority DESC;

    IF @dry_run = 0
    BEGIN
        INSERT INTO rrhh.knowledge_transfer_requirements (
            id, departing_staff_id, skill_id, iluo_level_to_transfer,
            status, target_date, notes, created_at, company_id
        )
        SELECT
            NEWID(),
            sr.staff_id,
            iq.phase_type_id,
            iq.level,
            'pending',
            DATEADD(MONTH, 6, SYSDATETIME()),
            N'Auto-generated: employee has ' + CAST(sr.years_seniority AS VARCHAR) + N' years seniority. Critical knowledge at risk.',
            SYSDATETIME(),
            sr.company_id
        FROM @seniors sr
        INNER JOIN rrhh.iluo_qualifications iq
            ON iq.staff_id = sr.staff_id
            AND iq.level IN ('U', 'O')
        WHERE NOT EXISTS (
            SELECT 1 FROM rrhh.knowledge_transfer_requirements ktr
            WHERE ktr.departing_staff_id = sr.staff_id
              AND ktr.skill_id = iq.phase_type_id
              AND ktr.is_active = 1
        );

        DECLARE @created INT = @@ROWCOUNT;
        PRINT 'Created ' + CAST(@created AS VARCHAR) + ' knowledge transfer requirements';
    END
    ELSE
    BEGIN
        SELECT
            sr.first_name + ' ' + sr.last_name AS employee_name,
            sr.years_seniority,
            iq.phase_type_id AS skill_id,
            iq.level AS iluo_level,
            'Would create transfer requirement' AS action
        FROM @seniors sr
        INNER JOIN rrhh.iluo_qualifications iq
            ON iq.staff_id = sr.staff_id
            AND iq.level IN ('U', 'O')
        WHERE NOT EXISTS (
            SELECT 1 FROM rrhh.knowledge_transfer_requirements ktr
            WHERE ktr.departing_staff_id = sr.staff_id
              AND ktr.skill_id = iq.phase_type_id
              AND ktr.is_active = 1
        )
        ORDER BY sr.years_seniority DESC;

        PRINT 'DRY RUN: No records inserted. Remove @dry_run=1 to execute.';
    END

    END TRY
    BEGIN CATCH
        INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message)
        VALUES ('rrhh', 'sp_generate_knowledge_transfer_plan', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE());
        THROW;
    END CATCH
END
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE OR ALTER PROCEDURE rrhh.sp_offboard_employee
    @staff_id   UNIQUEIDENTIFIER,
    @company_id UNIQUEIDENTIFIER,
    @transfer_seniority_threshold INT = 3,
    @dry_run    BIT = 1
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        -- (0) Validacion
        IF NOT EXISTS (SELECT 1 FROM box00_adn.staff WHERE id = @staff_id AND company_id = @company_id)
        BEGIN
            RAISERROR(N'staff_id no existe en la empresa indicada.', 16, 1);
            RETURN;
        END

        IF NOT EXISTS (SELECT 1 FROM box00_adn.staff WHERE id = @staff_id AND is_active = 1)
        BEGIN
            RAISERROR(N'staff ya esta inactivo. Nada que hacer.', 16, 1);
            RETURN;
        END

        DECLARE @oms_open INT, @badges_active INT, @sessions_closed INT = 0, @badges_revoked INT = 0;
        SELECT @oms_open = COUNT(*) FROM production.operator_machine_sessions
            WHERE operator_id = @staff_id AND ended_at IS NULL AND is_active = 1;
        SELECT @badges_active = COUNT(*) FROM rrhh.staff_badges
            WHERE staff_id = @staff_id AND is_active = 1;

        PRINT N'== sp_offboard_employee ==';
        PRINT CONCAT(N'  staff_id=', CAST(@staff_id AS NVARCHAR(36)));
        PRINT CONCAT(N'  OMS sesiones abiertas: ', @oms_open);
        PRINT CONCAT(N'  badges activos: ', @badges_active);
        PRINT CONCAT(N'  dry_run: ', @dry_run);

        IF @dry_run = 1
        BEGIN
            PRINT N'(dry_run) NO se aplican cambios. Use @dry_run=0 para ejecutar.';
            RETURN;
        END

        BEGIN TRANSACTION;

        -- (1) Generar plan de transferencia si no existe (delega al SP existente)
        EXEC rrhh.sp_generate_knowledge_transfer_plan
            @company_id = @company_id,
            @seniority_years = @transfer_seniority_threshold,
            @dry_run = 0;

        -- (2) Cerrar sesiones OMS abiertas marcandolas zombie cerradas por sistema
        UPDATE production.operator_machine_sessions
        SET ended_at = SYSUTCDATETIME(),
            operator_checkout_at = SYSUTCDATETIME(),
            is_zombie = 1,
            zombie_detected_at = SYSUTCDATETIME(),
            zombie_closed_by_system = 1,
            modified_at = SYSUTCDATETIME()
        WHERE operator_id = @staff_id
          AND ended_at IS NULL
          AND is_active = 1;
        SET @sessions_closed = @@ROWCOUNT;

        -- (3) Revocar badges activos
        UPDATE rrhh.staff_badges
        SET is_active = 0,
            modified_at = SYSUTCDATETIME()
        WHERE staff_id = @staff_id AND is_active = 1;
        SET @badges_revoked = @@ROWCOUNT;

        -- (4) Registro en chr_events
        -- event_type valido: 'tool_returned' es el mas cercano a "offboarding";
        -- alternativa: usar 'other' con descripcion clara
        INSERT INTO rrhh.chr_events
            (id, staff_id, event_type, event_date, description, company_id, created_at)
        SELECT
            NEWID(),
            @staff_id,
            'other',
            CAST(SYSUTCDATETIME() AS DATE),
            N'Offboarding ejecutado por sp_offboard_employee V373 â€” sesiones cerradas: '
                + CAST(@sessions_closed AS NVARCHAR(10))
                + N', badges revocados: ' + CAST(@badges_revoked AS NVARCHAR(10)),
            @company_id,
            SYSUTCDATETIME()
        WHERE EXISTS (SELECT 1 FROM sys.tables WHERE object_id = OBJECT_ID('rrhh.chr_events'))
          AND EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('rrhh.chr_events') AND name = 'event_date');

        -- (5) Marcar staff inactivo (el trigger TR_staff_offboarding_check valida)
        UPDATE box00_adn.staff
        SET is_active = 0,
            modified_at = SYSUTCDATETIME()
        WHERE id = @staff_id;

        COMMIT TRANSACTION;

        PRINT N'== Offboarding completado ==';
        PRINT CONCAT(N'  sesiones cerradas: ', @sessions_closed);
        PRINT CONCAT(N'  badges revocados: ', @badges_revoked);

        SELECT @staff_id AS staff_id, @sessions_closed AS sessions_closed,
               @badges_revoked AS badges_revoked, N'COMPLETED' AS result;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        IF OBJECT_ID('dbo.sp_error_log','U') IS NOT NULL
            INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message)
            VALUES ('rrhh', 'sp_offboard_employee', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE());
        ;THROW;
    END CATCH;
END;

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE OR ALTER PROCEDURE rrhh.sp_update_encrypted_pii
    @empleado_id BIGINT,
    @dni_encrypted VARBINARY(MAX) = NULL,
    @email_encrypted VARBINARY(MAX) = NULL,
    @salario_encrypted VARBINARY(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        
    SET NOCOUNT ON

    UPDATE rrhh.empleados
    SET
        dni_encrypted = ISNULL(@dni_encrypted, dni_encrypted),
        email_encrypted = ISNULL(@email_encrypted, email_encrypted),
        salario_encrypted = ISNULL(@salario_encrypted, salario_encrypted),
        updated_at = GETDATE()
    WHERE id = @empleado_id

    IF @@ROWCOUNT = 0
    BEGIN
        RAISERROR('Employee not found', 16, 1)
        RETURN -1
    END

    -- Log to audit trail (get company_id from the updated record)
    DECLARE @company_id UNIQUEIDENTIFIER
    SELECT @company_id = company_id FROM rrhh.empleados WHERE id = @empleado_id

    INSERT INTO security.audit_trail (tabla, operation, record_id, cambios, usuario_id, company_id, timestamp)
    VALUES ('rrhh.empleados', 'ENCRYPT_UPDATE', @empleado_id, 'PII fields encrypted',
            SUSER_NAME(),  -- Use SUSER_NAME() instead of USER_ID()
            @company_id,
            GETDATE())

    PRINT 'Updated encrypted PII for empleado_id: ' + CAST(@empleado_id AS VARCHAR)

    END TRY
    BEGIN CATCH
        INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message)
        VALUES ('rrhh', 'sp_update_encrypted_pii', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE());
        THROW;
    END CATCH
END
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
/* =====================================================================
   rrhh.sp_validate_salary_compliance
   ---------------------------------------------------------------------
   Valida cumplimiento de Convenio Colectivo. Devuelve UN solo resultset
   con todas las incidencias detectadas (columnas homogeneas) para que el
   endpoint GET /api/v1/rrhh/salary-compliance-check las liste.

   Objeto NUEVO (no choca con trg_protect_critical_tables).

   Parametros:
     @company_id  UNIQUEIDENTIFIER = NULL  -> filtra por empresa (NULL = todas)
     @check_date  DATE             = NULL  -> fecha de referencia (NULL = hoy)

   Incidencias detectadas (issue_type):
     - STAFF_SIN_GRUPO        : empleado activo sin grupo salarial asignado
     - STAFF_GRUPO_INACTIVO   : empleado activo en grupo salarial inactivo
     - GRUPO_CONVENIO_EXPIRADO: grupo asignado a personal cuyo convenio
                                (expiry_date) ya caduco a la fecha de control
     - GRUPO_BAJO_SMI         : grupo salarial activo con salario base anual
                                por debajo del SMI legal de referencia

   Columnas del resultset (homogeneas, siempre presentes):
     issue_type, severity, staff_id, employee_code, staff_name,
     salary_group_id, group_code, company_id, company_name,
     detail, detected_value, threshold_value
   ===================================================================== */
CREATE OR ALTER PROCEDURE rrhh.sp_validate_salary_compliance
    @company_id UNIQUEIDENTIFIER = NULL,
    @check_date DATE = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @today DATE = ISNULL(@check_date, CAST(SYSDATETIME() AS DATE));

    /* SMI 2024 Espana: 1.134 EUR/mes x 14 pagas = 15.876 EUR/ano.
       Umbral de referencia para detectar grupos por debajo del minimo legal.
       Si en el futuro se quiere parametrizar, anadir tabla de config. */
    DECLARE @smi_anual DECIMAL(12,2) = 15876.00;

    ;WITH issues AS (
        /* 1) Empleados activos SIN grupo salarial */
        SELECT
            CAST('STAFF_SIN_GRUPO' AS VARCHAR(40))       AS issue_type,
            CAST('high' AS VARCHAR(10))                  AS severity,
            s.id                                         AS staff_id,
            s.employee_code                              AS employee_code,
            RTRIM(s.first_name + ' ' + s.last_name)      AS staff_name,
            CAST(NULL AS UNIQUEIDENTIFIER)               AS salary_group_id,
            CAST(NULL AS VARCHAR(20))                    AS group_code,
            s.company_id                                 AS company_id,
            c.name                                       AS company_name,
            CAST('Empleado activo sin grupo salarial (Convenio) asignado' AS NVARCHAR(300)) AS detail,
            CAST(NULL AS DECIMAL(12,2))                  AS detected_value,
            CAST(NULL AS DECIMAL(12,2))                  AS threshold_value
        FROM box00_adn.staff s
        JOIN box00_adn.companies c ON c.id = s.company_id
        WHERE s.is_active = 1
          AND s.salary_group_id IS NULL
          AND (@company_id IS NULL OR s.company_id = @company_id)

        UNION ALL

        /* 2) Empleados activos en grupo salarial INACTIVO */
        SELECT
            'STAFF_GRUPO_INACTIVO',
            'high',
            s.id,
            s.employee_code,
            RTRIM(s.first_name + ' ' + s.last_name),
            g.id,
            g.group_code,
            s.company_id,
            c.name,
            CAST('Empleado activo asignado a un grupo salarial inactivo' AS NVARCHAR(300)),
            g.base_salary_annual_eur,
            NULL
        FROM box00_adn.staff s
        JOIN box00_adn.companies c ON c.id = s.company_id
        JOIN rrhh.salary_groups g ON g.id = s.salary_group_id
        WHERE s.is_active = 1
          AND g.is_active = 0
          AND (@company_id IS NULL OR s.company_id = @company_id)

        UNION ALL

        /* 3) Empleados con grupo cuyo convenio ya expiro a la fecha de control */
        SELECT
            'GRUPO_CONVENIO_EXPIRADO',
            'medium',
            s.id,
            s.employee_code,
            RTRIM(s.first_name + ' ' + s.last_name),
            g.id,
            g.group_code,
            s.company_id,
            c.name,
            CAST('El convenio del grupo salarial caduco el ' +
                 CONVERT(VARCHAR(10), g.expiry_date, 23) AS NVARCHAR(300)),
            g.base_salary_annual_eur,
            NULL
        FROM box00_adn.staff s
        JOIN box00_adn.companies c ON c.id = s.company_id
        JOIN rrhh.salary_groups g ON g.id = s.salary_group_id
        WHERE s.is_active = 1
          AND g.is_active = 1
          AND g.expiry_date IS NOT NULL
          AND g.expiry_date < @today
          AND (@company_id IS NULL OR s.company_id = @company_id)

        UNION ALL

        /* 4) Grupos salariales activos con base anual por debajo del SMI legal */
        SELECT
            'GRUPO_BAJO_SMI',
            'high',
            CAST(NULL AS UNIQUEIDENTIFIER),
            CAST(NULL AS VARCHAR(20)),
            CAST(NULL AS NVARCHAR(201)),
            g.id,
            g.group_code,
            g.company_id,
            c.name,
            CAST('Salario base anual del grupo por debajo del SMI legal de referencia' AS NVARCHAR(300)),
            g.base_salary_annual_eur,
            @smi_anual
        FROM rrhh.salary_groups g
        LEFT JOIN box00_adn.companies c ON c.id = g.company_id
        WHERE g.is_active = 1
          AND g.base_salary_annual_eur IS NOT NULL
          AND g.base_salary_annual_eur < @smi_anual
          AND (@company_id IS NULL OR g.company_id = @company_id OR g.company_id IS NULL)
    )
    SELECT
        issue_type,
        severity,
        staff_id,
        employee_code,
        staff_name,
        salary_group_id,
        group_code,
        company_id,
        company_name,
        detail,
        detected_value,
        threshold_value
    FROM issues
    ORDER BY
        CASE severity WHEN 'high' THEN 1 WHEN 'medium' THEN 2 ELSE 3 END,
        issue_type,
        staff_name;
END

GO

-- ##### POLITICAS RLS (IF NOT EXISTS + EXEC) #####
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='rls_rrhh_payroll_disputes_outbox')
EXEC('CREATE SECURITY POLICY [dbo].[rls_rrhh_payroll_disputes_outbox] 
ADD FILTER PREDICATE [dbo].[fn_rls_company_and_demo]([company_id],[is_demo_data]) ON [rrhh].[payroll_disputes_outbox],
ADD BLOCK PREDICATE [dbo].[fn_rls_company_and_demo]([company_id],[is_demo_data]) ON [rrhh].[payroll_disputes_outbox] AFTER INSERT,
ADD BLOCK PREDICATE [dbo].[fn_rls_company_and_demo]([company_id],[is_demo_data]) ON [rrhh].[payroll_disputes_outbox] AFTER UPDATE
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='rls_rrhh_pgo_evaluation_disputes_outbox')
EXEC('CREATE SECURITY POLICY [dbo].[rls_rrhh_pgo_evaluation_disputes_outbox] 
ADD FILTER PREDICATE [dbo].[fn_rls_company_and_demo]([company_id],[is_demo_data]) ON [rrhh].[pgo_evaluation_disputes_outbox],
ADD BLOCK PREDICATE [dbo].[fn_rls_company_and_demo]([company_id],[is_demo_data]) ON [rrhh].[pgo_evaluation_disputes_outbox] AFTER INSERT,
ADD BLOCK PREDICATE [dbo].[fn_rls_company_and_demo]([company_id],[is_demo_data]) ON [rrhh].[pgo_evaluation_disputes_outbox] AFTER UPDATE
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='rls_rrhh_sensitive_data_access_log')
EXEC('CREATE SECURITY POLICY [dbo].[rls_rrhh_sensitive_data_access_log] 
ADD FILTER PREDICATE [dbo].[fn_rls_company_and_demo]([company_id],[is_demo_data]) ON [rrhh].[sensitive_data_access_log],
ADD BLOCK PREDICATE [dbo].[fn_rls_company_and_demo]([company_id],[is_demo_data]) ON [rrhh].[sensitive_data_access_log] AFTER INSERT,
ADD BLOCK PREDICATE [dbo].[fn_rls_company_and_demo]([company_id],[is_demo_data]) ON [rrhh].[sensitive_data_access_log] AFTER UPDATE
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='rls_rrhh_sensitive_data_access_log_outbox')
EXEC('CREATE SECURITY POLICY [dbo].[rls_rrhh_sensitive_data_access_log_outbox] 
ADD FILTER PREDICATE [dbo].[fn_rls_company_and_demo]([company_id],[is_demo_data]) ON [rrhh].[sensitive_data_access_log_outbox],
ADD BLOCK PREDICATE [dbo].[fn_rls_company_and_demo]([company_id],[is_demo_data]) ON [rrhh].[sensitive_data_access_log_outbox] AFTER INSERT,
ADD BLOCK PREDICATE [dbo].[fn_rls_company_and_demo]([company_id],[is_demo_data]) ON [rrhh].[sensitive_data_access_log_outbox] AFTER UPDATE
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rrhh_calendar_days')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rrhh_calendar_days] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rrhh].[calendar_days]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rrhh_chr_events')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rrhh_chr_events] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rrhh].[chr_events]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rrhh_chr_snapshots')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rrhh_chr_snapshots] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rrhh].[chr_snapshots]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rrhh_cupula_rrhh_segregation')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rrhh_cupula_rrhh_segregation] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rrhh].[cupula_rrhh_segregation],
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rrhh].[cupula_rrhh_segregation] AFTER INSERT,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rrhh].[cupula_rrhh_segregation] AFTER UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rrhh].[cupula_rrhh_segregation] BEFORE UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rrhh].[cupula_rrhh_segregation] BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rrhh_empleados')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rrhh_empleados] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rrhh].[empleados]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rrhh_employee_absences')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rrhh_employee_absences] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rrhh].[employee_absences]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rrhh_epi_assignments')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rrhh_epi_assignments] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rrhh].[epi_assignments]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rrhh_epi_types')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rrhh_epi_types] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rrhh].[epi_types]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rrhh_fatigue_records')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rrhh_fatigue_records] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rrhh].[fatigue_records]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rrhh_gct_costes_directos')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rrhh_gct_costes_directos] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rrhh].[gct_costes_directos]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rrhh_gct_gastos_indirectos')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rrhh_gct_gastos_indirectos] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rrhh].[gct_gastos_indirectos]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rrhh_gct_parametros')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rrhh_gct_parametros] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rrhh].[gct_parametros]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rrhh_gct_personal')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rrhh_gct_personal] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rrhh].[gct_personal]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rrhh_iluo_matrix')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rrhh_iluo_matrix] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rrhh].[iluo_matrix]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rrhh_iluo_qualifications')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rrhh_iluo_qualifications] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rrhh].[iluo_qualifications]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rrhh_knowledge_transfer_requirements')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rrhh_knowledge_transfer_requirements] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rrhh].[knowledge_transfer_requirements]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rrhh_knowledge_transfer_sessions')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rrhh_knowledge_transfer_sessions] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rrhh].[knowledge_transfer_sessions]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rrhh_machine_iluo_requirements')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rrhh_machine_iluo_requirements] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rrhh].[machine_iluo_requirements]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rrhh_onboarding_kits')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rrhh_onboarding_kits] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rrhh].[onboarding_kits]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rrhh_onboarding_tasks')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rrhh_onboarding_tasks] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rrhh].[onboarding_tasks]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rrhh_pgo_achievements')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rrhh_pgo_achievements] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rrhh].[pgo_achievements]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rrhh_pgo_evaluations')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rrhh_pgo_evaluations] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rrhh].[pgo_evaluations]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rrhh_pgo_improvement_proposals')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rrhh_pgo_improvement_proposals] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rrhh].[pgo_improvement_proposals]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rrhh_pgo_knowledge_shares')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rrhh_pgo_knowledge_shares] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rrhh].[pgo_knowledge_shares]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rrhh_pgo_recognitions')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rrhh_pgo_recognitions] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rrhh].[pgo_recognitions]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rrhh_proposal_collaborators')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rrhh_proposal_collaborators] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rrhh].[proposal_collaborators]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rrhh_proposal_impact_assessments')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rrhh_proposal_impact_assessments] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rrhh].[proposal_impact_assessments]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rrhh_puestos')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rrhh_puestos] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rrhh].[puestos]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rrhh_reputation_badges')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rrhh_reputation_badges] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rrhh].[reputation_badges]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rrhh_risk_assessments')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rrhh_risk_assessments] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rrhh].[risk_assessments]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rrhh_safety_training_attendees')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rrhh_safety_training_attendees] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rrhh].[safety_training_attendees]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rrhh_safety_trainings')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rrhh_safety_trainings] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rrhh].[safety_trainings]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rrhh_salary_groups')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rrhh_salary_groups] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rrhh].[salary_groups]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rrhh_skill_categories')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rrhh_skill_categories] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rrhh].[skill_categories]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rrhh_staff_badges')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rrhh_staff_badges] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rrhh].[staff_badges]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rrhh_wellbeing_surveys')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rrhh_wellbeing_surveys] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rrhh].[wellbeing_surveys],
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rrhh].[wellbeing_surveys] AFTER INSERT,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rrhh].[wellbeing_surveys] AFTER UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rrhh].[wellbeing_surveys] BEFORE UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rrhh].[wellbeing_surveys] BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rrhh_work_calendars')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rrhh_work_calendars] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rrhh].[work_calendars]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_rrhh_workplace_incidents')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_rrhh_workplace_incidents] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [rrhh].[workplace_incidents]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_demo_rrhh_billetera_pgo')
EXEC('CREATE SECURITY POLICY [rrhh].[sp_demo_rrhh_billetera_pgo] 
ADD FILTER PREDICATE [dbo].[fn_demo_filter]([is_demo_data]) ON [rrhh].[billetera_pgo]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
