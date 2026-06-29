/* ============================================================================
   MODULO: materials  —  archivo canonico (enjambre mitocondrial: 1 .sql por modulo)
   Generado FIELMENTE desde [PaverBD_STAGING] (la BD es la fuente de verdad) via SMO + RLS.
   Idempotente: tablas/vistas/funcs/triggers IF NOT EXISTS; procs CREATE OR ALTER;
   RLS IF NOT EXISTS + EXEC. APLICAR: sqlcmd -S localhost -E -d [PaverBD_STAGING] -I -f 65001 -b -i <archivo>
   Tras re-aplicar: re-baselinear dome_sentry de los procs cambiados.
   Inventario: 2 tablas, 1 vistas, 0 funcs, 0 procs, 1 RLS.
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
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[materials].[material_lot_consumption]') AND type in (N'U'))
BEGIN
CREATE TABLE [materials].[material_lot_consumption](
	[id] [uniqueidentifier] NOT NULL,
	[material_lot_id] [uniqueidentifier] NOT NULL,
	[consumed_in_entity_type] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[consumed_in_entity_id] [uniqueidentifier] NOT NULL,
	[quantity_consumed] [int] NOT NULL,
	[consumed_at] [datetime2](7) NOT NULL,
	[consumed_by] [uniqueidentifier] NULL,
	[operation_phase] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[reverted] [bit] NOT NULL,
	[revert_reason] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [PK_material_lot_consumption] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[materials].[material_lot_consumption]') AND name = N'IX_material_lot_consumption_consumed_by_fk')
CREATE NONCLUSTERED INDEX [IX_material_lot_consumption_consumed_by_fk] ON [materials].[material_lot_consumption]
(
	[consumed_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[materials].[material_lot_consumption]') AND name = N'IX_mlc_entity_type_id')
CREATE NONCLUSTERED INDEX [IX_mlc_entity_type_id] ON [materials].[material_lot_consumption]
(
	[consumed_in_entity_type] ASC,
	[consumed_in_entity_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[materials].[material_lot_consumption]') AND name = N'IX_mlc_material_lot_id')
CREATE NONCLUSTERED INDEX [IX_mlc_material_lot_id] ON [materials].[material_lot_consumption]
(
	[material_lot_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[materials].[DF__material_lot__id__15094311]') AND type = 'D')
BEGIN
ALTER TABLE [materials].[material_lot_consumption] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[materials].[DF_mlc_consumed_at]') AND type = 'D')
BEGIN
ALTER TABLE [materials].[material_lot_consumption] ADD  CONSTRAINT [DF_mlc_consumed_at]  DEFAULT (sysutcdatetime()) FOR [consumed_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[materials].[DF_mlc_reverted]') AND type = 'D')
BEGIN
ALTER TABLE [materials].[material_lot_consumption] ADD  CONSTRAINT [DF_mlc_reverted]  DEFAULT ((0)) FOR [reverted]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[materials].[FK_mlc_consumed_by]') AND parent_object_id = OBJECT_ID(N'[materials].[material_lot_consumption]'))
ALTER TABLE [materials].[material_lot_consumption]  WITH CHECK ADD  CONSTRAINT [FK_mlc_consumed_by] FOREIGN KEY([consumed_by])
REFERENCES [box00_adn].[staff] ([id])
ON DELETE SET NULL
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[materials].[FK_mlc_consumed_by]') AND parent_object_id = OBJECT_ID(N'[materials].[material_lot_consumption]'))
ALTER TABLE [materials].[material_lot_consumption] CHECK CONSTRAINT [FK_mlc_consumed_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[materials].[FK_mlc_material_lot]') AND parent_object_id = OBJECT_ID(N'[materials].[material_lot_consumption]'))
ALTER TABLE [materials].[material_lot_consumption]  WITH CHECK ADD  CONSTRAINT [FK_mlc_material_lot] FOREIGN KEY([material_lot_id])
REFERENCES [materials].[material_lots] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[materials].[FK_mlc_material_lot]') AND parent_object_id = OBJECT_ID(N'[materials].[material_lot_consumption]'))
ALTER TABLE [materials].[material_lot_consumption] CHECK CONSTRAINT [FK_mlc_material_lot]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[materials].[CK_material_lot_consumption_quantity_consumed_nonneg]') AND parent_object_id = OBJECT_ID(N'[materials].[material_lot_consumption]'))
ALTER TABLE [materials].[material_lot_consumption]  WITH CHECK ADD  CONSTRAINT [CK_material_lot_consumption_quantity_consumed_nonneg] CHECK  (([quantity_consumed] IS NULL OR [quantity_consumed]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[materials].[CK_material_lot_consumption_quantity_consumed_nonneg]') AND parent_object_id = OBJECT_ID(N'[materials].[material_lot_consumption]'))
ALTER TABLE [materials].[material_lot_consumption] CHECK CONSTRAINT [CK_material_lot_consumption_quantity_consumed_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[materials].[CK_mlc_entity_type]') AND parent_object_id = OBJECT_ID(N'[materials].[material_lot_consumption]'))
ALTER TABLE [materials].[material_lot_consumption]  WITH CHECK ADD  CONSTRAINT [CK_mlc_entity_type] CHECK  (([consumed_in_entity_type]='die_component' OR [consumed_in_entity_type]='work_order' OR [consumed_in_entity_type]='manufacturing_order' OR [consumed_in_entity_type]='production_order'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[materials].[CK_mlc_entity_type]') AND parent_object_id = OBJECT_ID(N'[materials].[material_lot_consumption]'))
ALTER TABLE [materials].[material_lot_consumption] CHECK CONSTRAINT [CK_mlc_entity_type]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[materials].[CK_mlc_qty_consumed]') AND parent_object_id = OBJECT_ID(N'[materials].[material_lot_consumption]'))
ALTER TABLE [materials].[material_lot_consumption]  WITH CHECK ADD  CONSTRAINT [CK_mlc_qty_consumed] CHECK  (([quantity_consumed]>(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[materials].[CK_mlc_qty_consumed]') AND parent_object_id = OBJECT_ID(N'[materials].[material_lot_consumption]'))
ALTER TABLE [materials].[material_lot_consumption] CHECK CONSTRAINT [CK_mlc_qty_consumed]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[materials].[trg_mlc_descuenta_stock]'))
EXEC dbo.sp_executesql @statement = N'
CREATE TRIGGER [materials].[trg_mlc_descuenta_stock]
ON [materials].[material_lot_consumption]
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    -- UPDLOCK + HOLDLOCK: serializa consumos concurrentes sobre el mismo lote.
    -- Sin esto, dos transacciones concurrentes podrian verificar el mismo saldo
    -- positivo y ambas pasar, generando stock negativo.
    IF EXISTS (
        SELECT 1
        FROM inserted AS i
        INNER JOIN materials.material_lots AS ml WITH (UPDLOCK, HOLDLOCK)
            ON ml.id = i.material_lot_id
        WHERE i.reverted = 0
          AND (ml.quantity_remaining - i.quantity_consumed) < 0
    )
    BEGIN
        -- FIX: RAISERROR en una sola linea, sin concatenacion ''+'' multi-linea
        RAISERROR(N''Stock insuficiente en el lote de material: quantity_remaining quedaria negativo. Verifique la cantidad disponible antes de registrar el consumo.'', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END

    -- Descontar quantity_consumed de quantity_remaining.
    -- Si el stock llega a 0 y el lote estaba aprobado, marcarlo como ''consumed''.
    UPDATE ml
    SET
        ml.quantity_remaining = ml.quantity_remaining - i.quantity_consumed,
        ml.updated_at         = SYSUTCDATETIME(),
        ml.status             = CASE
                                    WHEN (ml.quantity_remaining - i.quantity_consumed) = 0
                                         AND ml.status = ''approved''
                                    THEN ''consumed''
                                    ELSE ml.status
                                END
    FROM materials.material_lots AS ml
    INNER JOIN inserted AS i ON ml.id = i.material_lot_id
    WHERE i.reverted = 0;

    -- Auditoria del consumo en maintenance.audit_ledger
    INSERT INTO maintenance.audit_ledger
        (table_name, record_id, action, new_values, performed_by, performed_at,
         company_id, is_active, created_at, modified_at)
    SELECT
        ''materials.material_lots'',
        i.material_lot_id,
        ''STOCK_CONSUMED'',
        CONCAT(
            ''{"quantity_consumed":'', CAST(i.quantity_consumed AS NVARCHAR(10)),
            '',"entity_type":"'', i.consumed_in_entity_type,
            ''","entity_id":"'', CAST(i.consumed_in_entity_id AS NVARCHAR(36)), ''"}''
        ),
        ISNULL(TRY_CAST(SESSION_CONTEXT(N''user_id'') AS UNIQUEIDENTIFIER),
               ''00000000-0000-0000-0000-000000000000''),
        SYSUTCDATETIME(),
        ml.company_id,
        1,
        SYSUTCDATETIME(),
        SYSUTCDATETIME()
    FROM inserted AS i
    INNER JOIN materials.material_lots AS ml ON ml.id = i.material_lot_id
    WHERE i.reverted = 0;
END;
' 
GO
ALTER TABLE [materials].[material_lot_consumption] ENABLE TRIGGER [trg_mlc_descuenta_stock]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[materials].[material_lots]') AND type in (N'U'))
BEGIN
CREATE TABLE [materials].[material_lots](
	[id] [uniqueidentifier] NOT NULL,
	[lot_code] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[internal_lot_code] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[material_type] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[material_grade] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[supplier_id] [uniqueidentifier] NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[reception_date] [datetime2](7) NOT NULL,
	[reception_inspection_id] [uniqueidentifier] NULL,
	[hardness_hrc] [decimal](4, 1) NULL,
	[chemical_composition_json] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[spectrometry_test_date] [datetime2](7) NULL,
	[spectrometry_passed] [bit] NULL,
	[spectrometry_certificate_path] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[heat_treatment_certificate_path] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[dimensions_specification] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[weight_kg] [decimal](10, 3) NULL,
	[quantity_received] [int] NOT NULL,
	[quantity_remaining] [int] NOT NULL,
	[status] [nvarchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[approved_at] [datetime2](7) NULL,
	[approved_by] [uniqueidentifier] NULL,
	[blocked_reason] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[updated_at] [datetime2](7) NOT NULL,
	[updated_by] [uniqueidentifier] NULL,
 CONSTRAINT [PK_material_lots] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_material_lots_lot_code] UNIQUE NONCLUSTERED 
(
	[lot_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]
END
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[materials].[material_lots]') AND name = N'IX_material_lots_approved_by_fk')
CREATE NONCLUSTERED INDEX [IX_material_lots_approved_by_fk] ON [materials].[material_lots]
(
	[approved_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[materials].[material_lots]') AND name = N'IX_material_lots_company_id')
CREATE NONCLUSTERED INDEX [IX_material_lots_company_id] ON [materials].[material_lots]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[materials].[material_lots]') AND name = N'IX_material_lots_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_material_lots_created_by_fk] ON [materials].[material_lots]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[materials].[material_lots]') AND name = N'IX_material_lots_reception_date')
CREATE NONCLUSTERED INDEX [IX_material_lots_reception_date] ON [materials].[material_lots]
(
	[reception_date] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[materials].[material_lots]') AND name = N'IX_material_lots_reception_inspection_id_fk')
CREATE NONCLUSTERED INDEX [IX_material_lots_reception_inspection_id_fk] ON [materials].[material_lots]
(
	[reception_inspection_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[materials].[material_lots]') AND name = N'IX_material_lots_status_active')
CREATE NONCLUSTERED INDEX [IX_material_lots_status_active] ON [materials].[material_lots]
(
	[status] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[materials].[material_lots]') AND name = N'IX_material_lots_supplier_id')
CREATE NONCLUSTERED INDEX [IX_material_lots_supplier_id] ON [materials].[material_lots]
(
	[supplier_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[materials].[material_lots]') AND name = N'IX_material_lots_updated_by_fk')
CREATE NONCLUSTERED INDEX [IX_material_lots_updated_by_fk] ON [materials].[material_lots]
(
	[updated_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[materials].[material_lots]') AND name = N'UX_material_lots_internal_lot_code')
CREATE UNIQUE NONCLUSTERED INDEX [UX_material_lots_internal_lot_code] ON [materials].[material_lots]
(
	[internal_lot_code] ASC
)
WHERE ([internal_lot_code] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[materials].[DF__material_lot__id__03DEB70F]') AND type = 'D')
BEGIN
ALTER TABLE [materials].[material_lots] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[materials].[DF_material_lots_reception_date]') AND type = 'D')
BEGIN
ALTER TABLE [materials].[material_lots] ADD  CONSTRAINT [DF_material_lots_reception_date]  DEFAULT (sysutcdatetime()) FOR [reception_date]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[materials].[DF_material_lots_status]') AND type = 'D')
BEGIN
ALTER TABLE [materials].[material_lots] ADD  CONSTRAINT [DF_material_lots_status]  DEFAULT ('pending_inspection') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[materials].[DF_material_lots_is_active]') AND type = 'D')
BEGIN
ALTER TABLE [materials].[material_lots] ADD  CONSTRAINT [DF_material_lots_is_active]  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[materials].[DF_material_lots_created_at]') AND type = 'D')
BEGIN
ALTER TABLE [materials].[material_lots] ADD  CONSTRAINT [DF_material_lots_created_at]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[materials].[DF_material_lots_updated_at]') AND type = 'D')
BEGIN
ALTER TABLE [materials].[material_lots] ADD  CONSTRAINT [DF_material_lots_updated_at]  DEFAULT (sysutcdatetime()) FOR [updated_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[materials].[FK_material_lots_approved_by]') AND parent_object_id = OBJECT_ID(N'[materials].[material_lots]'))
ALTER TABLE [materials].[material_lots]  WITH CHECK ADD  CONSTRAINT [FK_material_lots_approved_by] FOREIGN KEY([approved_by])
REFERENCES [box00_adn].[staff] ([id])
ON DELETE SET NULL
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[materials].[FK_material_lots_approved_by]') AND parent_object_id = OBJECT_ID(N'[materials].[material_lots]'))
ALTER TABLE [materials].[material_lots] CHECK CONSTRAINT [FK_material_lots_approved_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[materials].[FK_material_lots_company]') AND parent_object_id = OBJECT_ID(N'[materials].[material_lots]'))
ALTER TABLE [materials].[material_lots]  WITH CHECK ADD  CONSTRAINT [FK_material_lots_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[materials].[FK_material_lots_company]') AND parent_object_id = OBJECT_ID(N'[materials].[material_lots]'))
ALTER TABLE [materials].[material_lots] CHECK CONSTRAINT [FK_material_lots_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[materials].[FK_material_lots_created_by]') AND parent_object_id = OBJECT_ID(N'[materials].[material_lots]'))
ALTER TABLE [materials].[material_lots]  WITH CHECK ADD  CONSTRAINT [FK_material_lots_created_by] FOREIGN KEY([created_by])
REFERENCES [dome_iam].[users] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[materials].[FK_material_lots_created_by]') AND parent_object_id = OBJECT_ID(N'[materials].[material_lots]'))
ALTER TABLE [materials].[material_lots] CHECK CONSTRAINT [FK_material_lots_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[materials].[FK_material_lots_inspection]') AND parent_object_id = OBJECT_ID(N'[materials].[material_lots]'))
ALTER TABLE [materials].[material_lots]  WITH CHECK ADD  CONSTRAINT [FK_material_lots_inspection] FOREIGN KEY([reception_inspection_id])
REFERENCES [quality].[incoming_inspections] ([id])
ON DELETE SET NULL
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[materials].[FK_material_lots_inspection]') AND parent_object_id = OBJECT_ID(N'[materials].[material_lots]'))
ALTER TABLE [materials].[material_lots] CHECK CONSTRAINT [FK_material_lots_inspection]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[materials].[FK_material_lots_supplier]') AND parent_object_id = OBJECT_ID(N'[materials].[material_lots]'))
ALTER TABLE [materials].[material_lots]  WITH CHECK ADD  CONSTRAINT [FK_material_lots_supplier] FOREIGN KEY([supplier_id])
REFERENCES [master].[suppliers] ([id])
ON DELETE SET NULL
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[materials].[FK_material_lots_supplier]') AND parent_object_id = OBJECT_ID(N'[materials].[material_lots]'))
ALTER TABLE [materials].[material_lots] CHECK CONSTRAINT [FK_material_lots_supplier]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[materials].[FK_material_lots_updated_by]') AND parent_object_id = OBJECT_ID(N'[materials].[material_lots]'))
ALTER TABLE [materials].[material_lots]  WITH CHECK ADD  CONSTRAINT [FK_material_lots_updated_by] FOREIGN KEY([updated_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[materials].[FK_material_lots_updated_by]') AND parent_object_id = OBJECT_ID(N'[materials].[material_lots]'))
ALTER TABLE [materials].[material_lots] CHECK CONSTRAINT [FK_material_lots_updated_by]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[materials].[CK_material_lots_hrc]') AND parent_object_id = OBJECT_ID(N'[materials].[material_lots]'))
ALTER TABLE [materials].[material_lots]  WITH CHECK ADD  CONSTRAINT [CK_material_lots_hrc] CHECK  (([hardness_hrc] IS NULL OR [hardness_hrc]>=(0) AND [hardness_hrc]<=(80)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[materials].[CK_material_lots_hrc]') AND parent_object_id = OBJECT_ID(N'[materials].[material_lots]'))
ALTER TABLE [materials].[material_lots] CHECK CONSTRAINT [CK_material_lots_hrc]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[materials].[CK_material_lots_json]') AND parent_object_id = OBJECT_ID(N'[materials].[material_lots]'))
ALTER TABLE [materials].[material_lots]  WITH CHECK ADD  CONSTRAINT [CK_material_lots_json] CHECK  (([chemical_composition_json] IS NULL OR isjson([chemical_composition_json])=(1)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[materials].[CK_material_lots_json]') AND parent_object_id = OBJECT_ID(N'[materials].[material_lots]'))
ALTER TABLE [materials].[material_lots] CHECK CONSTRAINT [CK_material_lots_json]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[materials].[CK_material_lots_qty_received]') AND parent_object_id = OBJECT_ID(N'[materials].[material_lots]'))
ALTER TABLE [materials].[material_lots]  WITH CHECK ADD  CONSTRAINT [CK_material_lots_qty_received] CHECK  (([quantity_received]>(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[materials].[CK_material_lots_qty_received]') AND parent_object_id = OBJECT_ID(N'[materials].[material_lots]'))
ALTER TABLE [materials].[material_lots] CHECK CONSTRAINT [CK_material_lots_qty_received]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[materials].[CK_material_lots_qty_remaining]') AND parent_object_id = OBJECT_ID(N'[materials].[material_lots]'))
ALTER TABLE [materials].[material_lots]  WITH CHECK ADD  CONSTRAINT [CK_material_lots_qty_remaining] CHECK  (([quantity_remaining]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[materials].[CK_material_lots_qty_remaining]') AND parent_object_id = OBJECT_ID(N'[materials].[material_lots]'))
ALTER TABLE [materials].[material_lots] CHECK CONSTRAINT [CK_material_lots_qty_remaining]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[materials].[CK_material_lots_quantity_received_nonneg]') AND parent_object_id = OBJECT_ID(N'[materials].[material_lots]'))
ALTER TABLE [materials].[material_lots]  WITH CHECK ADD  CONSTRAINT [CK_material_lots_quantity_received_nonneg] CHECK  (([quantity_received] IS NULL OR [quantity_received]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[materials].[CK_material_lots_quantity_received_nonneg]') AND parent_object_id = OBJECT_ID(N'[materials].[material_lots]'))
ALTER TABLE [materials].[material_lots] CHECK CONSTRAINT [CK_material_lots_quantity_received_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[materials].[CK_material_lots_status]') AND parent_object_id = OBJECT_ID(N'[materials].[material_lots]'))
ALTER TABLE [materials].[material_lots]  WITH CHECK ADD  CONSTRAINT [CK_material_lots_status] CHECK  (([status]='blocked' OR [status]='consumed' OR [status]='rejected' OR [status]='quarantined' OR [status]='approved' OR [status]='pending_inspection'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[materials].[CK_material_lots_status]') AND parent_object_id = OBJECT_ID(N'[materials].[material_lots]'))
ALTER TABLE [materials].[material_lots] CHECK CONSTRAINT [CK_material_lots_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[materials].[CK_material_lots_type]') AND parent_object_id = OBJECT_ID(N'[materials].[material_lots]'))
ALTER TABLE [materials].[material_lots]  WITH CHECK ADD  CONSTRAINT [CK_material_lots_type] CHECK  (([material_type]='other' OR [material_type]='carbide' OR [material_type]='copper' OR [material_type]='aluminum' OR [material_type]='steel_structural' OR [material_type]='steel_tool'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[materials].[CK_material_lots_type]') AND parent_object_id = OBJECT_ID(N'[materials].[material_lots]'))
ALTER TABLE [materials].[material_lots] CHECK CONSTRAINT [CK_material_lots_type]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[materials].[CK_material_lots_weight_kg_nonneg]') AND parent_object_id = OBJECT_ID(N'[materials].[material_lots]'))
ALTER TABLE [materials].[material_lots]  WITH CHECK ADD  CONSTRAINT [CK_material_lots_weight_kg_nonneg] CHECK  (([weight_kg] IS NULL OR [weight_kg]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[materials].[CK_material_lots_weight_kg_nonneg]') AND parent_object_id = OBJECT_ID(N'[materials].[material_lots]'))
ALTER TABLE [materials].[material_lots] CHECK CONSTRAINT [CK_material_lots_weight_kg_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[materials].[trg_audit_materials_material_lots]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [materials].[trg_audit_materials_material_lots] ON [materials].[material_lots]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''materials.material_lots'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [materials].[material_lots] ENABLE TRIGGER [trg_audit_materials_material_lots]
GO

-- ##### VISTAS (1) — IF NOT EXISTS #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.views WHERE object_id = OBJECT_ID(N'[materials].[v_lots_traceability]'))
EXEC dbo.sp_executesql @statement = N'
CREATE VIEW materials.v_lots_traceability
AS
SELECT
    ml.id                                   AS lot_id,
    ml.lot_code                             AS colada_proveedor,
    ml.internal_lot_code                    AS codigo_interno_paver,
    ml.material_type                        AS tipo_material,
    ml.material_grade                       AS grado_material,
    ml.supplier_id,
    ml.reception_date                       AS fecha_recepcion,
    ml.reception_inspection_id              AS id_inspeccion_entrada,
    ml.hardness_hrc                         AS dureza_hrc_medida,
    ml.spectrometry_test_date               AS fecha_espectrometria,
    ml.spectrometry_passed                  AS espectrometria_aprobada,
    ml.spectrometry_certificate_path        AS ruta_cert_espectrometria,
    ml.heat_treatment_certificate_path      AS ruta_cert_tratamiento_termico,
    ml.chemical_composition_json            AS composicion_quimica_json,
    ml.dimensions_specification             AS especificacion_dimensiones,
    ml.weight_kg                            AS peso_kg,
    ml.status                               AS estado_lote,
    ml.quantity_received                    AS cantidad_recibida,
    ml.quantity_remaining                   AS cantidad_restante,
    ml.approved_at                          AS fecha_aprobacion,
    ml.blocked_reason                       AS motivo_bloqueo,
    ml.company_id,
    mlc.id                                  AS id_consumo,
    mlc.consumed_in_entity_type             AS tipo_entidad_consumidora,
    mlc.consumed_in_entity_id               AS id_entidad_consumidora,
    mlc.quantity_consumed                   AS cantidad_consumida,
    mlc.consumed_at                         AS fecha_consumo,
    mlc.operation_phase                     AS fase_operacion,
    mlc.reverted                            AS consumo_revertido,
    mlc.revert_reason                       AS motivo_reversion,
    po.id                                   AS of_produccion_id,
    po.status                               AS of_estado,
    mo.id                                   AS om_mantenimiento_id,
    mo.status                               AS om_estado
FROM materials.material_lots AS ml
LEFT JOIN materials.material_lot_consumption AS mlc
    ON mlc.material_lot_id = ml.id
LEFT JOIN production.production_orders AS po
    ON po.material_lot_id = ml.id
LEFT JOIN maintenance.manufacturing_orders AS mo
    ON mo.material_lot_id = ml.id;
' 
GO

-- ##### FUNCIONES (0) — IF NOT EXISTS #####
GO

-- ##### PROCEDIMIENTOS (0) — CREATE OR ALTER #####
GO

-- ##### POLITICAS RLS (IF NOT EXISTS + EXEC) #####
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_materials_material_lots')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_materials_material_lots] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [materials].[material_lots]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
