/* ============================================================================
   MODULO: safety  —  archivo canonico (enjambre mitocondrial: 1 .sql por modulo)
   Generado FIELMENTE desde [PaverBD_STAGING] (la BD es la fuente de verdad) via SMO + RLS.
   Idempotente: tablas/vistas/funcs/triggers IF NOT EXISTS; procs CREATE OR ALTER;
   RLS IF NOT EXISTS + EXEC. APLICAR: sqlcmd -S localhost -E -d [PaverBD_STAGING] -I -f 65001 -b -i <archivo>
   Tras re-aplicar: re-baselinear dome_sentry de los procs cambiados.
   Inventario: 2 tablas, 3 vistas, 0 funcs, 0 procs, 0 RLS.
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
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[safety].[epi_catalog]') AND type in (N'U'))
BEGIN
CREATE TABLE [safety].[epi_catalog](
	[id] [uniqueidentifier] NOT NULL,
	[epi_code] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[name] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[category] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[brand] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[model] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[certification] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[expiry_months] [int] NULL,
	[stock_minimum] [int] NULL,
	[stock_current] [int] NULL,
	[unit_cost_eur] [decimal](8, 2) NULL,
	[supplier_id] [uniqueidentifier] NULL,
	[is_active] [bit] NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[batch_number] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[manufacturer_ref] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[manufacture_date] [date] NULL,
	[ce_marking_number] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[en_norm] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
UNIQUE NONCLUSTERED 
(
	[epi_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[safety].[epi_catalog]') AND name = N'IX_epi_catalog_supplier_id_fk')
CREATE NONCLUSTERED INDEX [IX_epi_catalog_supplier_id_fk] ON [safety].[epi_catalog]
(
	[supplier_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[safety].[DF__epi_catalog__id__700B31DE]') AND type = 'D')
BEGIN
ALTER TABLE [safety].[epi_catalog] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[safety].[DF__epi_catal__stock__71F37A50]') AND type = 'D')
BEGIN
ALTER TABLE [safety].[epi_catalog] ADD  DEFAULT ((5)) FOR [stock_minimum]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[safety].[DF__epi_catal__stock__72E79E89]') AND type = 'D')
BEGIN
ALTER TABLE [safety].[epi_catalog] ADD  DEFAULT ((0)) FOR [stock_current]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[safety].[DF__epi_catal__is_ac__74CFE6FB]') AND type = 'D')
BEGIN
ALTER TABLE [safety].[epi_catalog] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[safety].[DF__epi_catal__creat__75C40B34]') AND type = 'D')
BEGIN
ALTER TABLE [safety].[epi_catalog] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[safety].[DF__epi_catal__modif__474AAA1B]') AND type = 'D')
BEGIN
ALTER TABLE [safety].[epi_catalog] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[safety].[FK_epi_catalog_supplier_id_to_suppliers]') AND parent_object_id = OBJECT_ID(N'[safety].[epi_catalog]'))
ALTER TABLE [safety].[epi_catalog]  WITH CHECK ADD  CONSTRAINT [FK_epi_catalog_supplier_id_to_suppliers] FOREIGN KEY([supplier_id])
REFERENCES [master].[suppliers] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[safety].[FK_epi_catalog_supplier_id_to_suppliers]') AND parent_object_id = OBJECT_ID(N'[safety].[epi_catalog]'))
ALTER TABLE [safety].[epi_catalog] CHECK CONSTRAINT [FK_epi_catalog_supplier_id_to_suppliers]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[safety].[CHK_safety_epi_catalog_unit_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[safety].[epi_catalog]'))
ALTER TABLE [safety].[epi_catalog]  WITH CHECK ADD  CONSTRAINT [CHK_safety_epi_catalog_unit_cost_eur_nn] CHECK  (([unit_cost_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[safety].[CHK_safety_epi_catalog_unit_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[safety].[epi_catalog]'))
ALTER TABLE [safety].[epi_catalog] CHECK CONSTRAINT [CHK_safety_epi_catalog_unit_cost_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[safety].[CK_epi_category]') AND parent_object_id = OBJECT_ID(N'[safety].[epi_catalog]'))
ALTER TABLE [safety].[epi_catalog]  WITH CHECK ADD  CONSTRAINT [CK_epi_category] CHECK  (([category]='caidas' OR [category]='cuerpo' OR [category]='pies' OR [category]='manos' OR [category]='respiratorio' OR [category]='oidos' OR [category]='ojos' OR [category]='cabeza'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[safety].[CK_epi_category]') AND parent_object_id = OBJECT_ID(N'[safety].[epi_catalog]'))
ALTER TABLE [safety].[epi_catalog] CHECK CONSTRAINT [CK_epi_category]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[safety].[CK_epi_stock]') AND parent_object_id = OBJECT_ID(N'[safety].[epi_catalog]'))
ALTER TABLE [safety].[epi_catalog]  WITH CHECK ADD  CONSTRAINT [CK_epi_stock] CHECK  (([stock_current]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[safety].[CK_epi_stock]') AND parent_object_id = OBJECT_ID(N'[safety].[epi_catalog]'))
ALTER TABLE [safety].[epi_catalog] CHECK CONSTRAINT [CK_epi_stock]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[safety].[tr_epi_catalog_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_epi_catalog_audit] ON [safety].[epi_catalog]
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
        VALUES (''epi_catalog'', ''safety'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [safety].[epi_catalog] ENABLE TRIGGER [tr_epi_catalog_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[safety].[TR_epi_catalog_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [safety].[TR_epi_catalog_modified_at] ON [safety].[epi_catalog] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [safety].[epi_catalog] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [safety].[epi_catalog] ENABLE TRIGGER [TR_epi_catalog_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[safety].[trg_audit_safety_epi_catalog]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_safety_epi_catalog] ON [safety].[epi_catalog]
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
                    ''safety.epi_catalog'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [safety].[epi_catalog] ENABLE TRIGGER [trg_audit_safety_epi_catalog]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[safety].[epi_deliveries]') AND type in (N'U'))
BEGIN
CREATE TABLE [safety].[epi_deliveries](
	[id] [uniqueidentifier] NOT NULL,
	[epi_id] [uniqueidentifier] NOT NULL,
	[staff_id] [uniqueidentifier] NOT NULL,
	[quantity] [int] NOT NULL,
	[delivered_at] [datetime2](7) NULL,
	[expiry_date] [date] NULL,
	[size] [varchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[delivered_by] [uniqueidentifier] NULL,
	[signature_obtained] [bit] NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[biometric_confirmed] [bit] NOT NULL,
	[photo_evidence_path] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[safety].[epi_deliveries]') AND name = N'idx_FK_epid_epi')
CREATE NONCLUSTERED INDEX [idx_FK_epid_epi] ON [safety].[epi_deliveries]
(
	[epi_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[safety].[epi_deliveries]') AND name = N'IX_epi_deliveries_staff_id_fk')
CREATE NONCLUSTERED INDEX [IX_epi_deliveries_staff_id_fk] ON [safety].[epi_deliveries]
(
	[staff_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[safety].[DF__epi_deliveri__id__78A077DF]') AND type = 'D')
BEGIN
ALTER TABLE [safety].[epi_deliveries] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[safety].[DF__epi_deliv__quant__79949C18]') AND type = 'D')
BEGIN
ALTER TABLE [safety].[epi_deliveries] ADD  DEFAULT ((1)) FOR [quantity]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[safety].[DF__epi_deliv__deliv__7B7CE48A]') AND type = 'D')
BEGIN
ALTER TABLE [safety].[epi_deliveries] ADD  DEFAULT (sysutcdatetime()) FOR [delivered_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[safety].[DF__epi_deliv__signa__7C7108C3]') AND type = 'D')
BEGIN
ALTER TABLE [safety].[epi_deliveries] ADD  DEFAULT ((0)) FOR [signature_obtained]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[safety].[DF__epi_deliv__creat__521BA79B]') AND type = 'D')
BEGIN
ALTER TABLE [safety].[epi_deliveries] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[safety].[DF__epi_deliv__modif__610A7C1E]') AND type = 'D')
BEGIN
ALTER TABLE [safety].[epi_deliveries] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[safety].[DF__epi_deliv__biome__366BCD8A]') AND type = 'D')
BEGIN
ALTER TABLE [safety].[epi_deliveries] ADD  DEFAULT ((0)) FOR [biometric_confirmed]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[safety].[FK_epi_deliveries_staff_id]') AND parent_object_id = OBJECT_ID(N'[safety].[epi_deliveries]'))
ALTER TABLE [safety].[epi_deliveries]  WITH CHECK ADD  CONSTRAINT [FK_epi_deliveries_staff_id] FOREIGN KEY([staff_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[safety].[FK_epi_deliveries_staff_id]') AND parent_object_id = OBJECT_ID(N'[safety].[epi_deliveries]'))
ALTER TABLE [safety].[epi_deliveries] CHECK CONSTRAINT [FK_epi_deliveries_staff_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[safety].[FK_epid_epi]') AND parent_object_id = OBJECT_ID(N'[safety].[epi_deliveries]'))
ALTER TABLE [safety].[epi_deliveries]  WITH CHECK ADD  CONSTRAINT [FK_epid_epi] FOREIGN KEY([epi_id])
REFERENCES [safety].[epi_catalog] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[safety].[FK_epid_epi]') AND parent_object_id = OBJECT_ID(N'[safety].[epi_deliveries]'))
ALTER TABLE [safety].[epi_deliveries] CHECK CONSTRAINT [FK_epid_epi]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[safety].[CK_epi_deliveries_quantity_nonneg]') AND parent_object_id = OBJECT_ID(N'[safety].[epi_deliveries]'))
ALTER TABLE [safety].[epi_deliveries]  WITH CHECK ADD  CONSTRAINT [CK_epi_deliveries_quantity_nonneg] CHECK  (([quantity] IS NULL OR [quantity]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[safety].[CK_epi_deliveries_quantity_nonneg]') AND parent_object_id = OBJECT_ID(N'[safety].[epi_deliveries]'))
ALTER TABLE [safety].[epi_deliveries] CHECK CONSTRAINT [CK_epi_deliveries_quantity_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[safety].[CK_epid_qty]') AND parent_object_id = OBJECT_ID(N'[safety].[epi_deliveries]'))
ALTER TABLE [safety].[epi_deliveries]  WITH CHECK ADD  CONSTRAINT [CK_epid_qty] CHECK  (([quantity]>(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[safety].[CK_epid_qty]') AND parent_object_id = OBJECT_ID(N'[safety].[epi_deliveries]'))
ALTER TABLE [safety].[epi_deliveries] CHECK CONSTRAINT [CK_epid_qty]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[safety].[tr_epi_deliveries_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [tr_epi_deliveries_audit] ON [safety].[epi_deliveries]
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
        VALUES (''epi_deliveries'', ''safety'', @operation, CURRENT_USER)
    END' 
GO
ALTER TABLE [safety].[epi_deliveries] ENABLE TRIGGER [tr_epi_deliveries_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[safety].[TR_epi_deliveries_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [safety].[TR_epi_deliveries_modified_at] ON [safety].[epi_deliveries] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [safety].[epi_deliveries] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [safety].[epi_deliveries] ENABLE TRIGGER [TR_epi_deliveries_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[safety].[trg_audit_safety_epi_deliveries]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_safety_epi_deliveries] ON [safety].[epi_deliveries]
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
                    ''safety.epi_deliveries'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [safety].[epi_deliveries] ENABLE TRIGGER [trg_audit_safety_epi_deliveries]
GO

-- ##### VISTAS (3) — IF NOT EXISTS #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[safety].[v_epi_expiry_alerts]'))
EXEC dbo.sp_executesql @statement = N'CREATE VIEW [safety].[v_epi_expiry_alerts] AS
SELECT
    d.id AS delivery_id,
    d.staff_id,
    d.epi_id,
    e.epi_code,
    e.name AS epi_name,
    e.category,
    e.batch_number,
    e.manufacturer_ref,
    e.en_norm,
    d.delivered_at,
    d.expiry_date,
    DATEDIFF(DAY, GETDATE(), d.expiry_date) AS days_to_expiry,
    CASE
        WHEN d.expiry_date IS NULL THEN ''NO_EXPIRY_SET''
        WHEN d.expiry_date < CAST(GETDATE() AS DATE) THEN ''EXPIRED''
        WHEN DATEDIFF(DAY, GETDATE(), d.expiry_date) <= 7 THEN ''EXPIRES_7D''
        WHEN DATEDIFF(DAY, GETDATE(), d.expiry_date) <= 30 THEN ''EXPIRES_30D''
        ELSE ''OK''
    END AS alert_level,
    d.created_at
FROM safety.epi_deliveries d
INNER JOIN safety.epi_catalog e ON e.id = d.epi_id AND e.is_active = 1;

' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[safety].[v_epi_staff_history]'))
EXEC dbo.sp_executesql @statement = N'
-- 4) Vista historial por trabajador
CREATE VIEW safety.v_epi_staff_history AS
SELECT
    d.staff_id,
    s.first_name + '' '' + s.last_name AS staff_name,
    e.epi_code, e.name AS epi_name, e.category,
    d.quantity, d.delivered_at, d.expiry_date, d.size,
    d.signature_obtained
FROM safety.epi_deliveries d
JOIN safety.epi_catalog e ON e.id = d.epi_id
LEFT JOIN box00_adn.staff s ON s.id = d.staff_id;
' 
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[safety].[v_epi_stock_alert]'))
EXEC dbo.sp_executesql @statement = N'
-- 3) Vista alertas de stock
CREATE VIEW safety.v_epi_stock_alert AS
SELECT
    e.id, e.epi_code, e.name, e.category, e.certification,
    e.stock_current, e.stock_minimum, e.unit_cost_eur, e.brand, e.model,
    CASE WHEN e.stock_current <= 0 THEN ''sin_stock''
         WHEN e.stock_current < e.stock_minimum THEN ''bajo_minimo''
         ELSE ''ok'' END AS stock_status,
    (SELECT MAX(d.delivered_at) FROM safety.epi_deliveries d WHERE d.epi_id = e.id) AS last_delivery,
    (SELECT COUNT(*) FROM safety.epi_deliveries d WHERE d.epi_id = e.id) AS total_deliveries
FROM safety.epi_catalog e
WHERE e.is_active = 1;
' 
GO

-- ##### FUNCIONES (0) — IF NOT EXISTS #####
GO

-- ##### PROCEDIMIENTOS (0) — CREATE OR ALTER #####
GO

-- ##### POLITICAS RLS (IF NOT EXISTS + EXEC) #####
GO
