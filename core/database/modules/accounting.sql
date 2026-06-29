/* ============================================================================
   MODULO: accounting  —  archivo canonico (enjambre mitocondrial: 1 .sql por modulo)
   Generado FIELMENTE desde [PaverBD_STAGING] (la BD es la fuente de verdad) via SMO + RLS.
   Idempotente: tablas/vistas/funcs/triggers IF NOT EXISTS; procs CREATE OR ALTER;
   RLS IF NOT EXISTS + EXEC. APLICAR: sqlcmd -S localhost -E -d [PaverBD_STAGING] -I -f 65001 -b -i <archivo>
   Tras re-aplicar: re-baselinear dome_sentry de los procs cambiados.
   Inventario: 3 tablas, 0 vistas, 0 funcs, 0 procs, 2 RLS.
   Dependencias cruzadas (otros modulos) NO se crean aqui. Histórico = migration_history.
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO
-- ##### TABLAS (3) — IF NOT EXISTS + DRI/indices/triggers #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[accounting].[asiento]') AND type in (N'U'))
BEGIN
CREATE TABLE [accounting].[asiento](
	[id] [uniqueidentifier] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[numero_asiento] [int] IDENTITY(1000,1) NOT NULL,
	[fecha_asiento] [date] NOT NULL,
	[concepto] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[estado] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[total_debe] [decimal](18, 2) NOT NULL,
	[total_haber] [decimal](18, 2) NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[accounting].[asiento]') AND name = N'idx_accounting_asiento_company_date')
CREATE NONCLUSTERED INDEX [idx_accounting_asiento_company_date] ON [accounting].[asiento]
(
	[company_id] ASC,
	[fecha_asiento] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[accounting].[asiento]') AND name = N'idx_FK_asiento_company')
CREATE NONCLUSTERED INDEX [idx_FK_asiento_company] ON [accounting].[asiento]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[accounting].[DF__asiento__id__0630487E]') AND type = 'D')
BEGIN
ALTER TABLE [accounting].[asiento] ADD  DEFAULT (newid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[accounting].[DF__asiento__estado__07246CB7]') AND type = 'D')
BEGIN
ALTER TABLE [accounting].[asiento] ADD  DEFAULT ('BORRADOR') FOR [estado]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[accounting].[DF__asiento__created__3E605E5F]') AND type = 'D')
BEGIN
ALTER TABLE [accounting].[asiento] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[accounting].[DF__asiento__modifie__3F548298]') AND type = 'D')
BEGIN
ALTER TABLE [accounting].[asiento] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[accounting].[DF_asiento_total_debe]') AND type = 'D')
BEGIN
ALTER TABLE [accounting].[asiento] ADD  CONSTRAINT [DF_asiento_total_debe]  DEFAULT ((0)) FOR [total_debe]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[accounting].[DF_asiento_total_haber]') AND type = 'D')
BEGIN
ALTER TABLE [accounting].[asiento] ADD  CONSTRAINT [DF_asiento_total_haber]  DEFAULT ((0)) FOR [total_haber]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[accounting].[fk_asiento_company]') AND parent_object_id = OBJECT_ID(N'[accounting].[asiento]'))
ALTER TABLE [accounting].[asiento]  WITH CHECK ADD  CONSTRAINT [fk_asiento_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[accounting].[fk_asiento_company]') AND parent_object_id = OBJECT_ID(N'[accounting].[asiento]'))
ALTER TABLE [accounting].[asiento] CHECK CONSTRAINT [fk_asiento_company]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[accounting].[tr_asiento_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_asiento_audit] ON [accounting].[asiento]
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
        VALUES (''asiento'', ''accounting'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [accounting].[asiento] ENABLE TRIGGER [tr_asiento_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[accounting].[TR_asiento_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [accounting].[TR_asiento_modified_at] ON [accounting].[asiento] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [accounting].[asiento] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [accounting].[asiento] ENABLE TRIGGER [TR_asiento_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[accounting].[trg_audit_accounting_asiento]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_accounting_asiento] ON [accounting].[asiento]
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
                ''accounting.asiento'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [accounting].[asiento] ENABLE TRIGGER [trg_audit_accounting_asiento]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[accounting].[linea_asiento]') AND type in (N'U'))
BEGIN
CREATE TABLE [accounting].[linea_asiento](
	[id] [uniqueidentifier] NOT NULL,
	[asiento_id] [uniqueidentifier] NOT NULL,
	[plan_cuentas_id] [uniqueidentifier] NOT NULL,
	[numero_linea] [int] NOT NULL,
	[debe] [decimal](18, 2) NULL,
	[haber] [decimal](18, 2) NULL,
	[concepto] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
 CONSTRAINT [PK_linea_asiento] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[accounting].[DF__linea_asient__id__5F98CBA6]') AND type = 'D')
BEGIN
ALTER TABLE [accounting].[linea_asiento] ADD  DEFAULT (newid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[accounting].[DF_linea_asiento_created]') AND type = 'D')
BEGIN
ALTER TABLE [accounting].[linea_asiento] ADD  CONSTRAINT [DF_linea_asiento_created]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[accounting].[plan_cuentas]') AND type in (N'U'))
BEGIN
CREATE TABLE [accounting].[plan_cuentas](
	[id] [uniqueidentifier] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[codigo_cuenta] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[descripcion] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[tipo_cuenta] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[grupo_cuenta] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[codigo_cuenta] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[accounting].[plan_cuentas]') AND name = N'idx_accounting_plan_cuentas_company')
CREATE NONCLUSTERED INDEX [idx_accounting_plan_cuentas_company] ON [accounting].[plan_cuentas]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[accounting].[DF__plan_cuentas__id__016B9361]') AND type = 'D')
BEGIN
ALTER TABLE [accounting].[plan_cuentas] ADD  DEFAULT (newid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[accounting].[DF__plan_cuen__creat__76059904]') AND type = 'D')
BEGIN
ALTER TABLE [accounting].[plan_cuentas] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[accounting].[DF__plan_cuen__modif__76F9BD3D]') AND type = 'D')
BEGIN
ALTER TABLE [accounting].[plan_cuentas] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[accounting].[DF_plan_cuentas_active]') AND type = 'D')
BEGIN
ALTER TABLE [accounting].[plan_cuentas] ADD  CONSTRAINT [DF_plan_cuentas_active]  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[accounting].[fk_pc_company]') AND parent_object_id = OBJECT_ID(N'[accounting].[plan_cuentas]'))
ALTER TABLE [accounting].[plan_cuentas]  WITH CHECK ADD  CONSTRAINT [fk_pc_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[accounting].[fk_pc_company]') AND parent_object_id = OBJECT_ID(N'[accounting].[plan_cuentas]'))
ALTER TABLE [accounting].[plan_cuentas] CHECK CONSTRAINT [fk_pc_company]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[accounting].[tr_plan_cuentas_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_plan_cuentas_audit] ON [accounting].[plan_cuentas]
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
        VALUES (''plan_cuentas'', ''accounting'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [accounting].[plan_cuentas] ENABLE TRIGGER [tr_plan_cuentas_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[accounting].[TR_plan_cuentas_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [accounting].[TR_plan_cuentas_modified_at] ON [accounting].[plan_cuentas] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [accounting].[plan_cuentas] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [accounting].[plan_cuentas] ENABLE TRIGGER [TR_plan_cuentas_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[accounting].[trg_audit_accounting_plan_cuentas]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_accounting_plan_cuentas] ON [accounting].[plan_cuentas]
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
                ''accounting.plan_cuentas'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [accounting].[plan_cuentas] ENABLE TRIGGER [trg_audit_accounting_plan_cuentas]
GO

-- ##### VISTAS (0) — IF NOT EXISTS #####
GO

-- ##### FUNCIONES (0) — IF NOT EXISTS #####
GO

-- ##### PROCEDIMIENTOS (0) — CREATE OR ALTER #####
GO

-- ##### POLITICAS RLS (IF NOT EXISTS + EXEC) #####
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_accounting_asiento')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_accounting_asiento] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [accounting].[asiento]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_accounting_plan_cuentas')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_accounting_plan_cuentas] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [accounting].[plan_cuentas]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
