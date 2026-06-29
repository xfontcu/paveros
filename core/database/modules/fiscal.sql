/* ============================================================================
   MODULO: fiscal  —  archivo canonico (enjambre mitocondrial: 1 .sql por modulo)
   Generado FIELMENTE desde [PaverBD_STAGING] (la BD es la fuente de verdad) via SMO + RLS.
   Idempotente: tablas/vistas/funcs/triggers IF NOT EXISTS; procs CREATE OR ALTER;
   RLS IF NOT EXISTS + EXEC. APLICAR: sqlcmd -S localhost -E -d [PaverBD_STAGING] -I -f 65001 -b -i <archivo>
   Tras re-aplicar: re-baselinear dome_sentry de los procs cambiados.
   Inventario: 1 tablas, 0 vistas, 0 funcs, 0 procs, 1 RLS.
   Dependencias cruzadas (otros modulos) NO se crean aqui. Histórico = migration_history.
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO
-- ##### TABLAS (1) — IF NOT EXISTS + DRI/indices/triggers #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[fiscal].[modelo_303]') AND type in (N'U'))
BEGIN
CREATE TABLE [fiscal].[modelo_303](
	[id] [uniqueidentifier] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[periodo_trimestre] [int] NULL,
	[periodo_ano] [int] NOT NULL,
	[iva_repercutido] [decimal](18, 2) NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[iva_deducible] [decimal](18, 2) NULL,
	[estado_declaracion] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uk_303] UNIQUE NONCLUSTERED 
(
	[company_id] ASC,
	[periodo_trimestre] ASC,
	[periodo_ano] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[fiscal].[DF__modelo_303__id__0CDD460D]') AND type = 'D')
BEGIN
ALTER TABLE [fiscal].[modelo_303] ADD  DEFAULT (newid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[fiscal].[DF__modelo_30__iva_r__0DD16A46]') AND type = 'D')
BEGIN
ALTER TABLE [fiscal].[modelo_303] ADD  DEFAULT ((0)) FOR [iva_repercutido]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[fiscal].[DF__modelo_30__creat__544F9F7E]') AND type = 'D')
BEGIN
ALTER TABLE [fiscal].[modelo_303] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[fiscal].[DF__modelo_30__modif__5543C3B7]') AND type = 'D')
BEGIN
ALTER TABLE [fiscal].[modelo_303] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[fiscal].[DF_modelo_303_estado]') AND type = 'D')
BEGIN
ALTER TABLE [fiscal].[modelo_303] ADD  CONSTRAINT [DF_modelo_303_estado]  DEFAULT ('NO_PRESENTADA') FOR [estado_declaracion]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[fiscal].[fk_303_company]') AND parent_object_id = OBJECT_ID(N'[fiscal].[modelo_303]'))
ALTER TABLE [fiscal].[modelo_303]  WITH CHECK ADD  CONSTRAINT [fk_303_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[fiscal].[fk_303_company]') AND parent_object_id = OBJECT_ID(N'[fiscal].[modelo_303]'))
ALTER TABLE [fiscal].[modelo_303] CHECK CONSTRAINT [fk_303_company]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[fiscal].[tr_modelo_303_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_modelo_303_audit] ON [fiscal].[modelo_303]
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
        VALUES (''modelo_303'', ''fiscal'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [fiscal].[modelo_303] ENABLE TRIGGER [tr_modelo_303_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[fiscal].[TR_modelo_303_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [fiscal].[TR_modelo_303_modified_at] ON [fiscal].[modelo_303] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [fiscal].[modelo_303] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [fiscal].[modelo_303] ENABLE TRIGGER [TR_modelo_303_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[fiscal].[trg_audit_fiscal_modelo_303]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_fiscal_modelo_303] ON [fiscal].[modelo_303]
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
                    ''fiscal.modelo_303'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [fiscal].[modelo_303] ENABLE TRIGGER [trg_audit_fiscal_modelo_303]
GO

-- ##### VISTAS (0) — IF NOT EXISTS #####
GO

-- ##### FUNCIONES (0) — IF NOT EXISTS #####
GO

-- ##### PROCEDIMIENTOS (0) — CREATE OR ALTER #####
GO

-- ##### POLITICAS RLS (IF NOT EXISTS + EXEC) #####
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_fiscal_modelo_303')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_fiscal_modelo_303] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [fiscal].[modelo_303]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
