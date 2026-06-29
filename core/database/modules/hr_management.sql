/* ============================================================================
   MODULO: hr_management  —  archivo canonico (enjambre mitocondrial: 1 .sql por modulo)
   Generado FIELMENTE desde [PaverBD_STAGING] (la BD es la fuente de verdad) via SMO + RLS.
   Idempotente: tablas/vistas/funcs/triggers IF NOT EXISTS; procs CREATE OR ALTER;
   RLS IF NOT EXISTS + EXEC. APLICAR: sqlcmd -S localhost -E -d [PaverBD_STAGING] -I -f 65001 -b -i <archivo>
   Tras re-aplicar: re-baselinear dome_sentry de los procs cambiados.
   Inventario: 2 tablas, 0 vistas, 0 funcs, 1 procs, 2 RLS.
   Dependencias cruzadas (otros modulos) NO se crean aqui. Histórico = migration_history.
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO
-- ##### TABLAS (2) — IF NOT EXISTS + DRI/indices/triggers #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[hr_management].[payroll_records]') AND type in (N'U'))
BEGIN
CREATE TABLE [hr_management].[payroll_records](
	[payroll_id] [int] IDENTITY(1,1) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[employee_id] [varchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[payroll_date] [date] NOT NULL,
	[base_salary] [decimal](12, 2) NOT NULL,
	[overtime_hours] [decimal](10, 2) NULL,
	[overtime_amount] [decimal](12, 2) NULL,
	[deductions] [decimal](12, 2) NULL,
	[net_pay] [decimal](12, 2) NOT NULL,
	[created_date] [datetime2](7) NULL,
PRIMARY KEY CLUSTERED 
(
	[payroll_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[hr_management].[payroll_records]') AND name = N'IX_payroll_company_employee')
CREATE NONCLUSTERED INDEX [IX_payroll_company_employee] ON [hr_management].[payroll_records]
(
	[company_id] ASC,
	[employee_id] ASC,
	[payroll_date] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[hr_management].[DF__payroll_r__overt__28E61E8C]') AND type = 'D')
BEGIN
ALTER TABLE [hr_management].[payroll_records] ADD  DEFAULT ((0)) FOR [overtime_hours]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[hr_management].[DF__payroll_r__overt__29DA42C5]') AND type = 'D')
BEGIN
ALTER TABLE [hr_management].[payroll_records] ADD  DEFAULT ((0)) FOR [overtime_amount]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[hr_management].[DF__payroll_r__deduc__2ACE66FE]') AND type = 'D')
BEGIN
ALTER TABLE [hr_management].[payroll_records] ADD  DEFAULT ((0)) FOR [deductions]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[hr_management].[DF__payroll_r__creat__2BC28B37]') AND type = 'D')
BEGIN
ALTER TABLE [hr_management].[payroll_records] ADD  DEFAULT (getutcdate()) FOR [created_date]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[hr_management].[FK_payroll_company]') AND parent_object_id = OBJECT_ID(N'[hr_management].[payroll_records]'))
ALTER TABLE [hr_management].[payroll_records]  WITH CHECK ADD  CONSTRAINT [FK_payroll_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[hr_management].[FK_payroll_company]') AND parent_object_id = OBJECT_ID(N'[hr_management].[payroll_records]'))
ALTER TABLE [hr_management].[payroll_records] CHECK CONSTRAINT [FK_payroll_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[hr_management].[CK_payroll_records_overtime_amount_nonneg]') AND parent_object_id = OBJECT_ID(N'[hr_management].[payroll_records]'))
ALTER TABLE [hr_management].[payroll_records]  WITH CHECK ADD  CONSTRAINT [CK_payroll_records_overtime_amount_nonneg] CHECK  (([overtime_amount] IS NULL OR [overtime_amount]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[hr_management].[CK_payroll_records_overtime_amount_nonneg]') AND parent_object_id = OBJECT_ID(N'[hr_management].[payroll_records]'))
ALTER TABLE [hr_management].[payroll_records] CHECK CONSTRAINT [CK_payroll_records_overtime_amount_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[hr_management].[CK_payroll_records_overtime_hours_nonneg]') AND parent_object_id = OBJECT_ID(N'[hr_management].[payroll_records]'))
ALTER TABLE [hr_management].[payroll_records]  WITH CHECK ADD  CONSTRAINT [CK_payroll_records_overtime_hours_nonneg] CHECK  (([overtime_hours] IS NULL OR [overtime_hours]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[hr_management].[CK_payroll_records_overtime_hours_nonneg]') AND parent_object_id = OBJECT_ID(N'[hr_management].[payroll_records]'))
ALTER TABLE [hr_management].[payroll_records] CHECK CONSTRAINT [CK_payroll_records_overtime_hours_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[hr_management].[trg_audit_hr_management_payroll_records]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [hr_management].[trg_audit_hr_management_payroll_records] ON [hr_management].[payroll_records]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''hr_management.payroll_records'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [hr_management].[payroll_records] ENABLE TRIGGER [trg_audit_hr_management_payroll_records]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[hr_management].[shift_schedule]') AND type in (N'U'))
BEGIN
CREATE TABLE [hr_management].[shift_schedule](
	[schedule_id] [int] IDENTITY(1,1) NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[employee_id] [varchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[shift_date] [date] NOT NULL,
	[shift_start] [datetime2](7) NOT NULL,
	[shift_end] [datetime2](7) NOT NULL,
	[shift_type] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[created_date] [datetime2](7) NULL,
PRIMARY KEY CLUSTERED 
(
	[schedule_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[hr_management].[shift_schedule]') AND name = N'IX_shift_schedule_company_date')
CREATE NONCLUSTERED INDEX [IX_shift_schedule_company_date] ON [hr_management].[shift_schedule]
(
	[company_id] ASC,
	[shift_date] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[hr_management].[DF__shift_sch__shift__2421696F]') AND type = 'D')
BEGIN
ALTER TABLE [hr_management].[shift_schedule] ADD  DEFAULT ('NORMAL') FOR [shift_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[hr_management].[DF__shift_sch__creat__25158DA8]') AND type = 'D')
BEGIN
ALTER TABLE [hr_management].[shift_schedule] ADD  DEFAULT (getutcdate()) FOR [created_date]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[hr_management].[FK_schedule_company]') AND parent_object_id = OBJECT_ID(N'[hr_management].[shift_schedule]'))
ALTER TABLE [hr_management].[shift_schedule]  WITH CHECK ADD  CONSTRAINT [FK_schedule_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[hr_management].[FK_schedule_company]') AND parent_object_id = OBJECT_ID(N'[hr_management].[shift_schedule]'))
ALTER TABLE [hr_management].[shift_schedule] CHECK CONSTRAINT [FK_schedule_company]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[hr_management].[trg_audit_hr_management_shift_schedule]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [hr_management].[trg_audit_hr_management_shift_schedule] ON [hr_management].[shift_schedule]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''hr_management.shift_schedule'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [hr_management].[shift_schedule] ENABLE TRIGGER [trg_audit_hr_management_shift_schedule]
GO

-- ##### VISTAS (0) — IF NOT EXISTS #####
GO

-- ##### FUNCIONES (0) — IF NOT EXISTS #####
GO

-- ##### PROCEDIMIENTOS (1) — CREATE OR ALTER #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

CREATE OR ALTER PROCEDURE hr_management.sp_process_payroll
    @company_id UNIQUEIDENTIFIER,
    @employee_id VARCHAR(100),
    @payroll_date DATE,
    @payroll_id INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        
    DECLARE @base DECIMAL(12,2), @overtime DECIMAL(12,2), @net DECIMAL(12,2)
    SET @base = 2500.00
    SET @overtime = (SELECT SUM(DATEDIFF(HOUR, shift_start, shift_end)) * 50 FROM hr_management.shift_schedule WHERE employee_id = @employee_id AND CAST(shift_date AS DATE) = @payroll_date)
    SET @net = @base + ISNULL(@overtime, 0) - 500
    INSERT INTO hr_management.payroll_records (company_id, employee_id, payroll_date, base_salary, overtime_amount, deductions, net_pay)
    VALUES (@company_id, @employee_id, @payroll_date, @base, ISNULL(@overtime, 0), 500, @net)
    SET @payroll_id = SCOPE_IDENTITY()

    END TRY
    BEGIN CATCH
        INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message)
        VALUES ('hr_management', 'sp_process_payroll', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE());
        THROW;
    END CATCH
END
GO

-- ##### POLITICAS RLS (IF NOT EXISTS + EXEC) #####
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_hr_management_payroll_records')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_hr_management_payroll_records] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [hr_management].[payroll_records]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_hr_management_shift_schedule')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_hr_management_shift_schedule] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [hr_management].[shift_schedule]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
