/* ============================================================================
   MODULO: banking  —  archivo canonico (enjambre mitocondrial: 1 .sql por modulo)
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
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[banking].[cuenta_bancaria]') AND type in (N'U'))
BEGIN
CREATE TABLE [banking].[cuenta_bancaria](
	[id] [uniqueidentifier] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[numero_cuenta] [varchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[saldo_actual] [decimal](18, 2) NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[titular] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[estado] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[numero_cuenta] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[banking].[cuenta_bancaria]') AND name = N'idx_FK_bc_company')
CREATE NONCLUSTERED INDEX [idx_FK_bc_company] ON [banking].[cuenta_bancaria]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[banking].[DF__cuenta_banca__id__138A439C]') AND type = 'D')
BEGIN
ALTER TABLE [banking].[cuenta_bancaria] ADD  DEFAULT (newid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[banking].[DF__cuenta_ba__saldo__147E67D5]') AND type = 'D')
BEGIN
ALTER TABLE [banking].[cuenta_bancaria] ADD  DEFAULT ((0)) FOR [saldo_actual]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[banking].[DF__cuenta_ba__creat__70EBDE2C]') AND type = 'D')
BEGIN
ALTER TABLE [banking].[cuenta_bancaria] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[banking].[DF__cuenta_ba__modif__71E00265]') AND type = 'D')
BEGIN
ALTER TABLE [banking].[cuenta_bancaria] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[banking].[DF_cuenta_estado]') AND type = 'D')
BEGIN
ALTER TABLE [banking].[cuenta_bancaria] ADD  CONSTRAINT [DF_cuenta_estado]  DEFAULT ('ACTIVA') FOR [estado]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[banking].[fk_bc_company]') AND parent_object_id = OBJECT_ID(N'[banking].[cuenta_bancaria]'))
ALTER TABLE [banking].[cuenta_bancaria]  WITH CHECK ADD  CONSTRAINT [fk_bc_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[banking].[fk_bc_company]') AND parent_object_id = OBJECT_ID(N'[banking].[cuenta_bancaria]'))
ALTER TABLE [banking].[cuenta_bancaria] CHECK CONSTRAINT [fk_bc_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[banking].[CK_cuenta_estado]') AND parent_object_id = OBJECT_ID(N'[banking].[cuenta_bancaria]'))
ALTER TABLE [banking].[cuenta_bancaria]  WITH CHECK ADD  CONSTRAINT [CK_cuenta_estado] CHECK  (([estado]='CERRADA' OR [estado]='BLOQUEADA' OR [estado]='ACTIVA'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[banking].[CK_cuenta_estado]') AND parent_object_id = OBJECT_ID(N'[banking].[cuenta_bancaria]'))
ALTER TABLE [banking].[cuenta_bancaria] CHECK CONSTRAINT [CK_cuenta_estado]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[banking].[tr_cuenta_bancaria_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_cuenta_bancaria_audit] ON [banking].[cuenta_bancaria]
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
        VALUES (''cuenta_bancaria'', ''banking'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [banking].[cuenta_bancaria] ENABLE TRIGGER [tr_cuenta_bancaria_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[banking].[TR_cuenta_bancaria_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [banking].[TR_cuenta_bancaria_modified_at] ON [banking].[cuenta_bancaria] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [banking].[cuenta_bancaria] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [banking].[cuenta_bancaria] ENABLE TRIGGER [TR_cuenta_bancaria_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[banking].[trg_audit_banking_cuenta_bancaria]'))
EXEC dbo.sp_executesql @statement = N'
        CREATE TRIGGER [trg_audit_banking_cuenta_bancaria] ON [banking].[cuenta_bancaria]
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
                ''banking.cuenta_bancaria'',
                @Operation,
                GETUTCDATE(),
                @@ROWCOUNT,
                SYSTEM_USER;
        END
        ' 
GO
ALTER TABLE [banking].[cuenta_bancaria] ENABLE TRIGGER [trg_audit_banking_cuenta_bancaria]
GO

-- ##### VISTAS (0) — IF NOT EXISTS #####
GO

-- ##### FUNCIONES (0) — IF NOT EXISTS #####
GO

-- ##### PROCEDIMIENTOS (0) — CREATE OR ALTER #####
GO

-- ##### POLITICAS RLS (IF NOT EXISTS + EXEC) #####
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_banking_cuenta_bancaria')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_banking_cuenta_bancaria] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [banking].[cuenta_bancaria]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
