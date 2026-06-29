/* ============================================================================
   MÓDULO: RECAMBIOS DE TROQUELES  (die spare parts)  —  esquema VIVO/desplegado
   Archivo canónico del módulo (enjambre mitocondrial: 1 .sql por módulo).
   Generado FIELMENTE desde PaverBD_STAGING (la BD es la fuente de verdad) vía SMO
   + reconstrucción de políticas RLS.  Idempotente (IF NOT EXISTS / CREATE OR ALTER).
   APLICAR CON sqlcmd -I (QUOTED_IDENTIFIER ON).

   Última consolidación: 2026-06-21 (incluye el endurecimiento V788/V790–V794):
     - sp_register_sharpening (+failure_mode/+root_cause_brief), sp_generate_reorder_drafts (+created_by)
     - sharpening_records.failure_mode/root_cause_brief + ck_sh_failure_mode
     - spare_part_inventory status CHECKs (+pendiente_calidad), TR_spm_validate_status_transition (+pendiente_calidad/+en_metrologia)
     - spare_part_reorder_drafts: FK→die_components + audit triggers + RLS
     - approval_proposals.proposal_code VARCHAR(30)

   OBJETOS (esquema maintenance salvo nota): 14 tablas, 7 procs, 23 triggers, 6 RLS policies.
     Tablas: spare_part_inventory, sharpening_records, spare_part_movements,
       spare_part_reorder_drafts, approval_proposals, spare_part_attachments,
       spare_part_cost_entries, spare_part_locations, spare_part_lot_traceability,
       spare_part_minimum_stock, spare_obsolescence_reviews, stock_levels,
       stock_movements, stock_reservations.
     Procs: sp_register_sharpening, sp_generate_reorder_drafts, sp_move_spare_part,
       sp_predictive_reorder, sp_recalc_spare_costs, sp_check_spare_stock, sp_register_incident.

   DEPENDENCIAS CRUZADAS (otros módulos — deben existir; NO se crean aquí):
     - engineering.die_components, engineering.dies, engineering.spare_part_approvals (RLS).
     - master.normalized_components, master.suppliers, master.component_suppliers.
     - dbo.fn_rls_filter_by_company_guid / fn_rls_company_and_demo / fn_rls_dept_company_demo (módulo seguridad/RLS).
     - IA que ACOMPAÑA recambios (módulo IA, NO aquí): ai.sp_mark_embedding_done, ai.embedding_queue,
       ai.system_prompts 'recambios_troqueles_asistente', embedding_worker (Ollama :11435 nomic 768d).
     - dome_audit.audit_log / dbo.audit_ledger (auditoría); dome_sentry (registro tamper).

   RELACIÓN CON core/database/modules/spare_parts.sql:
     Ese archivo es un DISEÑO-OBJETIVO del Director (2026-06-13, tablas spare_parts/spare_inventory/
     spare_movements/spare_subcontract) que NO está desplegado (sus tablas no existen). Es el "to-be"
     más normalizado al que migrar POST-IATF, por fases. ESTE archivo es el "as-is" vivo y veraz.

   Histórico de cambios = migraciones numeradas en migration_history (V788, V790–V794). Este archivo
   es el ESTADO CANÓNICO consolidado para mantenimiento/actualizaciones del módulo.
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO
-- ##### TABLAS (idempotente IF NOT EXISTS, con indices/FK/constraints/triggers) #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]') AND type in (N'U'))
BEGIN
CREATE TABLE [maintenance].[spare_part_inventory](
	[id] [uniqueidentifier] NOT NULL,
	[spare_code] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[component_def_id] [uniqueidentifier] NOT NULL,
	[die_id] [uniqueidentifier] NULL,
	[position_in_die] [varchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[component_category] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[part_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[material_spec] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[hardness_spec] [varchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[weight_kg] [decimal](8, 3) NULL,
	[max_strokes] [bigint] NULL,
	[max_strokes_before_sharpening] [bigint] NULL,
	[max_sharpenings] [int] NULL,
	[current_strokes] [bigint] NULL,
	[strokes_since_sharpening] [bigint] NULL,
	[sharpening_count] [int] NULL,
	[status] [varchar](25) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[location_id] [uniqueidentifier] NULL,
	[mounted_die_id] [uniqueidentifier] NULL,
	[mounted_machine_id] [uniqueidentifier] NULL,
	[current_wo_id] [uniqueidentifier] NULL,
	[current_subcontract_id] [uniqueidentifier] NULL,
	[fabrication_cost_eur] [decimal](10, 2) NULL,
	[purchase_cost_eur] [decimal](10, 2) NULL,
	[total_sharpening_cost_eur] [decimal](10, 2) NULL,
	[replacement_value_eur] [decimal](10, 2) NULL,
	[fabricated_at] [datetime2](7) NULL,
	[last_sharpened_at] [datetime2](7) NULL,
	[last_mounted_at] [datetime2](7) NULL,
	[scrapped_at] [datetime2](7) NULL,
	[scrap_reason] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](3) NOT NULL,
	[modified_at] [datetime2](7) NULL,
	[is_active] [bit] NULL,
	[position_code] [varchar](4) COLLATE Modern_Spanish_CI_AS NULL,
	[revision_code] [varchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[die_number_v64] [varchar](4) COLLATE Modern_Spanish_CI_AS NULL,
	[lot_number] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[hardness_hrc] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[coating] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[units_per_die] [int] NOT NULL,
	[cost_material_eur] [decimal](10, 2) NOT NULL,
	[cost_machining_eur] [decimal](10, 2) NOT NULL,
	[cost_subcontract_eur] [decimal](10, 2) NOT NULL,
	[cost_sharpenings_eur] [decimal](10, 2) NOT NULL,
	[cost_coatings_eur] [decimal](10, 2) NOT NULL,
	[grinding_offset_mm] [decimal](8, 3) NULL,
	[current_length_mm] [decimal](10, 3) NULL,
	[original_length_mm] [decimal](10, 3) NULL,
	[max_calendar_days] [int] NULL,
	[max_sharpenings_before_scrap] [int] NULL,
	[installed_date] [datetime2](7) NULL,
	[last_dimensional_report_id] [uniqueidentifier] NULL,
	[dimensional_status] [varchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[cost_downtime_eur] [decimal](10, 2) NULL,
	[amortization_pct] [decimal](5, 2) NULL,
	[replacement_value_current_eur] [decimal](10, 2) NULL,
	[manufacturer_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[manufacturer_id] [uniqueidentifier] NULL,
	[quality_certificate_id] [uniqueidentifier] NULL,
	[scrap_cause_category] [varchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[scrap_linked_8d_id] [uniqueidentifier] NULL,
	[actual_life_strokes] [bigint] NULL,
	[life_remaining_pct]  AS (case when [max_strokes]>(0) then CONVERT([decimal](5,1),(([max_strokes]-[current_strokes])*(100.0))/[max_strokes]) else (100.0) end),
	[cost_total_live_eur]  AS ((((isnull([cost_material_eur],(0))+isnull([cost_machining_eur],(0)))+isnull([cost_subcontract_eur],(0)))+isnull([cost_sharpenings_eur],(0)))+isnull([cost_coatings_eur],(0))),
	[v64_code]  AS (((((([position_code]+'-')+isnull([revision_code],'00'))+'-')+isnull([die_number_v64],'0000'))+'-')+isnull([lot_number],'00')),
	[company_id] [uniqueidentifier] NULL,
	[stroke_alert_mode] [varchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[stroke_alert_threshold_pct] [decimal](5, 2) NULL,
	[last_stroke_update_at] [datetime2](7) NULL,
	[last_stroke_update_source] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[minimum_safe_length_mm] [decimal](8, 3) NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
	[mdct_code_v64] [nvarchar](50) COLLATE Modern_Spanish_CI_AS NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_spare_part_inventory_code] UNIQUE NONCLUSTERED 
(
	[spare_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]') AND name = N'IX_spare_inventory_component')
CREATE NONCLUSTERED INDEX [IX_spare_inventory_component] ON [maintenance].[spare_part_inventory]
(
	[component_def_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]') AND name = N'IX_spare_inventory_die')
CREATE NONCLUSTERED INDEX [IX_spare_inventory_die] ON [maintenance].[spare_part_inventory]
(
	[die_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]') AND name = N'IX_spare_inventory_location')
CREATE NONCLUSTERED INDEX [IX_spare_inventory_location] ON [maintenance].[spare_part_inventory]
(
	[location_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]') AND name = N'IX_spare_inventory_status')
CREATE NONCLUSTERED INDEX [IX_spare_inventory_status] ON [maintenance].[spare_part_inventory]
(
	[status] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]') AND name = N'IX_spare_part_inv_last_dim_report_id')
CREATE NONCLUSTERED INDEX [IX_spare_part_inv_last_dim_report_id] ON [maintenance].[spare_part_inventory]
(
	[last_dimensional_report_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]') AND name = N'IX_spare_part_inv_quality_cert_id')
CREATE NONCLUSTERED INDEX [IX_spare_part_inv_quality_cert_id] ON [maintenance].[spare_part_inventory]
(
	[quality_certificate_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]') AND name = N'IX_spare_part_inventory_company_id')
CREATE NONCLUSTERED INDEX [IX_spare_part_inventory_company_id] ON [maintenance].[spare_part_inventory]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]') AND name = N'IX_spare_part_inventory_current_subcontract_id_fk')
CREATE NONCLUSTERED INDEX [IX_spare_part_inventory_current_subcontract_id_fk] ON [maintenance].[spare_part_inventory]
(
	[current_subcontract_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]') AND name = N'IX_spare_part_inventory_current_wo_id_fk')
CREATE NONCLUSTERED INDEX [IX_spare_part_inventory_current_wo_id_fk] ON [maintenance].[spare_part_inventory]
(
	[current_wo_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_part_i__id__2AD6F1F1]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_inventory] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__part___2CBF3A63]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_inventory] ADD  DEFAULT ('fabricado') FOR [part_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__sharp__2F9BA70E]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_inventory] ADD  DEFAULT ((0)) FOR [sharpening_count]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__statu__308FCB47]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_inventory] ADD  DEFAULT ('disponible') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__total__3183EF80]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_inventory] ADD  DEFAULT ((0)) FOR [total_sharpening_cost_eur]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__creat__327813B9]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_inventory] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__is_ac__336C37F2]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_inventory] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__lot_n__0A000E0B]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_inventory] ADD  DEFAULT ('00') FOR [lot_number]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__units__0AF43244]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_inventory] ADD  DEFAULT ((1)) FOR [units_per_die]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__cost___0BE8567D]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_inventory] ADD  DEFAULT ((0)) FOR [cost_material_eur]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__cost___0CDC7AB6]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_inventory] ADD  DEFAULT ((0)) FOR [cost_machining_eur]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__cost___0DD09EEF]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_inventory] ADD  DEFAULT ((0)) FOR [cost_subcontract_eur]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__cost___0EC4C328]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_inventory] ADD  DEFAULT ((0)) FOR [cost_sharpenings_eur]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__cost___0FB8E761]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_inventory] ADD  DEFAULT ((0)) FOR [cost_coatings_eur]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__cost___7A53B627]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_inventory] ADD  DEFAULT ((0)) FOR [cost_downtime_eur]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__amort__7B47DA60]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_inventory] ADD  DEFAULT ((0)) FOR [amortization_pct]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__manuf__7C3BFE99]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_inventory] ADD  DEFAULT ('internal') FOR [manufacturer_type]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__strok__63862ABF]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_inventory] ADD  DEFAULT ('manual') FOR [stroke_alert_mode]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__strok__647A4EF8]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_inventory] ADD  DEFAULT ((80.0)) FOR [stroke_alert_threshold_pct]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__is_de__1263773E]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_inventory] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_maintenance_spare_part_inventory_company]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory]  WITH CHECK ADD  CONSTRAINT [FK_maintenance_spare_part_inventory_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_maintenance_spare_part_inventory_company]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory] CHECK CONSTRAINT [FK_maintenance_spare_part_inventory_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[fk_spare_certificate]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory]  WITH CHECK ADD  CONSTRAINT [fk_spare_certificate] FOREIGN KEY([quality_certificate_id])
REFERENCES [quality].[certificates] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[fk_spare_certificate]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory] CHECK CONSTRAINT [fk_spare_certificate]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[fk_spare_dimensional_report]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory]  WITH CHECK ADD  CONSTRAINT [fk_spare_dimensional_report] FOREIGN KEY([last_dimensional_report_id])
REFERENCES [quality].[dimensional_reports] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[fk_spare_dimensional_report]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory] CHECK CONSTRAINT [fk_spare_dimensional_report]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_spare_part_inventory_component]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory]  WITH CHECK ADD  CONSTRAINT [FK_spare_part_inventory_component] FOREIGN KEY([component_def_id])
REFERENCES [engineering].[die_components] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_spare_part_inventory_component]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory] CHECK CONSTRAINT [FK_spare_part_inventory_component]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_spare_part_inventory_current_subcontract_id]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory]  WITH CHECK ADD  CONSTRAINT [FK_spare_part_inventory_current_subcontract_id] FOREIGN KEY([current_subcontract_id])
REFERENCES [procurement].[subcontract_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_spare_part_inventory_current_subcontract_id]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory] CHECK CONSTRAINT [FK_spare_part_inventory_current_subcontract_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_spare_part_inventory_current_wo_id]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory]  WITH CHECK ADD  CONSTRAINT [FK_spare_part_inventory_current_wo_id] FOREIGN KEY([current_wo_id])
REFERENCES [maintenance].[work_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_spare_part_inventory_current_wo_id]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory] CHECK CONSTRAINT [FK_spare_part_inventory_current_wo_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_spare_part_inventory_die]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory]  WITH CHECK ADD  CONSTRAINT [FK_spare_part_inventory_die] FOREIGN KEY([die_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_spare_part_inventory_die]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory] CHECK CONSTRAINT [FK_spare_part_inventory_die]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_spare_part_inventory_location]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory]  WITH CHECK ADD  CONSTRAINT [FK_spare_part_inventory_location] FOREIGN KEY([location_id])
REFERENCES [maintenance].[spare_part_locations] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_spare_part_inventory_location]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory] CHECK CONSTRAINT [FK_spare_part_inventory_location]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CHK_maintenance_spare_part_inventory_cost_coatings_eur_nn]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory]  WITH CHECK ADD  CONSTRAINT [CHK_maintenance_spare_part_inventory_cost_coatings_eur_nn] CHECK  (([cost_coatings_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CHK_maintenance_spare_part_inventory_cost_coatings_eur_nn]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory] CHECK CONSTRAINT [CHK_maintenance_spare_part_inventory_cost_coatings_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CHK_maintenance_spare_part_inventory_cost_downtime_eur_nn]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory]  WITH CHECK ADD  CONSTRAINT [CHK_maintenance_spare_part_inventory_cost_downtime_eur_nn] CHECK  (([cost_downtime_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CHK_maintenance_spare_part_inventory_cost_downtime_eur_nn]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory] CHECK CONSTRAINT [CHK_maintenance_spare_part_inventory_cost_downtime_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CHK_maintenance_spare_part_inventory_cost_machining_eur_nn]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory]  WITH CHECK ADD  CONSTRAINT [CHK_maintenance_spare_part_inventory_cost_machining_eur_nn] CHECK  (([cost_machining_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CHK_maintenance_spare_part_inventory_cost_machining_eur_nn]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory] CHECK CONSTRAINT [CHK_maintenance_spare_part_inventory_cost_machining_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CHK_maintenance_spare_part_inventory_cost_material_eur_nn]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory]  WITH CHECK ADD  CONSTRAINT [CHK_maintenance_spare_part_inventory_cost_material_eur_nn] CHECK  (([cost_material_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CHK_maintenance_spare_part_inventory_cost_material_eur_nn]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory] CHECK CONSTRAINT [CHK_maintenance_spare_part_inventory_cost_material_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CHK_maintenance_spare_part_inventory_cost_sharpenings_eur_nn]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory]  WITH CHECK ADD  CONSTRAINT [CHK_maintenance_spare_part_inventory_cost_sharpenings_eur_nn] CHECK  (([cost_sharpenings_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CHK_maintenance_spare_part_inventory_cost_sharpenings_eur_nn]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory] CHECK CONSTRAINT [CHK_maintenance_spare_part_inventory_cost_sharpenings_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CHK_maintenance_spare_part_inventory_cost_subcontract_eur_nn]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory]  WITH CHECK ADD  CONSTRAINT [CHK_maintenance_spare_part_inventory_cost_subcontract_eur_nn] CHECK  (([cost_subcontract_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CHK_maintenance_spare_part_inventory_cost_subcontract_eur_nn]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory] CHECK CONSTRAINT [CHK_maintenance_spare_part_inventory_cost_subcontract_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CHK_maintenance_spare_part_inventory_fabrication_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory]  WITH CHECK ADD  CONSTRAINT [CHK_maintenance_spare_part_inventory_fabrication_cost_eur_nn] CHECK  (([fabrication_cost_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CHK_maintenance_spare_part_inventory_fabrication_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory] CHECK CONSTRAINT [CHK_maintenance_spare_part_inventory_fabrication_cost_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CHK_maintenance_spare_part_inventory_purchase_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory]  WITH CHECK ADD  CONSTRAINT [CHK_maintenance_spare_part_inventory_purchase_cost_eur_nn] CHECK  (([purchase_cost_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CHK_maintenance_spare_part_inventory_purchase_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory] CHECK CONSTRAINT [CHK_maintenance_spare_part_inventory_purchase_cost_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CHK_maintenance_spare_part_inventory_total_sharpening_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory]  WITH CHECK ADD  CONSTRAINT [CHK_maintenance_spare_part_inventory_total_sharpening_cost_eur_nn] CHECK  (([total_sharpening_cost_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CHK_maintenance_spare_part_inventory_total_sharpening_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory] CHECK CONSTRAINT [CHK_maintenance_spare_part_inventory_total_sharpening_cost_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_part_inventory_actual_life_strokes_nonneg]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory]  WITH CHECK ADD  CONSTRAINT [CK_spare_part_inventory_actual_life_strokes_nonneg] CHECK  (([actual_life_strokes] IS NULL OR [actual_life_strokes]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_part_inventory_actual_life_strokes_nonneg]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory] CHECK CONSTRAINT [CK_spare_part_inventory_actual_life_strokes_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_part_inventory_amortization_pct_pct]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory]  WITH CHECK ADD  CONSTRAINT [CK_spare_part_inventory_amortization_pct_pct] CHECK  (([amortization_pct] IS NULL OR [amortization_pct]>=(0) AND [amortization_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_part_inventory_amortization_pct_pct]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory] CHECK CONSTRAINT [CK_spare_part_inventory_amortization_pct_pct]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_part_inventory_current_length_mm_nonneg]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory]  WITH CHECK ADD  CONSTRAINT [CK_spare_part_inventory_current_length_mm_nonneg] CHECK  (([current_length_mm] IS NULL OR [current_length_mm]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_part_inventory_current_length_mm_nonneg]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory] CHECK CONSTRAINT [CK_spare_part_inventory_current_length_mm_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_part_inventory_current_strokes_nonneg]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory]  WITH CHECK ADD  CONSTRAINT [CK_spare_part_inventory_current_strokes_nonneg] CHECK  (([current_strokes] IS NULL OR [current_strokes]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_part_inventory_current_strokes_nonneg]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory] CHECK CONSTRAINT [CK_spare_part_inventory_current_strokes_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_part_inventory_max_calendar_days_nonneg]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory]  WITH CHECK ADD  CONSTRAINT [CK_spare_part_inventory_max_calendar_days_nonneg] CHECK  (([max_calendar_days] IS NULL OR [max_calendar_days]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_part_inventory_max_calendar_days_nonneg]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory] CHECK CONSTRAINT [CK_spare_part_inventory_max_calendar_days_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_part_inventory_max_strokes_nonneg]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory]  WITH CHECK ADD  CONSTRAINT [CK_spare_part_inventory_max_strokes_nonneg] CHECK  (([max_strokes] IS NULL OR [max_strokes]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_part_inventory_max_strokes_nonneg]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory] CHECK CONSTRAINT [CK_spare_part_inventory_max_strokes_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_part_inventory_minimum_safe_length_mm_nonneg]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory]  WITH CHECK ADD  CONSTRAINT [CK_spare_part_inventory_minimum_safe_length_mm_nonneg] CHECK  (([minimum_safe_length_mm] IS NULL OR [minimum_safe_length_mm]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_part_inventory_minimum_safe_length_mm_nonneg]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory] CHECK CONSTRAINT [CK_spare_part_inventory_minimum_safe_length_mm_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_part_inventory_original_length_mm_nonneg]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory]  WITH CHECK ADD  CONSTRAINT [CK_spare_part_inventory_original_length_mm_nonneg] CHECK  (([original_length_mm] IS NULL OR [original_length_mm]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_part_inventory_original_length_mm_nonneg]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory] CHECK CONSTRAINT [CK_spare_part_inventory_original_length_mm_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_part_inventory_part_type]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory]  WITH CHECK ADD  CONSTRAINT [CK_spare_part_inventory_part_type] CHECK  (([part_type]='comprado' OR [part_type]='fabricado'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_part_inventory_part_type]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory] CHECK CONSTRAINT [CK_spare_part_inventory_part_type]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_part_inventory_replacement_value_current_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory]  WITH CHECK ADD  CONSTRAINT [CK_spare_part_inventory_replacement_value_current_eur_nonneg] CHECK  (([replacement_value_current_eur] IS NULL OR [replacement_value_current_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_part_inventory_replacement_value_current_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory] CHECK CONSTRAINT [CK_spare_part_inventory_replacement_value_current_eur_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_part_inventory_replacement_value_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory]  WITH CHECK ADD  CONSTRAINT [CK_spare_part_inventory_replacement_value_eur_nonneg] CHECK  (([replacement_value_eur] IS NULL OR [replacement_value_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_part_inventory_replacement_value_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory] CHECK CONSTRAINT [CK_spare_part_inventory_replacement_value_eur_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_part_inventory_sharpening_count_nonneg]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory]  WITH CHECK ADD  CONSTRAINT [CK_spare_part_inventory_sharpening_count_nonneg] CHECK  (([sharpening_count] IS NULL OR [sharpening_count]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_part_inventory_sharpening_count_nonneg]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory] CHECK CONSTRAINT [CK_spare_part_inventory_sharpening_count_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_part_inventory_status]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory]  WITH CHECK ADD  CONSTRAINT [CK_spare_part_inventory_status] CHECK  (([status]='pendiente_calidad' OR [status]='chatarra' OR [status]='cuarentena' OR [status]='en_metrologia' OR [status]='en_subcontratacion' OR [status]='en_reparacion' OR [status]='en_afilado' OR [status]='montado' OR [status]='disponible'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_part_inventory_status]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory] CHECK CONSTRAINT [CK_spare_part_inventory_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_part_inventory_stroke_alert_threshold_pct_pct]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory]  WITH CHECK ADD  CONSTRAINT [CK_spare_part_inventory_stroke_alert_threshold_pct_pct] CHECK  (([stroke_alert_threshold_pct] IS NULL OR [stroke_alert_threshold_pct]>=(0) AND [stroke_alert_threshold_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_part_inventory_stroke_alert_threshold_pct_pct]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory] CHECK CONSTRAINT [CK_spare_part_inventory_stroke_alert_threshold_pct_pct]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_part_inventory_weight_kg_nonneg]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory]  WITH CHECK ADD  CONSTRAINT [CK_spare_part_inventory_weight_kg_nonneg] CHECK  (([weight_kg] IS NULL OR [weight_kg]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_part_inventory_weight_kg_nonneg]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory] CHECK CONSTRAINT [CK_spare_part_inventory_weight_kg_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spi_length_positive]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory]  WITH CHECK ADD  CONSTRAINT [CK_spi_length_positive] CHECK  (([current_length_mm] IS NULL OR [current_length_mm]>(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spi_length_positive]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory] CHECK CONSTRAINT [CK_spi_length_positive]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spi_min_safe_length]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory]  WITH CHECK ADD  CONSTRAINT [CK_spi_min_safe_length] CHECK  (([minimum_safe_length_mm] IS NULL OR [minimum_safe_length_mm]>(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spi_min_safe_length]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory] CHECK CONSTRAINT [CK_spi_min_safe_length]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spi_safe_vs_original]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory]  WITH CHECK ADD  CONSTRAINT [CK_spi_safe_vs_original] CHECK  (([minimum_safe_length_mm] IS NULL OR [original_length_mm] IS NULL OR [minimum_safe_length_mm]<=[original_length_mm]))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spi_safe_vs_original]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory] CHECK CONSTRAINT [CK_spi_safe_vs_original]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spi_scrap_cause]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory]  WITH CHECK ADD  CONSTRAINT [CK_spi_scrap_cause] CHECK  (([scrap_cause_category] IS NULL OR ([scrap_cause_category]='obsolescencia' OR [scrap_cause_category]='error_montaje' OR [scrap_cause_category]='defecto_material' OR [scrap_cause_category]='defecto_fabricacion' OR [scrap_cause_category]='desgaste' OR [scrap_cause_category]='rotura')))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spi_scrap_cause]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory] CHECK CONSTRAINT [CK_spi_scrap_cause]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spi_sharpening_limit]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory]  WITH CHECK ADD  CONSTRAINT [CK_spi_sharpening_limit] CHECK  (([max_sharpenings_before_scrap] IS NULL OR [sharpening_count] IS NULL OR [sharpening_count]<=([max_sharpenings_before_scrap]+(1))))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spi_sharpening_limit]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory] CHECK CONSTRAINT [CK_spi_sharpening_limit]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spi_status_valid]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory]  WITH CHECK ADD  CONSTRAINT [CK_spi_status_valid] CHECK  (([status]='pendiente_calidad' OR [status]='chatarra' OR [status]='cuarentena' OR [status]='en_subcontratacion' OR [status]='en_reparacion' OR [status]='en_afilado' OR [status]='montado' OR [status]='disponible'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spi_status_valid]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory] CHECK CONSTRAINT [CK_spi_status_valid]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spi_stroke_mode]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory]  WITH CHECK ADD  CONSTRAINT [CK_spi_stroke_mode] CHECK  (([stroke_alert_mode]='disabled' OR [stroke_alert_mode]='auto' OR [stroke_alert_mode]='manual'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spi_stroke_mode]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory] CHECK CONSTRAINT [CK_spi_stroke_mode]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spi_stroke_source]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory]  WITH CHECK ADD  CONSTRAINT [CK_spi_stroke_source] CHECK  (([last_stroke_update_source] IS NULL OR ([last_stroke_update_source]='import' OR [last_stroke_update_source]='nexus' OR [last_stroke_update_source]='plc' OR [last_stroke_update_source]='manual')))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spi_stroke_source]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_inventory]'))
ALTER TABLE [maintenance].[spare_part_inventory] CHECK CONSTRAINT [CK_spi_stroke_source]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[maintenance].[tr_spare_part_inventory_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [maintenance].[tr_spare_part_inventory_audit] ON [maintenance].[spare_part_inventory]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''spare_part_inventory'', @id, @op, SYSTEM_USER, N''maintenance'')
        END' 
GO
ALTER TABLE [maintenance].[spare_part_inventory] ENABLE TRIGGER [tr_spare_part_inventory_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[maintenance].[TR_spare_part_inventory_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [maintenance].[TR_spare_part_inventory_modified_at] ON [maintenance].[spare_part_inventory] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [maintenance].[spare_part_inventory] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [maintenance].[spare_part_inventory] ENABLE TRIGGER [TR_spare_part_inventory_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[maintenance].[TR_spi_block_deactivate_mounted]'))
EXEC dbo.sp_executesql @statement = N'
CREATE TRIGGER [maintenance].[TR_spi_block_deactivate_mounted]
ON [maintenance].[spare_part_inventory]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (
        SELECT 1 FROM inserted i JOIN deleted d ON i.id = d.id
        WHERE d.is_active = 1 AND i.is_active = 0 AND d.status = ''montado''
    )
    BEGIN
        DECLARE @spare_code NVARCHAR(100);
        SELECT TOP 1 @spare_code = d.spare_code FROM inserted i JOIN deleted d ON i.id = d.id
        WHERE d.is_active = 1 AND i.is_active = 0 AND d.status = ''montado'';
        RAISERROR(''BLOQUEADO: Pieza %s esta montada. Primero debe desmontarse.'', 16, 1, @spare_code);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;
' 
GO
ALTER TABLE [maintenance].[spare_part_inventory] ENABLE TRIGGER [TR_spi_block_deactivate_mounted]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[maintenance].[trg_audit_maintenance_spare_part_inventory]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_maintenance_spare_part_inventory] ON [maintenance].[spare_part_inventory]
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
                    ''maintenance.spare_part_inventory'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [maintenance].[spare_part_inventory] ENABLE TRIGGER [trg_audit_maintenance_spare_part_inventory]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[sharpening_records]') AND type in (N'U'))
BEGIN
CREATE TABLE [maintenance].[sharpening_records](
	[id] [uniqueidentifier] NOT NULL,
	[die_id] [uniqueidentifier] NOT NULL,
	[sharpening_number] [int] NOT NULL,
	[sharpening_date] [date] NOT NULL,
	[operator_id] [uniqueidentifier] NULL,
	[strokes_since_last] [bigint] NULL,
	[material_removed_mm] [decimal](6, 3) NULL,
	[total_material_removed_mm] [decimal](8, 3) NULL,
	[remaining_life_mm] [decimal](6, 3) NULL,
	[surface_roughness_ra] [decimal](6, 3) NULL,
	[result] [varchar](10) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[next_sharpen_at_strokes] [bigint] NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
	[spare_part_id] [uniqueidentifier] NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
	[failure_mode] [varchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[root_cause_brief] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
 CONSTRAINT [pk_sharpening] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[sharpening_records]') AND name = N'ix_sh_die')
CREATE NONCLUSTERED INDEX [ix_sh_die] ON [maintenance].[sharpening_records]
(
	[die_id] ASC,
	[sharpening_number] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[sharpening_records]') AND name = N'IX_sharpening_records_operator_id_fk')
CREATE NONCLUSTERED INDEX [IX_sharpening_records_operator_id_fk] ON [maintenance].[sharpening_records]
(
	[operator_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[sharpening_records]') AND name = N'IX_sharpening_spare_part')
CREATE NONCLUSTERED INDEX [IX_sharpening_spare_part] ON [maintenance].[sharpening_records]
(
	[spare_part_id] ASC
)
INCLUDE([sharpening_number],[material_removed_mm]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__sharpening_r__id__46892E07]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[sharpening_records] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__sharpenin__sharp__477D5240]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[sharpening_records] ADD  DEFAULT (CONVERT([date],getutcdate())) FOR [sharpening_date]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__sharpenin__resul__48717679]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[sharpening_records] ADD  DEFAULT ('ok') FOR [result]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__sharpenin__creat__49659AB2]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[sharpening_records] ADD  DEFAULT (getutcdate()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__sharpenin__modif__3561040A]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[sharpening_records] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__sharpenin__is_de__107B2ECC]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[sharpening_records] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[fk_sh_die]') AND parent_object_id = OBJECT_ID(N'[maintenance].[sharpening_records]'))
ALTER TABLE [maintenance].[sharpening_records]  WITH CHECK ADD  CONSTRAINT [fk_sh_die] FOREIGN KEY([die_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[fk_sh_die]') AND parent_object_id = OBJECT_ID(N'[maintenance].[sharpening_records]'))
ALTER TABLE [maintenance].[sharpening_records] CHECK CONSTRAINT [fk_sh_die]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_sharpening_records_operator_id]') AND parent_object_id = OBJECT_ID(N'[maintenance].[sharpening_records]'))
ALTER TABLE [maintenance].[sharpening_records]  WITH CHECK ADD  CONSTRAINT [FK_sharpening_records_operator_id] FOREIGN KEY([operator_id])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_sharpening_records_operator_id]') AND parent_object_id = OBJECT_ID(N'[maintenance].[sharpening_records]'))
ALTER TABLE [maintenance].[sharpening_records] CHECK CONSTRAINT [FK_sharpening_records_operator_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_sharpening_spare_part]') AND parent_object_id = OBJECT_ID(N'[maintenance].[sharpening_records]'))
ALTER TABLE [maintenance].[sharpening_records]  WITH CHECK ADD  CONSTRAINT [FK_sharpening_spare_part] FOREIGN KEY([spare_part_id])
REFERENCES [maintenance].[spare_part_inventory] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_sharpening_spare_part]') AND parent_object_id = OBJECT_ID(N'[maintenance].[sharpening_records]'))
ALTER TABLE [maintenance].[sharpening_records] CHECK CONSTRAINT [FK_sharpening_spare_part]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CHK_maintenance_sharpening_records_total_material_removed_mm_nn]') AND parent_object_id = OBJECT_ID(N'[maintenance].[sharpening_records]'))
ALTER TABLE [maintenance].[sharpening_records]  WITH CHECK ADD  CONSTRAINT [CHK_maintenance_sharpening_records_total_material_removed_mm_nn] CHECK  (([total_material_removed_mm]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CHK_maintenance_sharpening_records_total_material_removed_mm_nn]') AND parent_object_id = OBJECT_ID(N'[maintenance].[sharpening_records]'))
ALTER TABLE [maintenance].[sharpening_records] CHECK CONSTRAINT [CHK_maintenance_sharpening_records_total_material_removed_mm_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[ck_sh_failure_mode]') AND parent_object_id = OBJECT_ID(N'[maintenance].[sharpening_records]'))
ALTER TABLE [maintenance].[sharpening_records]  WITH CHECK ADD  CONSTRAINT [ck_sh_failure_mode] CHECK  (([failure_mode] IS NULL OR ([failure_mode]='otro' OR [failure_mode]='rotura' OR [failure_mode]='fatiga' OR [failure_mode]='adhesion' OR [failure_mode]='corrosion' OR [failure_mode]='deformacion' OR [failure_mode]='fisura' OR [failure_mode]='astillado' OR [failure_mode]='desgaste')))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[ck_sh_failure_mode]') AND parent_object_id = OBJECT_ID(N'[maintenance].[sharpening_records]'))
ALTER TABLE [maintenance].[sharpening_records] CHECK CONSTRAINT [ck_sh_failure_mode]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[ck_sh_result]') AND parent_object_id = OBJECT_ID(N'[maintenance].[sharpening_records]'))
ALTER TABLE [maintenance].[sharpening_records]  WITH CHECK ADD  CONSTRAINT [ck_sh_result] CHECK  (([result]='repair_needed' OR [result]='end_of_life' OR [result]='worn' OR [result]='ok'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[ck_sh_result]') AND parent_object_id = OBJECT_ID(N'[maintenance].[sharpening_records]'))
ALTER TABLE [maintenance].[sharpening_records] CHECK CONSTRAINT [ck_sh_result]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_sharp_material_removed_range]') AND parent_object_id = OBJECT_ID(N'[maintenance].[sharpening_records]'))
ALTER TABLE [maintenance].[sharpening_records]  WITH CHECK ADD  CONSTRAINT [CK_sharp_material_removed_range] CHECK  (([material_removed_mm]>(0) AND [material_removed_mm]<=(5.0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_sharp_material_removed_range]') AND parent_object_id = OBJECT_ID(N'[maintenance].[sharpening_records]'))
ALTER TABLE [maintenance].[sharpening_records] CHECK CONSTRAINT [CK_sharp_material_removed_range]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_sharpening_records_next_sharpen_at_strokes_nonneg]') AND parent_object_id = OBJECT_ID(N'[maintenance].[sharpening_records]'))
ALTER TABLE [maintenance].[sharpening_records]  WITH CHECK ADD  CONSTRAINT [CK_sharpening_records_next_sharpen_at_strokes_nonneg] CHECK  (([next_sharpen_at_strokes] IS NULL OR [next_sharpen_at_strokes]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_sharpening_records_next_sharpen_at_strokes_nonneg]') AND parent_object_id = OBJECT_ID(N'[maintenance].[sharpening_records]'))
ALTER TABLE [maintenance].[sharpening_records] CHECK CONSTRAINT [CK_sharpening_records_next_sharpen_at_strokes_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_sharpening_records_remaining_life_mm_nonneg]') AND parent_object_id = OBJECT_ID(N'[maintenance].[sharpening_records]'))
ALTER TABLE [maintenance].[sharpening_records]  WITH CHECK ADD  CONSTRAINT [CK_sharpening_records_remaining_life_mm_nonneg] CHECK  (([remaining_life_mm] IS NULL OR [remaining_life_mm]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_sharpening_records_remaining_life_mm_nonneg]') AND parent_object_id = OBJECT_ID(N'[maintenance].[sharpening_records]'))
ALTER TABLE [maintenance].[sharpening_records] CHECK CONSTRAINT [CK_sharpening_records_remaining_life_mm_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_sharpening_records_sharpening_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[maintenance].[sharpening_records]'))
ALTER TABLE [maintenance].[sharpening_records]  WITH CHECK ADD  CONSTRAINT [CK_sharpening_records_sharpening_number_nonneg] CHECK  (([sharpening_number] IS NULL OR [sharpening_number]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_sharpening_records_sharpening_number_nonneg]') AND parent_object_id = OBJECT_ID(N'[maintenance].[sharpening_records]'))
ALTER TABLE [maintenance].[sharpening_records] CHECK CONSTRAINT [CK_sharpening_records_sharpening_number_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[maintenance].[TR_sharp_no_delete]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [maintenance].[TR_sharp_no_delete]
ON [maintenance].[sharpening_records]
INSTEAD OF DELETE
AS
BEGIN
    RAISERROR(''Sharpening records are immutable audit entries and cannot be deleted.'', 16, 1);
END;
' 
GO
ALTER TABLE [maintenance].[sharpening_records] ENABLE TRIGGER [TR_sharp_no_delete]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[maintenance].[tr_sharpening_records_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [maintenance].[tr_sharpening_records_audit] ON [maintenance].[sharpening_records]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''sharpening_records'', @id, @op, SYSTEM_USER, N''maintenance'')
        END' 
GO
ALTER TABLE [maintenance].[sharpening_records] ENABLE TRIGGER [tr_sharpening_records_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[maintenance].[TR_sharpening_records_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [maintenance].[TR_sharpening_records_modified_at] ON [maintenance].[sharpening_records] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [maintenance].[sharpening_records] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [maintenance].[sharpening_records] ENABLE TRIGGER [TR_sharpening_records_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[maintenance].[TR_sharpening_reset_strokes]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [maintenance].[TR_sharpening_reset_strokes]
ON [maintenance].[sharpening_records]
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE engineering.dies
    SET strokes_since_sharpen = 0,
        last_maintenance_date = CAST(GETUTCDATE() AS DATE),
        modified_at = GETUTCDATE()
    WHERE id IN (SELECT die_id FROM inserted);
END;
' 
GO
ALTER TABLE [maintenance].[sharpening_records] ENABLE TRIGGER [TR_sharpening_reset_strokes]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[maintenance].[trg_audit_maintenance_sharpening_records]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_maintenance_sharpening_records] ON [maintenance].[sharpening_records]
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
                    ''maintenance.sharpening_records'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [maintenance].[sharpening_records] ENABLE TRIGGER [trg_audit_maintenance_sharpening_records]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[spare_part_movements]') AND type in (N'U'))
BEGIN
CREATE TABLE [maintenance].[spare_part_movements](
	[id] [uniqueidentifier] NOT NULL,
	[spare_id] [uniqueidentifier] NOT NULL,
	[movement_type] [varchar](50) COLLATE Modern_Spanish_CI_AS NULL,
	[from_location_id] [uniqueidentifier] NULL,
	[to_location_id] [uniqueidentifier] NULL,
	[from_status] [varchar](25) COLLATE Modern_Spanish_CI_AS NULL,
	[to_status] [varchar](25) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[quantity] [int] NULL,
	[wo_id] [uniqueidentifier] NULL,
	[of_id] [uniqueidentifier] NULL,
	[die_id] [uniqueidentifier] NULL,
	[reason] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[performed_by] [uniqueidentifier] NULL,
	[authorized_by] [uniqueidentifier] NULL,
	[moved_at] [datetime2](7) NULL,
	[is_active] [bit] NULL,
	[created_at] [datetime2](7) NOT NULL,
	[undo_deadline] [datetime2](7) NULL,
	[is_undone] [bit] NOT NULL,
	[undone_by] [uniqueidentifier] NULL,
	[undone_at] [datetime2](7) NULL,
	[company_id] [uniqueidentifier] NULL,
	[maintenance_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NULL,
	[auto_consumed] [bit] NOT NULL,
	[auto_consumed_from_wo] [bit] NOT NULL,
	[cost_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NULL,
	[cost_eur] [decimal](12, 2) NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[lot_id] [uniqueidentifier] NULL,
	[work_order_id] [uniqueidentifier] NULL,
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
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[spare_part_movements]') AND name = N'IX_spare_movements_date')
CREATE NONCLUSTERED INDEX [IX_spare_movements_date] ON [maintenance].[spare_part_movements]
(
	[moved_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[spare_part_movements]') AND name = N'IX_spare_movements_spare')
CREATE NONCLUSTERED INDEX [IX_spare_movements_spare] ON [maintenance].[spare_part_movements]
(
	[spare_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[spare_part_movements]') AND name = N'IX_spare_movements_type')
CREATE NONCLUSTERED INDEX [IX_spare_movements_type] ON [maintenance].[spare_part_movements]
(
	[movement_type] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[spare_part_movements]') AND name = N'IX_spare_part_movements_company_id')
CREATE NONCLUSTERED INDEX [IX_spare_part_movements_company_id] ON [maintenance].[spare_part_movements]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[spare_part_movements]') AND name = N'IX_spare_part_movements_die_id_fk')
CREATE NONCLUSTERED INDEX [IX_spare_part_movements_die_id_fk] ON [maintenance].[spare_part_movements]
(
	[die_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[spare_part_movements]') AND name = N'IX_spare_part_movements_of_id_fk')
CREATE NONCLUSTERED INDEX [IX_spare_part_movements_of_id_fk] ON [maintenance].[spare_part_movements]
(
	[of_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[spare_part_movements]') AND name = N'IX_spare_part_movements_wo_id_fk')
CREATE NONCLUSTERED INDEX [IX_spare_part_movements_wo_id_fk] ON [maintenance].[spare_part_movements]
(
	[wo_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[spare_part_movements]') AND name = N'IX_spm_spare_movement_type')
CREATE NONCLUSTERED INDEX [IX_spm_spare_movement_type] ON [maintenance].[spare_part_movements]
(
	[spare_id] ASC,
	[movement_type] ASC
)
INCLUDE([moved_at],[is_active]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_part_m__id__3B0D59BA]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_movements] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__quant__3CF5A22C]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_movements] ADD  DEFAULT ((1)) FOR [quantity]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__moved__3DE9C665]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_movements] ADD  DEFAULT (sysutcdatetime()) FOR [moved_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__is_ac__3EDDEA9E]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_movements] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__creat__62E640EA]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_movements] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF_spare_movements_undo_deadline]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_movements] ADD  CONSTRAINT [DF_spare_movements_undo_deadline]  DEFAULT (dateadd(minute,(15),sysutcdatetime())) FOR [undo_deadline]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__is_un__4C22D723]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_movements] ADD  DEFAULT ((0)) FOR [is_undone]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__auto___5FB599DB]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_movements] ADD  DEFAULT ((0)) FOR [auto_consumed]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__auto___60A9BE14]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_movements] ADD  DEFAULT ((0)) FOR [auto_consumed_from_wo]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__modif__06A61521]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_movements] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__is_de__153FE3E9]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_movements] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_maintenance_spare_part_movements_company]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_movements]'))
ALTER TABLE [maintenance].[spare_part_movements]  WITH CHECK ADD  CONSTRAINT [FK_maintenance_spare_part_movements_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_maintenance_spare_part_movements_company]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_movements]'))
ALTER TABLE [maintenance].[spare_part_movements] CHECK CONSTRAINT [FK_maintenance_spare_part_movements_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_spare_movements_spare]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_movements]'))
ALTER TABLE [maintenance].[spare_part_movements]  WITH CHECK ADD  CONSTRAINT [FK_spare_movements_spare] FOREIGN KEY([spare_id])
REFERENCES [maintenance].[spare_part_inventory] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_spare_movements_spare]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_movements]'))
ALTER TABLE [maintenance].[spare_part_movements] CHECK CONSTRAINT [FK_spare_movements_spare]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_spare_part_movements_die_id_to_dies]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_movements]'))
ALTER TABLE [maintenance].[spare_part_movements]  WITH CHECK ADD  CONSTRAINT [FK_spare_part_movements_die_id_to_dies] FOREIGN KEY([die_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_spare_part_movements_die_id_to_dies]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_movements]'))
ALTER TABLE [maintenance].[spare_part_movements] CHECK CONSTRAINT [FK_spare_part_movements_die_id_to_dies]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_spare_part_movements_of_id_to_manufacturing_orders]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_movements]'))
ALTER TABLE [maintenance].[spare_part_movements]  WITH CHECK ADD  CONSTRAINT [FK_spare_part_movements_of_id_to_manufacturing_orders] FOREIGN KEY([of_id])
REFERENCES [maintenance].[manufacturing_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_spare_part_movements_of_id_to_manufacturing_orders]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_movements]'))
ALTER TABLE [maintenance].[spare_part_movements] CHECK CONSTRAINT [FK_spare_part_movements_of_id_to_manufacturing_orders]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_spare_part_movements_wo_id]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_movements]'))
ALTER TABLE [maintenance].[spare_part_movements]  WITH CHECK ADD  CONSTRAINT [FK_spare_part_movements_wo_id] FOREIGN KEY([wo_id])
REFERENCES [maintenance].[work_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_spare_part_movements_wo_id]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_movements]'))
ALTER TABLE [maintenance].[spare_part_movements] CHECK CONSTRAINT [FK_spare_part_movements_wo_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_spare_part_movements_work_orders]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_movements]'))
ALTER TABLE [maintenance].[spare_part_movements]  WITH CHECK ADD  CONSTRAINT [FK_spare_part_movements_work_orders] FOREIGN KEY([work_order_id])
REFERENCES [maintenance].[work_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_spare_part_movements_work_orders]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_movements]'))
ALTER TABLE [maintenance].[spare_part_movements] CHECK CONSTRAINT [FK_spare_part_movements_work_orders]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_movement_qty]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_movements]'))
ALTER TABLE [maintenance].[spare_part_movements]  WITH CHECK ADD  CONSTRAINT [CK_spare_movement_qty] CHECK  (([quantity]>(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_movement_qty]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_movements]'))
ALTER TABLE [maintenance].[spare_part_movements] CHECK CONSTRAINT [CK_spare_movement_qty]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_movements_type]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_movements]'))
ALTER TABLE [maintenance].[spare_part_movements]  WITH CHECK ADD  CONSTRAINT [CK_spare_movements_type] CHECK  (([movement_type]='retorno_prestamo' OR [movement_type]='prestamo_troquel' OR [movement_type]='devolucion' OR [movement_type]='ajuste_inventario' OR [movement_type]='transferencia' OR [movement_type]='entrada_subcontratacion_retorno' OR [movement_type]='liberacion_calidad' OR [movement_type]='entrada_afilado_retorno' OR [movement_type]='entrada_afilado' OR [movement_type]='entrada_compra' OR [movement_type]='entrada_fabricacion' OR [movement_type]='salida_chatarra' OR [movement_type]='salida_subcontratacion' OR [movement_type]='salida_afilado' OR [movement_type]='salida_montaje'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_movements_type]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_movements]'))
ALTER TABLE [maintenance].[spare_part_movements] CHECK CONSTRAINT [CK_spare_movements_type]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_part_movements_quantity_nonneg]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_movements]'))
ALTER TABLE [maintenance].[spare_part_movements]  WITH CHECK ADD  CONSTRAINT [CK_spare_part_movements_quantity_nonneg] CHECK  (([quantity] IS NULL OR [quantity]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_part_movements_quantity_nonneg]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_movements]'))
ALTER TABLE [maintenance].[spare_part_movements] CHECK CONSTRAINT [CK_spare_part_movements_quantity_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spm_cost_positive]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_movements]'))
ALTER TABLE [maintenance].[spare_part_movements]  WITH CHECK ADD  CONSTRAINT [CK_spm_cost_positive] CHECK  (([cost_eur] IS NULL OR [cost_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spm_cost_positive]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_movements]'))
ALTER TABLE [maintenance].[spare_part_movements] CHECK CONSTRAINT [CK_spm_cost_positive]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spm_cost_type]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_movements]'))
ALTER TABLE [maintenance].[spare_part_movements]  WITH CHECK ADD  CONSTRAINT [CK_spm_cost_type] CHECK  (([cost_type] IS NULL OR ([cost_type]='tratamiento_termico' OR [cost_type]='recubrimiento' OR [cost_type]='calibracion' OR [cost_type]='reparacion' OR [cost_type]='transporte_urgente' OR [cost_type]='urgency_premium' OR [cost_type]='transporte' OR [cost_type]='subcontratacion' OR [cost_type]='afilado' OR [cost_type]='material')))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spm_cost_type]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_movements]'))
ALTER TABLE [maintenance].[spare_part_movements] CHECK CONSTRAINT [CK_spm_cost_type]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spm_maintenance_type]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_movements]'))
ALTER TABLE [maintenance].[spare_part_movements]  WITH CHECK ADD  CONSTRAINT [CK_spm_maintenance_type] CHECK  (([maintenance_type] IS NULL OR ([maintenance_type]='improvement' OR [maintenance_type]='predictive' OR [maintenance_type]='corrective' OR [maintenance_type]='preventive')))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spm_maintenance_type]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_movements]'))
ALTER TABLE [maintenance].[spare_part_movements] CHECK CONSTRAINT [CK_spm_maintenance_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[maintenance].[tr_spare_part_movements_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [maintenance].[tr_spare_part_movements_audit] ON [maintenance].[spare_part_movements]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''spare_part_movements'', @id, @op, SYSTEM_USER, N''maintenance'')
        END' 
GO
ALTER TABLE [maintenance].[spare_part_movements] ENABLE TRIGGER [tr_spare_part_movements_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[maintenance].[TR_spare_part_movements_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [maintenance].[TR_spare_part_movements_modified_at] ON [maintenance].[spare_part_movements] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [maintenance].[spare_part_movements] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [maintenance].[spare_part_movements] ENABLE TRIGGER [TR_spare_part_movements_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[maintenance].[TR_spm_auto_status_transition]'))
EXEC dbo.sp_executesql @statement = N'
CREATE TRIGGER [maintenance].[TR_spm_auto_status_transition]
ON [maintenance].[spare_part_movements]
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE spi SET status = ''montado''
    FROM maintenance.spare_part_inventory spi
    JOIN inserted i ON spi.id = i.spare_id WHERE i.movement_type = ''salida_montaje'';

    UPDATE spi SET status = ''en_afilado''
    FROM maintenance.spare_part_inventory spi
    JOIN inserted i ON spi.id = i.spare_id WHERE i.movement_type = ''salida_afilado'';

    UPDATE spi SET status = ''disponible'', sharpening_count = ISNULL(spi.sharpening_count, 0) + 1, strokes_since_sharpening = 0
    FROM maintenance.spare_part_inventory spi
    JOIN inserted i ON spi.id = i.spare_id WHERE i.movement_type = ''entrada_afilado'';

    UPDATE spi SET status = ''chatarra'', scrapped_at = GETDATE()
    FROM maintenance.spare_part_inventory spi
    JOIN inserted i ON spi.id = i.spare_id WHERE i.movement_type = ''salida_chatarra'';

    UPDATE spi SET status = ''en_subcontratacion''
    FROM maintenance.spare_part_inventory spi
    JOIN inserted i ON spi.id = i.spare_id WHERE i.movement_type = ''salida_subcontratacion'';

    UPDATE spi SET status = ''disponible''
    FROM maintenance.spare_part_inventory spi
    JOIN inserted i ON spi.id = i.spare_id WHERE i.movement_type = ''entrada_subcontratacion_retorno'';

    UPDATE spi SET status = ''disponible''
    FROM maintenance.spare_part_inventory spi
    JOIN inserted i ON spi.id = i.spare_id WHERE i.movement_type IN (''entrada_fabricacion'', ''entrada_compra'');

    UPDATE spi SET status = ''disponible''
    FROM maintenance.spare_part_inventory spi
    JOIN inserted i ON spi.id = i.spare_id WHERE i.movement_type = ''liberacion_calidad'';
END;
' 
GO
ALTER TABLE [maintenance].[spare_part_movements] ENABLE TRIGGER [TR_spm_auto_status_transition]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[maintenance].[TR_spm_block_mount_invalid_status]'))
EXEC dbo.sp_executesql @statement = N'
CREATE TRIGGER [maintenance].[TR_spm_block_mount_invalid_status]
ON [maintenance].[spare_part_movements]
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted WHERE movement_type = ''salida_montaje'')
        RETURN;
    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN maintenance.spare_part_inventory spi ON i.spare_id = spi.id
        WHERE i.movement_type = ''salida_montaje''
          AND spi.status IN (''chatarra'', ''cuarentena'')
    )
    BEGIN
        DECLARE @spare_code NVARCHAR(100), @status VARCHAR(30);
        SELECT TOP 1 @spare_code = spi.spare_code, @status = spi.status
        FROM inserted i
        JOIN maintenance.spare_part_inventory spi ON i.spare_id = spi.id
        WHERE i.movement_type = ''salida_montaje'' AND spi.status IN (''chatarra'', ''cuarentena'');
        RAISERROR(''BLOQUEADO: Pieza %s esta en estado [%s]. No puede montarse.'', 16, 1, @spare_code, @status);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;
' 
GO
ALTER TABLE [maintenance].[spare_part_movements] ENABLE TRIGGER [TR_spm_block_mount_invalid_status]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[maintenance].[TR_spm_block_mount_unsafe_length]'))
EXEC dbo.sp_executesql @statement = N'
CREATE TRIGGER [maintenance].[TR_spm_block_mount_unsafe_length]
ON [maintenance].[spare_part_movements]
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted WHERE movement_type = ''salida_montaje'')
        RETURN;

    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN maintenance.spare_part_inventory spi ON i.spare_id = spi.id
        WHERE i.movement_type = ''salida_montaje''
          AND spi.minimum_safe_length_mm IS NOT NULL
          AND spi.current_length_mm IS NOT NULL
          AND spi.current_length_mm < spi.minimum_safe_length_mm
    )
    BEGIN
        DECLARE @spare_code NVARCHAR(100);
        DECLARE @msg NVARCHAR(500);
        DECLARE @current DECIMAL(8,3), @minimum DECIMAL(8,3);
        SELECT TOP 1
            @spare_code = spi.spare_code,
            @current = spi.current_length_mm,
            @minimum = spi.minimum_safe_length_mm
        FROM inserted i
        JOIN maintenance.spare_part_inventory spi ON i.spare_id = spi.id
        WHERE i.movement_type = ''salida_montaje''
          AND spi.minimum_safe_length_mm IS NOT NULL
          AND spi.current_length_mm < spi.minimum_safe_length_mm;

        SET @msg = CONCAT(''BLOQUEADO: Pieza '', @spare_code, '' tiene longitud '', 
                          CAST(@current AS VARCHAR(20)), '' mm, minimo seguro '', 
                          CAST(@minimum AS VARCHAR(20)), '' mm. Debe ir a chatarra.'');
        RAISERROR(@msg, 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;
' 
GO
ALTER TABLE [maintenance].[spare_part_movements] ENABLE TRIGGER [TR_spm_block_mount_unsafe_length]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[maintenance].[TR_spm_block_sharpening_exhausted]'))
EXEC dbo.sp_executesql @statement = N'
CREATE TRIGGER [maintenance].[TR_spm_block_sharpening_exhausted]
ON [maintenance].[spare_part_movements]
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    -- Solo actuar en movimientos de salida a afilado
    IF NOT EXISTS (SELECT 1 FROM inserted WHERE movement_type = ''salida_afilado'')
        RETURN;

    -- Bloquear si la pieza ha alcanzado el máximo de afilados
    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN maintenance.spare_part_inventory spi ON i.spare_id = spi.id
        WHERE i.movement_type = ''salida_afilado''
          AND spi.max_sharpenings_before_scrap IS NOT NULL
          AND spi.max_sharpenings_before_scrap > 0
          AND spi.sharpening_count >= spi.max_sharpenings_before_scrap
    )
    BEGIN
        DECLARE @spare_code NVARCHAR(100), @count INT, @max INT;
        SELECT TOP 1
            @spare_code = spi.spare_code,
            @count = spi.sharpening_count,
            @max = spi.max_sharpenings_before_scrap
        FROM inserted i
        JOIN maintenance.spare_part_inventory spi ON i.spare_id = spi.id
        WHERE i.movement_type = ''salida_afilado''
          AND spi.max_sharpenings_before_scrap IS NOT NULL
          AND spi.sharpening_count >= spi.max_sharpenings_before_scrap;

        RAISERROR(
            ''BLOQUEADO: Pieza %s tiene %d afilados de %d máximos permitidos. Debe ir a chatarra, no a afilado.'',
            16, 1, @spare_code, @count, @max
        );
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;
' 
GO
ALTER TABLE [maintenance].[spare_part_movements] ENABLE TRIGGER [TR_spm_block_sharpening_exhausted]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[maintenance].[TR_spm_require_scrap_reason]'))
EXEC dbo.sp_executesql @statement = N'
CREATE TRIGGER [maintenance].[TR_spm_require_scrap_reason]
ON [maintenance].[spare_part_movements]
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted WHERE movement_type = ''salida_chatarra'') RETURN;
    IF EXISTS (SELECT 1 FROM inserted WHERE movement_type = ''salida_chatarra'' AND (reason IS NULL OR LTRIM(RTRIM(reason)) = ''''))
    BEGIN
        RAISERROR(''BLOQUEADO: Todo movimiento a chatarra requiere un motivo documentado (campo reason).'', 16, 1);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;
' 
GO
ALTER TABLE [maintenance].[spare_part_movements] ENABLE TRIGGER [TR_spm_require_scrap_reason]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[maintenance].[TR_spm_validate_status_transition]'))
EXEC dbo.sp_executesql @statement = N'CREATE   TRIGGER [maintenance].[TR_spm_validate_status_transition]
ON [maintenance].[spare_part_movements]
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @invalid VARCHAR(30);
    SELECT TOP 1 @invalid = from_status FROM inserted
    WHERE from_status IS NOT NULL AND from_status NOT IN (''disponible'',''montado'',''en_afilado'',''en_reparacion'',''en_subcontratacion'',''cuarentena'',''chatarra'',''pendiente_calidad'',''en_metrologia'');
    IF @invalid IS NOT NULL
    BEGIN
        RAISERROR(''BLOQUEADO: from_status [%s] no es un estado valido.'', 16, 1, @invalid);
        ROLLBACK TRANSACTION;
        RETURN;
    END
    SELECT TOP 1 @invalid = to_status FROM inserted
    WHERE to_status IS NOT NULL AND to_status NOT IN (''disponible'',''montado'',''en_afilado'',''en_reparacion'',''en_subcontratacion'',''cuarentena'',''chatarra'',''pendiente_calidad'',''en_metrologia'');
    IF @invalid IS NOT NULL
    BEGIN
        RAISERROR(''BLOQUEADO: to_status [%s] no es un estado valido.'', 16, 1, @invalid);
        ROLLBACK TRANSACTION;
        RETURN;
    END
END;
' 
GO
ALTER TABLE [maintenance].[spare_part_movements] ENABLE TRIGGER [TR_spm_validate_status_transition]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[maintenance].[trg_audit_maintenance_spare_part_movements]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_maintenance_spare_part_movements] ON [maintenance].[spare_part_movements]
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
                    ''maintenance.spare_part_movements'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [maintenance].[spare_part_movements] ENABLE TRIGGER [trg_audit_maintenance_spare_part_movements]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[spare_part_reorder_drafts]') AND type in (N'U'))
BEGIN
CREATE TABLE [maintenance].[spare_part_reorder_drafts](
	[id] [uniqueidentifier] NOT NULL,
	[spare_id] [uniqueidentifier] NULL,
	[suggested_qty] [int] NOT NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[company_id] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
 CONSTRAINT [PK_spare_part_reorder_drafts] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_part_r__id__28F2A232]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_reorder_drafts] ADD  DEFAULT (newid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF_sprd_suggested_qty]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_reorder_drafts] ADD  CONSTRAINT [DF_sprd_suggested_qty]  DEFAULT ((0)) FOR [suggested_qty]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF_sprd_status]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_reorder_drafts] ADD  CONSTRAINT [DF_sprd_status]  DEFAULT ('draft') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF_sprd_is_active]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_reorder_drafts] ADD  CONSTRAINT [DF_sprd_is_active]  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF_sprd_created_at]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_reorder_drafts] ADD  CONSTRAINT [DF_sprd_created_at]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_reorder_drafts_die_component]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_reorder_drafts]'))
ALTER TABLE [maintenance].[spare_part_reorder_drafts]  WITH CHECK ADD  CONSTRAINT [FK_reorder_drafts_die_component] FOREIGN KEY([spare_id])
REFERENCES [engineering].[die_components] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_reorder_drafts_die_component]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_reorder_drafts]'))
ALTER TABLE [maintenance].[spare_part_reorder_drafts] CHECK CONSTRAINT [FK_reorder_drafts_die_component]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[maintenance].[tr_spare_part_reorder_drafts_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [maintenance].[tr_spare_part_reorder_drafts_audit] ON [maintenance].[spare_part_reorder_drafts]
AFTER INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN;
    DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                    WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                    WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END;
    DECLARE @id INT = 0;
    INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
    VALUES (N''spare_part_reorder_drafts'', @id, @op, SYSTEM_USER, N''maintenance'');
END
' 
GO
ALTER TABLE [maintenance].[spare_part_reorder_drafts] ENABLE TRIGGER [tr_spare_part_reorder_drafts_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[maintenance].[trg_audit_maintenance_spare_part_reorder_drafts]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [maintenance].[trg_audit_maintenance_spare_part_reorder_drafts] ON [maintenance].[spare_part_reorder_drafts]
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    IF @@ROWCOUNT = 0 RETURN;
    SET NOCOUNT ON;
    DECLARE @Operation NVARCHAR(10);
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @Operation = ''UPDATE'';
    ELSE IF EXISTS(SELECT 1 FROM inserted) SET @Operation = ''INSERT'';
    ELSE SET @Operation = ''DELETE'';
    INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
    SELECT ''maintenance.spare_part_reorder_drafts'', @Operation, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END
' 
GO
ALTER TABLE [maintenance].[spare_part_reorder_drafts] ENABLE TRIGGER [trg_audit_maintenance_spare_part_reorder_drafts]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[approval_proposals]') AND type in (N'U'))
BEGIN
CREATE TABLE [maintenance].[approval_proposals](
	[id] [uniqueidentifier] NOT NULL,
	[proposal_code] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[proposal_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[source_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[source_of_id] [uniqueidentifier] NULL,
	[source_wo_id] [uniqueidentifier] NULL,
	[target_die_id] [uniqueidentifier] NULL,
	[target_machine_id] [uniqueidentifier] NULL,
	[target_component_def_id] [uniqueidentifier] NULL,
	[target_material_id] [uniqueidentifier] NULL,
	[title] [nvarchar](300) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[reason] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[priority] [int] NOT NULL,
	[urgency_color] [varchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[estimated_cost_eur] [decimal](12, 2) NULL,
	[estimated_hours] [decimal](8, 2) NULL,
	[estimated_quantity] [int] NULL,
	[deadline_date] [datetime2](7) NULL,
	[check_data] [nvarchar](max) COLLATE Modern_Spanish_CI_AS NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[approved_by] [uniqueidentifier] NULL,
	[approved_at] [datetime2](7) NULL,
	[rejection_reason] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_notes] [nvarchar](1000) COLLATE Modern_Spanish_CI_AS NULL,
	[result_wo_id] [uniqueidentifier] NULL,
	[result_po_id] [uniqueidentifier] NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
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
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[approval_proposals]') AND name = N'idx_FK_approval_proposals_die')
CREATE NONCLUSTERED INDEX [idx_FK_approval_proposals_die] ON [maintenance].[approval_proposals]
(
	[target_die_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[approval_proposals]') AND name = N'idx_FK_approval_proposals_machine')
CREATE NONCLUSTERED INDEX [idx_FK_approval_proposals_machine] ON [maintenance].[approval_proposals]
(
	[target_machine_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[approval_proposals]') AND name = N'idx_FK_approval_proposals_result_po')
CREATE NONCLUSTERED INDEX [idx_FK_approval_proposals_result_po] ON [maintenance].[approval_proposals]
(
	[result_po_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[approval_proposals]') AND name = N'idx_FK_approval_proposals_result_wo')
CREATE NONCLUSTERED INDEX [idx_FK_approval_proposals_result_wo] ON [maintenance].[approval_proposals]
(
	[result_wo_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[approval_proposals]') AND name = N'idx_FK_approval_proposals_wo')
CREATE NONCLUSTERED INDEX [idx_FK_approval_proposals_wo] ON [maintenance].[approval_proposals]
(
	[source_wo_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[approval_proposals]') AND name = N'idx_FK_maintenance_approval_proposals_company')
CREATE NONCLUSTERED INDEX [idx_FK_maintenance_approval_proposals_company] ON [maintenance].[approval_proposals]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[approval_proposals]') AND name = N'IX_approval_proposals_approved_by_fk')
CREATE NONCLUSTERED INDEX [IX_approval_proposals_approved_by_fk] ON [maintenance].[approval_proposals]
(
	[approved_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[approval_proposals]') AND name = N'IX_approval_proposals_created')
CREATE NONCLUSTERED INDEX [IX_approval_proposals_created] ON [maintenance].[approval_proposals]
(
	[created_at] DESC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[approval_proposals]') AND name = N'IX_approval_proposals_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_approval_proposals_created_by_fk] ON [maintenance].[approval_proposals]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[approval_proposals]') AND name = N'IX_approval_proposals_priority')
CREATE NONCLUSTERED INDEX [IX_approval_proposals_priority] ON [maintenance].[approval_proposals]
(
	[priority] ASC,
	[created_at] DESC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[approval_proposals]') AND name = N'IX_approval_proposals_source_of')
CREATE NONCLUSTERED INDEX [IX_approval_proposals_source_of] ON [maintenance].[approval_proposals]
(
	[source_of_id] ASC
)
WHERE ([source_of_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[approval_proposals]') AND name = N'IX_approval_proposals_status')
CREATE NONCLUSTERED INDEX [IX_approval_proposals_status] ON [maintenance].[approval_proposals]
(
	[status] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[approval_proposals]') AND name = N'IX_approval_proposals_type')
CREATE NONCLUSTERED INDEX [IX_approval_proposals_type] ON [maintenance].[approval_proposals]
(
	[proposal_type] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__approval_pro__id__5A660982]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[approval_proposals] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__approval___prior__5C4E51F4]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[approval_proposals] ADD  DEFAULT ((3)) FOR [priority]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__approval___urgen__5D42762D]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[approval_proposals] ADD  DEFAULT ('yellow') FOR [urgency_color]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__approval___statu__5E369A66]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[approval_proposals] ADD  DEFAULT ('pendiente') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__approval___creat__5F2ABE9F]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[approval_proposals] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__approval___is_ac__601EE2D8]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[approval_proposals] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__approval___modif__01AC55DA]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[approval_proposals] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__approval___is_de__686D3D72]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[approval_proposals] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_approval_proposals_approved_by]') AND parent_object_id = OBJECT_ID(N'[maintenance].[approval_proposals]'))
ALTER TABLE [maintenance].[approval_proposals]  WITH CHECK ADD  CONSTRAINT [FK_approval_proposals_approved_by] FOREIGN KEY([approved_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_approval_proposals_approved_by]') AND parent_object_id = OBJECT_ID(N'[maintenance].[approval_proposals]'))
ALTER TABLE [maintenance].[approval_proposals] CHECK CONSTRAINT [FK_approval_proposals_approved_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_approval_proposals_created_by]') AND parent_object_id = OBJECT_ID(N'[maintenance].[approval_proposals]'))
ALTER TABLE [maintenance].[approval_proposals]  WITH CHECK ADD  CONSTRAINT [FK_approval_proposals_created_by] FOREIGN KEY([created_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_approval_proposals_created_by]') AND parent_object_id = OBJECT_ID(N'[maintenance].[approval_proposals]'))
ALTER TABLE [maintenance].[approval_proposals] CHECK CONSTRAINT [FK_approval_proposals_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_approval_proposals_die]') AND parent_object_id = OBJECT_ID(N'[maintenance].[approval_proposals]'))
ALTER TABLE [maintenance].[approval_proposals]  WITH CHECK ADD  CONSTRAINT [FK_approval_proposals_die] FOREIGN KEY([target_die_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_approval_proposals_die]') AND parent_object_id = OBJECT_ID(N'[maintenance].[approval_proposals]'))
ALTER TABLE [maintenance].[approval_proposals] CHECK CONSTRAINT [FK_approval_proposals_die]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_approval_proposals_machine]') AND parent_object_id = OBJECT_ID(N'[maintenance].[approval_proposals]'))
ALTER TABLE [maintenance].[approval_proposals]  WITH CHECK ADD  CONSTRAINT [FK_approval_proposals_machine] FOREIGN KEY([target_machine_id])
REFERENCES [master].[machines] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_approval_proposals_machine]') AND parent_object_id = OBJECT_ID(N'[maintenance].[approval_proposals]'))
ALTER TABLE [maintenance].[approval_proposals] CHECK CONSTRAINT [FK_approval_proposals_machine]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_approval_proposals_of]') AND parent_object_id = OBJECT_ID(N'[maintenance].[approval_proposals]'))
ALTER TABLE [maintenance].[approval_proposals]  WITH CHECK ADD  CONSTRAINT [FK_approval_proposals_of] FOREIGN KEY([source_of_id])
REFERENCES [maintenance].[manufacturing_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_approval_proposals_of]') AND parent_object_id = OBJECT_ID(N'[maintenance].[approval_proposals]'))
ALTER TABLE [maintenance].[approval_proposals] CHECK CONSTRAINT [FK_approval_proposals_of]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_approval_proposals_result_po]') AND parent_object_id = OBJECT_ID(N'[maintenance].[approval_proposals]'))
ALTER TABLE [maintenance].[approval_proposals]  WITH CHECK ADD  CONSTRAINT [FK_approval_proposals_result_po] FOREIGN KEY([result_po_id])
REFERENCES [procurement].[purchase_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_approval_proposals_result_po]') AND parent_object_id = OBJECT_ID(N'[maintenance].[approval_proposals]'))
ALTER TABLE [maintenance].[approval_proposals] CHECK CONSTRAINT [FK_approval_proposals_result_po]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_approval_proposals_result_wo]') AND parent_object_id = OBJECT_ID(N'[maintenance].[approval_proposals]'))
ALTER TABLE [maintenance].[approval_proposals]  WITH CHECK ADD  CONSTRAINT [FK_approval_proposals_result_wo] FOREIGN KEY([result_wo_id])
REFERENCES [maintenance].[work_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_approval_proposals_result_wo]') AND parent_object_id = OBJECT_ID(N'[maintenance].[approval_proposals]'))
ALTER TABLE [maintenance].[approval_proposals] CHECK CONSTRAINT [FK_approval_proposals_result_wo]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_approval_proposals_wo]') AND parent_object_id = OBJECT_ID(N'[maintenance].[approval_proposals]'))
ALTER TABLE [maintenance].[approval_proposals]  WITH CHECK ADD  CONSTRAINT [FK_approval_proposals_wo] FOREIGN KEY([source_wo_id])
REFERENCES [maintenance].[work_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_approval_proposals_wo]') AND parent_object_id = OBJECT_ID(N'[maintenance].[approval_proposals]'))
ALTER TABLE [maintenance].[approval_proposals] CHECK CONSTRAINT [FK_approval_proposals_wo]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_maintenance_approval_proposals_company]') AND parent_object_id = OBJECT_ID(N'[maintenance].[approval_proposals]'))
ALTER TABLE [maintenance].[approval_proposals]  WITH CHECK ADD  CONSTRAINT [FK_maintenance_approval_proposals_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_maintenance_approval_proposals_company]') AND parent_object_id = OBJECT_ID(N'[maintenance].[approval_proposals]'))
ALTER TABLE [maintenance].[approval_proposals] CHECK CONSTRAINT [FK_maintenance_approval_proposals_company]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CHK_maintenance_approval_proposals_estimated_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[maintenance].[approval_proposals]'))
ALTER TABLE [maintenance].[approval_proposals]  WITH CHECK ADD  CONSTRAINT [CHK_maintenance_approval_proposals_estimated_cost_eur_nn] CHECK  (([estimated_cost_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CHK_maintenance_approval_proposals_estimated_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[maintenance].[approval_proposals]'))
ALTER TABLE [maintenance].[approval_proposals] CHECK CONSTRAINT [CHK_maintenance_approval_proposals_estimated_cost_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CHK_maintenance_approval_proposals_estimated_quantity_nn]') AND parent_object_id = OBJECT_ID(N'[maintenance].[approval_proposals]'))
ALTER TABLE [maintenance].[approval_proposals]  WITH CHECK ADD  CONSTRAINT [CHK_maintenance_approval_proposals_estimated_quantity_nn] CHECK  (([estimated_quantity]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CHK_maintenance_approval_proposals_estimated_quantity_nn]') AND parent_object_id = OBJECT_ID(N'[maintenance].[approval_proposals]'))
ALTER TABLE [maintenance].[approval_proposals] CHECK CONSTRAINT [CHK_maintenance_approval_proposals_estimated_quantity_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_approval_proposals_color]') AND parent_object_id = OBJECT_ID(N'[maintenance].[approval_proposals]'))
ALTER TABLE [maintenance].[approval_proposals]  WITH CHECK ADD  CONSTRAINT [CK_approval_proposals_color] CHECK  (([urgency_color]='green' OR [urgency_color]='blue' OR [urgency_color]='yellow' OR [urgency_color]='red'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_approval_proposals_color]') AND parent_object_id = OBJECT_ID(N'[maintenance].[approval_proposals]'))
ALTER TABLE [maintenance].[approval_proposals] CHECK CONSTRAINT [CK_approval_proposals_color]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_approval_proposals_estimated_hours_nonneg]') AND parent_object_id = OBJECT_ID(N'[maintenance].[approval_proposals]'))
ALTER TABLE [maintenance].[approval_proposals]  WITH CHECK ADD  CONSTRAINT [CK_approval_proposals_estimated_hours_nonneg] CHECK  (([estimated_hours] IS NULL OR [estimated_hours]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_approval_proposals_estimated_hours_nonneg]') AND parent_object_id = OBJECT_ID(N'[maintenance].[approval_proposals]'))
ALTER TABLE [maintenance].[approval_proposals] CHECK CONSTRAINT [CK_approval_proposals_estimated_hours_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_approval_proposals_source]') AND parent_object_id = OBJECT_ID(N'[maintenance].[approval_proposals]'))
ALTER TABLE [maintenance].[approval_proposals]  WITH CHECK ADD  CONSTRAINT [CK_approval_proposals_source] CHECK  (([source_type]='auto_check_material' OR [source_type]='auto_check_stock' OR [source_type]='auto_check_troquel' OR [source_type]='manual'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_approval_proposals_source]') AND parent_object_id = OBJECT_ID(N'[maintenance].[approval_proposals]'))
ALTER TABLE [maintenance].[approval_proposals] CHECK CONSTRAINT [CK_approval_proposals_source]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_approval_proposals_status]') AND parent_object_id = OBJECT_ID(N'[maintenance].[approval_proposals]'))
ALTER TABLE [maintenance].[approval_proposals]  WITH CHECK ADD  CONSTRAINT [CK_approval_proposals_status] CHECK  (([status]='ejecutada' OR [status]='expirada' OR [status]='modificada' OR [status]='rechazada' OR [status]='aprobada' OR [status]='pendiente'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_approval_proposals_status]') AND parent_object_id = OBJECT_ID(N'[maintenance].[approval_proposals]'))
ALTER TABLE [maintenance].[approval_proposals] CHECK CONSTRAINT [CK_approval_proposals_status]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_approval_proposals_type]') AND parent_object_id = OBJECT_ID(N'[maintenance].[approval_proposals]'))
ALTER TABLE [maintenance].[approval_proposals]  WITH CHECK ADD  CONSTRAINT [CK_approval_proposals_type] CHECK  (([proposal_type]='ot_correctiva' OR [proposal_type]='orden_compra' OR [proposal_type]='ot_mecanizado' OR [proposal_type]='ot_mantenimiento'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_approval_proposals_type]') AND parent_object_id = OBJECT_ID(N'[maintenance].[approval_proposals]'))
ALTER TABLE [maintenance].[approval_proposals] CHECK CONSTRAINT [CK_approval_proposals_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[maintenance].[tr_approval_proposals_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [maintenance].[tr_approval_proposals_audit] ON [maintenance].[approval_proposals]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''approval_proposals'', @id, @op, SYSTEM_USER, N''maintenance'')
        END' 
GO
ALTER TABLE [maintenance].[approval_proposals] ENABLE TRIGGER [tr_approval_proposals_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[maintenance].[TR_approval_proposals_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [maintenance].[TR_approval_proposals_modified_at] ON [maintenance].[approval_proposals] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [maintenance].[approval_proposals] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [maintenance].[approval_proposals] ENABLE TRIGGER [TR_approval_proposals_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[maintenance].[trg_audit_maintenance_approval_proposals]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_maintenance_approval_proposals] ON [maintenance].[approval_proposals]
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
                    ''maintenance.approval_proposals'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [maintenance].[approval_proposals] ENABLE TRIGGER [trg_audit_maintenance_approval_proposals]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[spare_part_attachments]') AND type in (N'U'))
BEGIN
CREATE TABLE [maintenance].[spare_part_attachments](
	[id] [uniqueidentifier] NOT NULL,
	[spare_part_id] [uniqueidentifier] NOT NULL,
	[attachment_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[file_name] [nvarchar](255) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[file_hash] [char](64) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[storage_path] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[version] [int] NOT NULL,
	[is_current] [bit] NOT NULL,
	[uploaded_at] [datetime2](7) NOT NULL,
	[is_active] [bit] NOT NULL,
 CONSTRAINT [PK_spare_part_attachments] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF_spa_id]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_attachments] ADD  CONSTRAINT [DF_spa_id]  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF_spa_version]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_attachments] ADD  CONSTRAINT [DF_spa_version]  DEFAULT ((1)) FOR [version]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF_spa_iscurrent]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_attachments] ADD  CONSTRAINT [DF_spa_iscurrent]  DEFAULT ((1)) FOR [is_current]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF_spa_uploaded]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_attachments] ADD  CONSTRAINT [DF_spa_uploaded]  DEFAULT (getutcdate()) FOR [uploaded_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF_spa_isactive]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_attachments] ADD  CONSTRAINT [DF_spa_isactive]  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_spare_part_attachments_spare]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_attachments]'))
ALTER TABLE [maintenance].[spare_part_attachments]  WITH CHECK ADD  CONSTRAINT [FK_spare_part_attachments_spare] FOREIGN KEY([spare_part_id])
REFERENCES [maintenance].[spare_part_inventory] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_spare_part_attachments_spare]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_attachments]'))
ALTER TABLE [maintenance].[spare_part_attachments] CHECK CONSTRAINT [FK_spare_part_attachments_spare]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[maintenance].[TR_spare_part_attachments_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [maintenance].[TR_spare_part_attachments_audit] ON [maintenance].[spare_part_attachments] AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE maintenance.spare_part_inventory SET modified_at = GETUTCDATE()
    WHERE id IN (SELECT spare_part_id FROM inserted);
END;' 
GO
ALTER TABLE [maintenance].[spare_part_attachments] ENABLE TRIGGER [TR_spare_part_attachments_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[spare_part_cost_entries]') AND type in (N'U'))
BEGIN
CREATE TABLE [maintenance].[spare_part_cost_entries](
	[id] [uniqueidentifier] NOT NULL,
	[spare_id] [uniqueidentifier] NOT NULL,
	[cost_type] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[description] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[amount_eur] [decimal](10, 2) NOT NULL,
	[source_wo_id] [uniqueidentifier] NULL,
	[source_subcontract_id] [uniqueidentifier] NULL,
	[source_phase_id] [uniqueidentifier] NULL,
	[source_movement_id] [uniqueidentifier] NULL,
	[registered_at] [datetime2](7) NOT NULL,
	[registered_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
	[regrind_cycle] [int] NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [PK_spare_part_cost_entries] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[spare_part_cost_entries]') AND name = N'IX_spare_part_cost_entries_source_wo_id_fk')
CREATE NONCLUSTERED INDEX [IX_spare_part_cost_entries_source_wo_id_fk] ON [maintenance].[spare_part_cost_entries]
(
	[source_wo_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[spare_part_cost_entries]') AND name = N'IX_spce_spare')
CREATE NONCLUSTERED INDEX [IX_spce_spare] ON [maintenance].[spare_part_cost_entries]
(
	[spare_id] ASC
)
WHERE ([is_active]=(1))
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_part_c__id__1295540C]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_cost_entries] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__regis__13897845]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_cost_entries] ADD  DEFAULT (sysutcdatetime()) FOR [registered_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__is_ac__147D9C7E]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_cost_entries] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__creat__4C62CE45]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_cost_entries] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__modif__6FF7B9F3]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_cost_entries] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__is_de__116F5305]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_cost_entries] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_spare_part_cost_entries_source_wo_id]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_cost_entries]'))
ALTER TABLE [maintenance].[spare_part_cost_entries]  WITH CHECK ADD  CONSTRAINT [FK_spare_part_cost_entries_source_wo_id] FOREIGN KEY([source_wo_id])
REFERENCES [maintenance].[work_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_spare_part_cost_entries_source_wo_id]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_cost_entries]'))
ALTER TABLE [maintenance].[spare_part_cost_entries] CHECK CONSTRAINT [FK_spare_part_cost_entries_source_wo_id]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_spce_spare]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_cost_entries]'))
ALTER TABLE [maintenance].[spare_part_cost_entries]  WITH CHECK ADD  CONSTRAINT [FK_spce_spare] FOREIGN KEY([spare_id])
REFERENCES [maintenance].[spare_part_inventory] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_spce_spare]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_cost_entries]'))
ALTER TABLE [maintenance].[spare_part_cost_entries] CHECK CONSTRAINT [FK_spce_spare]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_cost_amount]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_cost_entries]'))
ALTER TABLE [maintenance].[spare_part_cost_entries]  WITH CHECK ADD  CONSTRAINT [CK_spare_cost_amount] CHECK  (([amount_eur]>(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_cost_amount]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_cost_entries]'))
ALTER TABLE [maintenance].[spare_part_cost_entries] CHECK CONSTRAINT [CK_spare_cost_amount]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_part_cost_entries_nonneg]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_cost_entries]'))
ALTER TABLE [maintenance].[spare_part_cost_entries]  WITH CHECK ADD  CONSTRAINT [CK_spare_part_cost_entries_nonneg] CHECK  (([amount_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_part_cost_entries_nonneg]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_cost_entries]'))
ALTER TABLE [maintenance].[spare_part_cost_entries] CHECK CONSTRAINT [CK_spare_part_cost_entries_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spce_type]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_cost_entries]'))
ALTER TABLE [maintenance].[spare_part_cost_entries]  WITH CHECK ADD  CONSTRAINT [CK_spce_type] CHECK  (([cost_type]='otro' OR [cost_type]='ajuste' OR [cost_type]='recubrimiento' OR [cost_type]='afilado' OR [cost_type]='subcontratacion' OR [cost_type]='mecanizado' OR [cost_type]='material'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spce_type]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_cost_entries]'))
ALTER TABLE [maintenance].[spare_part_cost_entries] CHECK CONSTRAINT [CK_spce_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[maintenance].[tr_spare_part_cost_entries_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [maintenance].[tr_spare_part_cost_entries_audit] ON [maintenance].[spare_part_cost_entries]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''spare_part_cost_entries'', @id, @op, SYSTEM_USER, N''maintenance'')
        END' 
GO
ALTER TABLE [maintenance].[spare_part_cost_entries] ENABLE TRIGGER [tr_spare_part_cost_entries_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[maintenance].[TR_spare_part_cost_entries_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [maintenance].[TR_spare_part_cost_entries_modified_at] ON [maintenance].[spare_part_cost_entries] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [maintenance].[spare_part_cost_entries] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [maintenance].[spare_part_cost_entries] ENABLE TRIGGER [TR_spare_part_cost_entries_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[maintenance].[trg_audit_maintenance_spare_part_cost_entries]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_maintenance_spare_part_cost_entries] ON [maintenance].[spare_part_cost_entries]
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
                    ''maintenance.spare_part_cost_entries'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [maintenance].[spare_part_cost_entries] ENABLE TRIGGER [trg_audit_maintenance_spare_part_cost_entries]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[spare_part_locations]') AND type in (N'U'))
BEGIN
CREATE TABLE [maintenance].[spare_part_locations](
	[id] [uniqueidentifier] NOT NULL,
	[location_code] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[zone] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[shelf] [varchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[level_code] [varchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[position_code] [varchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[description] [nvarchar](200) COLLATE Modern_Spanish_CI_AS NULL,
	[max_capacity] [int] NULL,
	[is_active] [bit] NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[is_demo_data] [bit] NOT NULL,
PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_spare_part_locations_code] UNIQUE NONCLUSTERED 
(
	[location_code] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_part_l__id__251E189B]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_locations] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__is_ac__26123CD4]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_locations] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__creat__60FDF878]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_locations] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__modif__39669F18]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_locations] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__is_de__13579B77]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_locations] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_part_locations_zone]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_locations]'))
ALTER TABLE [maintenance].[spare_part_locations]  WITH CHECK ADD  CONSTRAINT [CK_spare_part_locations_zone] CHECK  (([zone]='zona_cuarentena' OR [zone]='zona_expedicion' OR [zone]='zona_metrologia' OR [zone]='zona_afilado' OR [zone]='estanteria_planta' OR [zone]='armario_matriceria' OR [zone]='armario_taller' OR [zone]='almacen_general'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_part_locations_zone]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_locations]'))
ALTER TABLE [maintenance].[spare_part_locations] CHECK CONSTRAINT [CK_spare_part_locations_zone]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[maintenance].[tr_spare_part_locations_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [maintenance].[tr_spare_part_locations_audit] ON [maintenance].[spare_part_locations]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''spare_part_locations'', @id, @op, SYSTEM_USER, N''maintenance'')
        END' 
GO
ALTER TABLE [maintenance].[spare_part_locations] ENABLE TRIGGER [tr_spare_part_locations_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[maintenance].[TR_spare_part_locations_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [maintenance].[TR_spare_part_locations_modified_at] ON [maintenance].[spare_part_locations] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [maintenance].[spare_part_locations] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [maintenance].[spare_part_locations] ENABLE TRIGGER [TR_spare_part_locations_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[maintenance].[trg_audit_maintenance_spare_part_locations]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_maintenance_spare_part_locations] ON [maintenance].[spare_part_locations]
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
                    ''maintenance.spare_part_locations'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [maintenance].[spare_part_locations] ENABLE TRIGGER [trg_audit_maintenance_spare_part_locations]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[spare_part_lot_traceability]') AND type in (N'U'))
BEGIN
CREATE TABLE [maintenance].[spare_part_lot_traceability](
	[lot_trace_id] [uniqueidentifier] NOT NULL,
	[fifo_position] [bigint] NOT NULL,
	[spare_part_id] [uniqueidentifier] NOT NULL,
	[customer_id] [uniqueidentifier] NULL,
	[production_lot] [nvarchar](80) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[customer_po_number] [nvarchar](80) COLLATE Modern_Spanish_CI_AS NULL,
	[shipped_at] [datetime2](7) NOT NULL,
	[quantity_shipped] [int] NOT NULL,
	[ship_doc_id] [uniqueidentifier] NULL,
	[hash_chain] [varbinary](32) NULL,
	[audit_ledger_id] [bigint] NULL,
	[ship_address_country] [nvarchar](2) COLLATE Modern_Spanish_CI_AS NULL,
	[ship_carrier] [nvarchar](80) COLLATE Modern_Spanish_CI_AS NULL,
	[ship_tracking_ref] [nvarchar](120) COLLATE Modern_Spanish_CI_AS NULL,
	[returned_at] [datetime2](7) NULL,
	[returned_reason] [nvarchar](400) COLLATE Modern_Spanish_CI_AS NULL,
	[rma_id] [uniqueidentifier] NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[department_id] [uniqueidentifier] NULL,
	[is_demo_data] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](128) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](128) COLLATE Modern_Spanish_CI_AS NULL,
	[material_lot_id] [uniqueidentifier] NULL,
 CONSTRAINT [PK_spare_part_lot_traceability] PRIMARY KEY CLUSTERED 
(
	[lot_trace_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [UQ_sptl_fifo] UNIQUE NONCLUSTERED 
(
	[fifo_position] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[spare_part_lot_traceability]') AND name = N'IX_spare_part_traceability_material_lot_id')
CREATE NONCLUSTERED INDEX [IX_spare_part_traceability_material_lot_id] ON [maintenance].[spare_part_lot_traceability]
(
	[material_lot_id] ASC
)
INCLUDE([spare_part_id],[production_lot]) 
WHERE ([material_lot_id] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[spare_part_lot_traceability]') AND name = N'IX_sptl_audit_ledger')
CREATE NONCLUSTERED INDEX [IX_sptl_audit_ledger] ON [maintenance].[spare_part_lot_traceability]
(
	[audit_ledger_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[spare_part_lot_traceability]') AND name = N'IX_sptl_company_dept')
CREATE NONCLUSTERED INDEX [IX_sptl_company_dept] ON [maintenance].[spare_part_lot_traceability]
(
	[company_id] ASC,
	[department_id] ASC,
	[is_demo_data] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[spare_part_lot_traceability]') AND name = N'IX_sptl_customer')
CREATE NONCLUSTERED INDEX [IX_sptl_customer] ON [maintenance].[spare_part_lot_traceability]
(
	[customer_id] ASC,
	[shipped_at] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[spare_part_lot_traceability]') AND name = N'IX_sptl_production_lot')
CREATE NONCLUSTERED INDEX [IX_sptl_production_lot] ON [maintenance].[spare_part_lot_traceability]
(
	[production_lot] ASC,
	[shipped_at] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[spare_part_lot_traceability]') AND name = N'IX_sptl_returns')
CREATE NONCLUSTERED INDEX [IX_sptl_returns] ON [maintenance].[spare_part_lot_traceability]
(
	[returned_at] ASC
)
WHERE ([returned_at] IS NOT NULL)
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[spare_part_lot_traceability]') AND name = N'IX_sptl_spare_shipped')
CREATE NONCLUSTERED INDEX [IX_sptl_spare_shipped] ON [maintenance].[spare_part_lot_traceability]
(
	[spare_part_id] ASC,
	[shipped_at] ASC
)
INCLUDE([production_lot],[quantity_shipped],[customer_id]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__lot_t__5D10995F]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_lot_traceability] ADD  DEFAULT (newsequentialid()) FOR [lot_trace_id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__shipp__5E04BD98]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_lot_traceability] ADD  DEFAULT (sysutcdatetime()) FOR [shipped_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__is_de__5EF8E1D1]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_lot_traceability] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__creat__5FED060A]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_lot_traceability] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__creat__60E12A43]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_lot_traceability] ADD  DEFAULT (suser_sname()) FOR [created_by]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_spare_part_traceability_material_lot]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_lot_traceability]'))
ALTER TABLE [maintenance].[spare_part_lot_traceability]  WITH CHECK ADD  CONSTRAINT [FK_spare_part_traceability_material_lot] FOREIGN KEY([material_lot_id])
REFERENCES [engineering].[raw_material_lots] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_spare_part_traceability_material_lot]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_lot_traceability]'))
ALTER TABLE [maintenance].[spare_part_lot_traceability] CHECK CONSTRAINT [FK_spare_part_traceability_material_lot]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_sptl_spare_part]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_lot_traceability]'))
ALTER TABLE [maintenance].[spare_part_lot_traceability]  WITH CHECK ADD  CONSTRAINT [FK_sptl_spare_part] FOREIGN KEY([spare_part_id])
REFERENCES [maintenance].[spare_part_inventory] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_sptl_spare_part]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_lot_traceability]'))
ALTER TABLE [maintenance].[spare_part_lot_traceability] CHECK CONSTRAINT [FK_sptl_spare_part]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[maintenance].[trg_audit_maintenance_spare_part_lot_traceability]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [maintenance].[trg_audit_maintenance_spare_part_lot_traceability] ON [maintenance].[spare_part_lot_traceability]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''maintenance.spare_part_lot_traceability'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [maintenance].[spare_part_lot_traceability] ENABLE TRIGGER [trg_audit_maintenance_spare_part_lot_traceability]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[spare_part_minimum_stock]') AND type in (N'U'))
BEGIN
CREATE TABLE [maintenance].[spare_part_minimum_stock](
	[id] [uniqueidentifier] NOT NULL,
	[component_def_id] [uniqueidentifier] NOT NULL,
	[die_id] [uniqueidentifier] NULL,
	[minimum_qty] [int] NOT NULL,
	[reorder_qty] [int] NOT NULL,
	[criticality] [varchar](10) COLLATE Modern_Spanish_CI_AS NULL,
	[lead_time_days] [int] NULL,
	[last_reviewed_at] [datetime2](7) NULL,
	[is_active] [bit] NULL,
	[created_at] [datetime2](7) NOT NULL,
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
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[spare_part_minimum_stock]') AND name = N'IX_spare_min_stock_component')
CREATE NONCLUSTERED INDEX [IX_spare_min_stock_component] ON [maintenance].[spare_part_minimum_stock]
(
	[component_def_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[spare_part_minimum_stock]') AND name = N'IX_spare_part_minimum_stock_die_id_fk')
CREATE NONCLUSTERED INDEX [IX_spare_part_minimum_stock_die_id_fk] ON [maintenance].[spare_part_minimum_stock]
(
	[die_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_part_m__id__43A29FBB]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_minimum_stock] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__minim__4496C3F4]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_minimum_stock] ADD  DEFAULT ((1)) FOR [minimum_qty]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__reord__458AE82D]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_minimum_stock] ADD  DEFAULT ((2)) FOR [reorder_qty]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__criti__467F0C66]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_minimum_stock] ADD  DEFAULT ('normal') FOR [criticality]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__is_ac__4773309F]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_minimum_stock] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__creat__61F21CB1]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_minimum_stock] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__modif__29EF515E]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_minimum_stock] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_par__is_de__144BBFB0]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_part_minimum_stock] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_spare_min_stock_component]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_minimum_stock]'))
ALTER TABLE [maintenance].[spare_part_minimum_stock]  WITH CHECK ADD  CONSTRAINT [FK_spare_min_stock_component] FOREIGN KEY([component_def_id])
REFERENCES [engineering].[die_components] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_spare_min_stock_component]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_minimum_stock]'))
ALTER TABLE [maintenance].[spare_part_minimum_stock] CHECK CONSTRAINT [FK_spare_min_stock_component]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_spare_part_minimum_stock_die_id_to_dies]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_minimum_stock]'))
ALTER TABLE [maintenance].[spare_part_minimum_stock]  WITH CHECK ADD  CONSTRAINT [FK_spare_part_minimum_stock_die_id_to_dies] FOREIGN KEY([die_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_spare_part_minimum_stock_die_id_to_dies]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_minimum_stock]'))
ALTER TABLE [maintenance].[spare_part_minimum_stock] CHECK CONSTRAINT [FK_spare_part_minimum_stock_die_id_to_dies]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_sp_min_stock_positive]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_minimum_stock]'))
ALTER TABLE [maintenance].[spare_part_minimum_stock]  WITH CHECK ADD  CONSTRAINT [CK_sp_min_stock_positive] CHECK  (([minimum_qty]>(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_sp_min_stock_positive]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_minimum_stock]'))
ALTER TABLE [maintenance].[spare_part_minimum_stock] CHECK CONSTRAINT [CK_sp_min_stock_positive]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_min_stock_criticality]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_minimum_stock]'))
ALTER TABLE [maintenance].[spare_part_minimum_stock]  WITH CHECK ADD  CONSTRAINT [CK_spare_min_stock_criticality] CHECK  (([criticality]='critica' OR [criticality]='alta' OR [criticality]='normal'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_min_stock_criticality]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_minimum_stock]'))
ALTER TABLE [maintenance].[spare_part_minimum_stock] CHECK CONSTRAINT [CK_spare_min_stock_criticality]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_part_minimum_stock_lead_time_days_nonneg]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_minimum_stock]'))
ALTER TABLE [maintenance].[spare_part_minimum_stock]  WITH CHECK ADD  CONSTRAINT [CK_spare_part_minimum_stock_lead_time_days_nonneg] CHECK  (([lead_time_days] IS NULL OR [lead_time_days]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_part_minimum_stock_lead_time_days_nonneg]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_part_minimum_stock]'))
ALTER TABLE [maintenance].[spare_part_minimum_stock] CHECK CONSTRAINT [CK_spare_part_minimum_stock_lead_time_days_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[maintenance].[tr_spare_part_minimum_stock_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [maintenance].[tr_spare_part_minimum_stock_audit] ON [maintenance].[spare_part_minimum_stock]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''spare_part_minimum_stock'', @id, @op, SYSTEM_USER, N''maintenance'')
        END' 
GO
ALTER TABLE [maintenance].[spare_part_minimum_stock] ENABLE TRIGGER [tr_spare_part_minimum_stock_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[maintenance].[TR_spare_part_minimum_stock_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [maintenance].[TR_spare_part_minimum_stock_modified_at] ON [maintenance].[spare_part_minimum_stock] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [maintenance].[spare_part_minimum_stock] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [maintenance].[spare_part_minimum_stock] ENABLE TRIGGER [TR_spare_part_minimum_stock_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[maintenance].[trg_audit_maintenance_spare_part_minimum_stock]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_maintenance_spare_part_minimum_stock] ON [maintenance].[spare_part_minimum_stock]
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
                    ''maintenance.spare_part_minimum_stock'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [maintenance].[spare_part_minimum_stock] ENABLE TRIGGER [trg_audit_maintenance_spare_part_minimum_stock]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[spare_obsolescence_reviews]') AND type in (N'U'))
BEGIN
CREATE TABLE [maintenance].[spare_obsolescence_reviews](
	[id] [uniqueidentifier] NOT NULL,
	[spare_id] [uniqueidentifier] NOT NULL,
	[component_def_id] [uniqueidentifier] NULL,
	[die_id] [uniqueidentifier] NULL,
	[review_date] [date] NOT NULL,
	[months_without_movement] [int] NOT NULL,
	[die_is_active] [bit] NOT NULL,
	[die_has_active_orders] [bit] NOT NULL,
	[stock_value_eur] [decimal](12, 2) NOT NULL,
	[decision] [varchar](30) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[decision_reason] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[decided_by] [nvarchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[decided_at] [datetime2](7) NULL,
	[provision_pct] [decimal](5, 2) NULL,
	[provision_eur] [decimal](12, 2) NULL,
	[is_active] [bit] NOT NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [nvarchar](256) COLLATE Modern_Spanish_CI_AS NULL,
PRIMARY KEY NONCLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[spare_obsolescence_reviews]') AND name = N'IX_obsol_date')
CREATE CLUSTERED INDEX [IX_obsol_date] ON [maintenance].[spare_obsolescence_reviews]
(
	[review_date] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[spare_obsolescence_reviews]') AND name = N'IX_obsol_pending')
CREATE NONCLUSTERED INDEX [IX_obsol_pending] ON [maintenance].[spare_obsolescence_reviews]
(
	[decision] ASC
)
WHERE ([decision]='pending')
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[spare_obsolescence_reviews]') AND name = N'IX_obsol_spare')
CREATE NONCLUSTERED INDEX [IX_obsol_spare] ON [maintenance].[spare_obsolescence_reviews]
(
	[spare_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[spare_obsolescence_reviews]') AND name = N'IX_spare_obsolescence_reviews_component_def_id_fk')
CREATE NONCLUSTERED INDEX [IX_spare_obsolescence_reviews_component_def_id_fk] ON [maintenance].[spare_obsolescence_reviews]
(
	[component_def_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[spare_obsolescence_reviews]') AND name = N'IX_spare_obsolescence_reviews_die_id_fk')
CREATE NONCLUSTERED INDEX [IX_spare_obsolescence_reviews_die_id_fk] ON [maintenance].[spare_obsolescence_reviews]
(
	[die_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_obsole__id__389BCCBA]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_obsolescence_reviews] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_obs__revie__3A84152C]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_obsolescence_reviews] ADD  DEFAULT (getdate()) FOR [review_date]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_obs__die_h__3B783965]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_obsolescence_reviews] ADD  DEFAULT ((0)) FOR [die_has_active_orders]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_obs__stock__3C6C5D9E]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_obsolescence_reviews] ADD  DEFAULT ((0)) FOR [stock_value_eur]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_obs__decis__3D6081D7]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_obsolescence_reviews] ADD  DEFAULT ('pending') FOR [decision]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_obs__provi__3E54A610]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_obsolescence_reviews] ADD  DEFAULT ((0)) FOR [provision_pct]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_obs__provi__3F48CA49]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_obsolescence_reviews] ADD  DEFAULT ((0)) FOR [provision_eur]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_obs__is_ac__403CEE82]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_obsolescence_reviews] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_obs__creat__413112BB]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_obsolescence_reviews] ADD  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__spare_obs__modif__7B346275]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[spare_obsolescence_reviews] ADD  DEFAULT (sysutcdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK__spare_obs__spare__398FF0F3]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_obsolescence_reviews]'))
ALTER TABLE [maintenance].[spare_obsolescence_reviews]  WITH CHECK ADD FOREIGN KEY([spare_id])
REFERENCES [maintenance].[spare_part_inventory] ([id])
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_spare_obsolescence_reviews_component_def_id_to_die_components]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_obsolescence_reviews]'))
ALTER TABLE [maintenance].[spare_obsolescence_reviews]  WITH CHECK ADD  CONSTRAINT [FK_spare_obsolescence_reviews_component_def_id_to_die_components] FOREIGN KEY([component_def_id])
REFERENCES [engineering].[die_components] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_spare_obsolescence_reviews_component_def_id_to_die_components]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_obsolescence_reviews]'))
ALTER TABLE [maintenance].[spare_obsolescence_reviews] CHECK CONSTRAINT [FK_spare_obsolescence_reviews_component_def_id_to_die_components]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_spare_obsolescence_reviews_die_id_to_dies]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_obsolescence_reviews]'))
ALTER TABLE [maintenance].[spare_obsolescence_reviews]  WITH CHECK ADD  CONSTRAINT [FK_spare_obsolescence_reviews_die_id_to_dies] FOREIGN KEY([die_id])
REFERENCES [engineering].[dies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_spare_obsolescence_reviews_die_id_to_dies]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_obsolescence_reviews]'))
ALTER TABLE [maintenance].[spare_obsolescence_reviews] CHECK CONSTRAINT [FK_spare_obsolescence_reviews_die_id_to_dies]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_obsol_decision]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_obsolescence_reviews]'))
ALTER TABLE [maintenance].[spare_obsolescence_reviews]  WITH CHECK ADD  CONSTRAINT [CK_obsol_decision] CHECK  (([decision]='transfer' OR [decision]='sell' OR [decision]='scrap' OR [decision]='provision_100' OR [decision]='provision_50' OR [decision]='keep' OR [decision]='pending'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_obsol_decision]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_obsolescence_reviews]'))
ALTER TABLE [maintenance].[spare_obsolescence_reviews] CHECK CONSTRAINT [CK_obsol_decision]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_obsolescence_reviews_provision_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_obsolescence_reviews]'))
ALTER TABLE [maintenance].[spare_obsolescence_reviews]  WITH CHECK ADD  CONSTRAINT [CK_spare_obsolescence_reviews_provision_eur_nonneg] CHECK  (([provision_eur] IS NULL OR [provision_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_obsolescence_reviews_provision_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_obsolescence_reviews]'))
ALTER TABLE [maintenance].[spare_obsolescence_reviews] CHECK CONSTRAINT [CK_spare_obsolescence_reviews_provision_eur_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_obsolescence_reviews_provision_pct_pct]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_obsolescence_reviews]'))
ALTER TABLE [maintenance].[spare_obsolescence_reviews]  WITH CHECK ADD  CONSTRAINT [CK_spare_obsolescence_reviews_provision_pct_pct] CHECK  (([provision_pct] IS NULL OR [provision_pct]>=(0) AND [provision_pct]<=(100)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_obsolescence_reviews_provision_pct_pct]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_obsolescence_reviews]'))
ALTER TABLE [maintenance].[spare_obsolescence_reviews] CHECK CONSTRAINT [CK_spare_obsolescence_reviews_provision_pct_pct]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_obsolescence_reviews_stock_value_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_obsolescence_reviews]'))
ALTER TABLE [maintenance].[spare_obsolescence_reviews]  WITH CHECK ADD  CONSTRAINT [CK_spare_obsolescence_reviews_stock_value_eur_nonneg] CHECK  (([stock_value_eur] IS NULL OR [stock_value_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_spare_obsolescence_reviews_stock_value_eur_nonneg]') AND parent_object_id = OBJECT_ID(N'[maintenance].[spare_obsolescence_reviews]'))
ALTER TABLE [maintenance].[spare_obsolescence_reviews] CHECK CONSTRAINT [CK_spare_obsolescence_reviews_stock_value_eur_nonneg]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[maintenance].[tr_spare_obsolescence_reviews_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [maintenance].[tr_spare_obsolescence_reviews_audit] ON [maintenance].[spare_obsolescence_reviews]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''spare_obsolescence_reviews'', @id, @op, SYSTEM_USER, N''maintenance'')
        END' 
GO
ALTER TABLE [maintenance].[spare_obsolescence_reviews] ENABLE TRIGGER [tr_spare_obsolescence_reviews_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[maintenance].[TR_spare_obsolescence_reviews_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [maintenance].[TR_spare_obsolescence_reviews_modified_at] ON [maintenance].[spare_obsolescence_reviews] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [maintenance].[spare_obsolescence_reviews] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [maintenance].[spare_obsolescence_reviews] ENABLE TRIGGER [TR_spare_obsolescence_reviews_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[maintenance].[trg_audit_maintenance_spare_obsolescence_reviews]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_maintenance_spare_obsolescence_reviews] ON [maintenance].[spare_obsolescence_reviews]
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
                    ''maintenance.spare_obsolescence_reviews'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [maintenance].[spare_obsolescence_reviews] ENABLE TRIGGER [trg_audit_maintenance_spare_obsolescence_reviews]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[stock_levels]') AND type in (N'U'))
BEGIN
CREATE TABLE [maintenance].[stock_levels](
	[id] [uniqueidentifier] NOT NULL,
	[component_def_id] [uniqueidentifier] NOT NULL,
	[location_id] [uniqueidentifier] NOT NULL,
	[current_quantity] [int] NOT NULL,
	[reserved_quantity] [int] NOT NULL,
	[available_quantity]  AS ([current_quantity]-[reserved_quantity]) PERSISTED,
	[last_movement_at] [datetime2](3) NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[modified_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
	[SysStartTime] [datetime2](7) GENERATED ALWAYS AS ROW START NOT NULL,
	[SysEndTime] [datetime2](7) GENERATED ALWAYS AS ROW END NOT NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[is_demo_data] [bit] NOT NULL,
	[on_order_quantity] [decimal](18, 3) NOT NULL,
 CONSTRAINT [pk_stock_levels] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
 CONSTRAINT [uq_stock_levels] UNIQUE NONCLUSTERED 
(
	[component_def_id] ASC,
	[location_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY],
	PERIOD FOR SYSTEM_TIME ([SysStartTime], [SysEndTime])
) ON [PRIMARY]
WITH
(
SYSTEM_VERSIONING = ON (HISTORY_TABLE = [maintenance].[stock_levels_History])
)
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[stock_levels]') AND name = N'ix_stock_levels_comp_def_id')
CREATE NONCLUSTERED INDEX [ix_stock_levels_comp_def_id] ON [maintenance].[stock_levels]
(
	[component_def_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[stock_levels]') AND name = N'ix_stock_levels_company_id')
CREATE NONCLUSTERED INDEX [ix_stock_levels_company_id] ON [maintenance].[stock_levels]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[stock_levels]') AND name = N'IX_stock_levels_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_stock_levels_created_by_fk] ON [maintenance].[stock_levels]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[stock_levels]') AND name = N'ix_stock_levels_location_id')
CREATE NONCLUSTERED INDEX [ix_stock_levels_location_id] ON [maintenance].[stock_levels]
(
	[location_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__stock_levels__id__42ACE4D4]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[stock_levels] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__stock_lev__curre__43A1090D]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[stock_levels] ADD  DEFAULT ((0)) FOR [current_quantity]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__stock_lev__reser__44952D46]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[stock_levels] ADD  DEFAULT ((0)) FOR [reserved_quantity]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__stock_lev__creat__4589517F]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[stock_levels] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__stock_lev__modif__467D75B8]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[stock_levels] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__stock_lev__is_ac__477199F1]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[stock_levels] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF_sl_SysStart]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[stock_levels] ADD  CONSTRAINT [DF_sl_SysStart]  DEFAULT (sysutcdatetime()) FOR [SysStartTime]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF_sl_SysEnd]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[stock_levels] ADD  CONSTRAINT [DF_sl_SysEnd]  DEFAULT (CONVERT([datetime2],'9999-12-31 23:59:59.9999999')) FOR [SysEndTime]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__stock_lev__is_de__17282C5B]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[stock_levels] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF_stock_levels_on_order]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[stock_levels] ADD  CONSTRAINT [DF_stock_levels_on_order]  DEFAULT ((0)) FOR [on_order_quantity]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_maintenance_stock_levels_company]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_levels]'))
ALTER TABLE [maintenance].[stock_levels]  WITH CHECK ADD  CONSTRAINT [FK_maintenance_stock_levels_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_maintenance_stock_levels_company]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_levels]'))
ALTER TABLE [maintenance].[stock_levels] CHECK CONSTRAINT [FK_maintenance_stock_levels_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[fk_stock_levels_comp_def]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_levels]'))
ALTER TABLE [maintenance].[stock_levels]  WITH CHECK ADD  CONSTRAINT [fk_stock_levels_comp_def] FOREIGN KEY([component_def_id])
REFERENCES [engineering].[die_components] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[fk_stock_levels_comp_def]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_levels]'))
ALTER TABLE [maintenance].[stock_levels] CHECK CONSTRAINT [fk_stock_levels_comp_def]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_stock_levels_created_by]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_levels]'))
ALTER TABLE [maintenance].[stock_levels]  WITH CHECK ADD  CONSTRAINT [FK_stock_levels_created_by] FOREIGN KEY([created_by])
REFERENCES [dome_iam].[users] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_stock_levels_created_by]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_levels]'))
ALTER TABLE [maintenance].[stock_levels] CHECK CONSTRAINT [FK_stock_levels_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[fk_stock_levels_location]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_levels]'))
ALTER TABLE [maintenance].[stock_levels]  WITH CHECK ADD  CONSTRAINT [fk_stock_levels_location] FOREIGN KEY([location_id])
REFERENCES [master].[locations] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[fk_stock_levels_location]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_levels]'))
ALTER TABLE [maintenance].[stock_levels] CHECK CONSTRAINT [fk_stock_levels_location]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_stock_levels_current_qty_nonneg]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_levels]'))
ALTER TABLE [maintenance].[stock_levels]  WITH CHECK ADD  CONSTRAINT [CK_stock_levels_current_qty_nonneg] CHECK  (([current_quantity]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_stock_levels_current_qty_nonneg]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_levels]'))
ALTER TABLE [maintenance].[stock_levels] CHECK CONSTRAINT [CK_stock_levels_current_qty_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[ck_stock_levels_current_qty_positive]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_levels]'))
ALTER TABLE [maintenance].[stock_levels]  WITH CHECK ADD  CONSTRAINT [ck_stock_levels_current_qty_positive] CHECK  (([current_quantity]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[ck_stock_levels_current_qty_positive]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_levels]'))
ALTER TABLE [maintenance].[stock_levels] CHECK CONSTRAINT [ck_stock_levels_current_qty_positive]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_stock_levels_qty]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_levels]'))
ALTER TABLE [maintenance].[stock_levels]  WITH CHECK ADD  CONSTRAINT [CK_stock_levels_qty] CHECK  (([current_quantity]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_stock_levels_qty]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_levels]'))
ALTER TABLE [maintenance].[stock_levels] CHECK CONSTRAINT [CK_stock_levels_qty]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_stock_levels_reserved_le_current]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_levels]'))
ALTER TABLE [maintenance].[stock_levels]  WITH CHECK ADD  CONSTRAINT [CK_stock_levels_reserved_le_current] CHECK  (([reserved_quantity]<=[current_quantity]))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_stock_levels_reserved_le_current]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_levels]'))
ALTER TABLE [maintenance].[stock_levels] CHECK CONSTRAINT [CK_stock_levels_reserved_le_current]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_stock_levels_reserved_qty_nonneg]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_levels]'))
ALTER TABLE [maintenance].[stock_levels]  WITH CHECK ADD  CONSTRAINT [CK_stock_levels_reserved_qty_nonneg] CHECK  (([reserved_quantity]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_stock_levels_reserved_qty_nonneg]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_levels]'))
ALTER TABLE [maintenance].[stock_levels] CHECK CONSTRAINT [CK_stock_levels_reserved_qty_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[ck_stock_levels_reserved_qty_positive]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_levels]'))
ALTER TABLE [maintenance].[stock_levels]  WITH CHECK ADD  CONSTRAINT [ck_stock_levels_reserved_qty_positive] CHECK  (([reserved_quantity]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[ck_stock_levels_reserved_qty_positive]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_levels]'))
ALTER TABLE [maintenance].[stock_levels] CHECK CONSTRAINT [ck_stock_levels_reserved_qty_positive]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[maintenance].[tr_stock_levels_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [maintenance].[tr_stock_levels_audit] ON [maintenance].[stock_levels]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''stock_levels'', @id, @op, SYSTEM_USER, N''maintenance'')
        END' 
GO
ALTER TABLE [maintenance].[stock_levels] ENABLE TRIGGER [tr_stock_levels_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[maintenance].[trg_audit_maintenance_stock_levels]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_maintenance_stock_levels] ON [maintenance].[stock_levels]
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
                    ''maintenance.stock_levels'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [maintenance].[stock_levels] ENABLE TRIGGER [trg_audit_maintenance_stock_levels]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[stock_movements]') AND type in (N'U'))
BEGIN
CREATE TABLE [maintenance].[stock_movements](
	[id] [uniqueidentifier] NOT NULL,
	[component_def_id] [uniqueidentifier] NOT NULL,
	[component_instance_id] [uniqueidentifier] NULL,
	[movement_type] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[quantity] [int] NOT NULL,
	[from_location_id] [uniqueidentifier] NULL,
	[to_location_id] [uniqueidentifier] NULL,
	[reference_document] [varchar](100) COLLATE Modern_Spanish_CI_AS NULL,
	[unit_cost_eur] [decimal](12, 4) NULL,
	[performed_by] [uniqueidentifier] NOT NULL,
	[created_at] [datetime2](3) NOT NULL,
	[created_by] [uniqueidentifier] NULL,
	[modified_at] [datetime2](3) NOT NULL,
	[modified_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
	[integrity_hash] [varbinary](32) NULL,
	[of_id] [uniqueidentifier] NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[row_id] [bigint] IDENTITY(1,1) NOT NULL,
	[lot_id] [uniqueidentifier] NULL,
	[work_order_id] [uniqueidentifier] NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [pk_stock_movements] PRIMARY KEY NONCLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[stock_movements]') AND name = N'cx_stock_movements_rowid')
CREATE CLUSTERED INDEX [cx_stock_movements_rowid] ON [maintenance].[stock_movements]
(
	[row_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[stock_movements]') AND name = N'ix_stock_movements_comp_def_id')
CREATE NONCLUSTERED INDEX [ix_stock_movements_comp_def_id] ON [maintenance].[stock_movements]
(
	[component_def_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[stock_movements]') AND name = N'ix_stock_movements_company_id')
CREATE NONCLUSTERED INDEX [ix_stock_movements_company_id] ON [maintenance].[stock_movements]
(
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[stock_movements]') AND name = N'ix_stock_movements_component_created')
CREATE NONCLUSTERED INDEX [ix_stock_movements_component_created] ON [maintenance].[stock_movements]
(
	[component_def_id] ASC,
	[created_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[stock_movements]') AND name = N'IX_stock_movements_created_by_fk')
CREATE NONCLUSTERED INDEX [IX_stock_movements_created_by_fk] ON [maintenance].[stock_movements]
(
	[created_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[stock_movements]') AND name = N'IX_stock_movements_from_location_id')
CREATE NONCLUSTERED INDEX [IX_stock_movements_from_location_id] ON [maintenance].[stock_movements]
(
	[from_location_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[stock_movements]') AND name = N'ix_stock_movements_instance_id')
CREATE NONCLUSTERED INDEX [ix_stock_movements_instance_id] ON [maintenance].[stock_movements]
(
	[component_instance_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[stock_movements]') AND name = N'ix_stock_movements_of_id')
CREATE NONCLUSTERED INDEX [ix_stock_movements_of_id] ON [maintenance].[stock_movements]
(
	[of_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[stock_movements]') AND name = N'ix_stock_movements_performed_by')
CREATE NONCLUSTERED INDEX [ix_stock_movements_performed_by] ON [maintenance].[stock_movements]
(
	[performed_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[stock_movements]') AND name = N'ix_stock_movements_temporal')
CREATE NONCLUSTERED INDEX [ix_stock_movements_temporal] ON [maintenance].[stock_movements]
(
	[movement_type] ASC,
	[component_def_id] ASC,
	[quantity] ASC,
	[created_at] ASC,
	[company_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[stock_movements]') AND name = N'IX_stock_movements_to_location_id')
CREATE NONCLUSTERED INDEX [IX_stock_movements_to_location_id] ON [maintenance].[stock_movements]
(
	[to_location_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[stock_movements]') AND name = N'ix_stock_movements_type')
CREATE NONCLUSTERED INDEX [ix_stock_movements_type] ON [maintenance].[stock_movements]
(
	[movement_type] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[stock_movements]') AND name = N'ix_stock_movements_type_created')
CREATE NONCLUSTERED INDEX [ix_stock_movements_type_created] ON [maintenance].[stock_movements]
(
	[movement_type] ASC,
	[created_at] DESC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__stock_moveme__id__3552E9B6]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[stock_movements] ADD  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__stock_mov__creat__36470DEF]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[stock_movements] ADD  DEFAULT (sysdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__stock_mov__modif__373B3228]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[stock_movements] ADD  DEFAULT (sysdatetime()) FOR [modified_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__stock_mov__is_ac__382F5661]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[stock_movements] ADD  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF__stock_mov__is_de__181C5094]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[stock_movements] ADD  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_maintenance_stock_movements_company]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_movements]'))
ALTER TABLE [maintenance].[stock_movements]  WITH CHECK ADD  CONSTRAINT [FK_maintenance_stock_movements_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_maintenance_stock_movements_company]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_movements]'))
ALTER TABLE [maintenance].[stock_movements] CHECK CONSTRAINT [FK_maintenance_stock_movements_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[fk_stock_movements_comp_def]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_movements]'))
ALTER TABLE [maintenance].[stock_movements]  WITH CHECK ADD  CONSTRAINT [fk_stock_movements_comp_def] FOREIGN KEY([component_def_id])
REFERENCES [engineering].[die_components] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[fk_stock_movements_comp_def]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_movements]'))
ALTER TABLE [maintenance].[stock_movements] CHECK CONSTRAINT [fk_stock_movements_comp_def]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_stock_movements_created_by]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_movements]'))
ALTER TABLE [maintenance].[stock_movements]  WITH CHECK ADD  CONSTRAINT [FK_stock_movements_created_by] FOREIGN KEY([created_by])
REFERENCES [dome_iam].[users] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_stock_movements_created_by]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_movements]'))
ALTER TABLE [maintenance].[stock_movements] CHECK CONSTRAINT [FK_stock_movements_created_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[fk_stock_movements_from]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_movements]'))
ALTER TABLE [maintenance].[stock_movements]  WITH CHECK ADD  CONSTRAINT [fk_stock_movements_from] FOREIGN KEY([from_location_id])
REFERENCES [master].[locations] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[fk_stock_movements_from]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_movements]'))
ALTER TABLE [maintenance].[stock_movements] CHECK CONSTRAINT [fk_stock_movements_from]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[fk_stock_movements_instance]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_movements]'))
ALTER TABLE [maintenance].[stock_movements]  WITH CHECK ADD  CONSTRAINT [fk_stock_movements_instance] FOREIGN KEY([component_instance_id])
REFERENCES [engineering].[component_instances] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[fk_stock_movements_instance]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_movements]'))
ALTER TABLE [maintenance].[stock_movements] CHECK CONSTRAINT [fk_stock_movements_instance]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[fk_stock_movements_of]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_movements]'))
ALTER TABLE [maintenance].[stock_movements]  WITH CHECK ADD  CONSTRAINT [fk_stock_movements_of] FOREIGN KEY([of_id])
REFERENCES [maintenance].[manufacturing_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[fk_stock_movements_of]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_movements]'))
ALTER TABLE [maintenance].[stock_movements] CHECK CONSTRAINT [fk_stock_movements_of]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[fk_stock_movements_performed_by]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_movements]'))
ALTER TABLE [maintenance].[stock_movements]  WITH CHECK ADD  CONSTRAINT [fk_stock_movements_performed_by] FOREIGN KEY([performed_by])
REFERENCES [box00_adn].[staff] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[fk_stock_movements_performed_by]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_movements]'))
ALTER TABLE [maintenance].[stock_movements] CHECK CONSTRAINT [fk_stock_movements_performed_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[fk_stock_movements_to]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_movements]'))
ALTER TABLE [maintenance].[stock_movements]  WITH CHECK ADD  CONSTRAINT [fk_stock_movements_to] FOREIGN KEY([to_location_id])
REFERENCES [master].[locations] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[fk_stock_movements_to]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_movements]'))
ALTER TABLE [maintenance].[stock_movements] CHECK CONSTRAINT [fk_stock_movements_to]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_stock_movements_work_orders]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_movements]'))
ALTER TABLE [maintenance].[stock_movements]  WITH CHECK ADD  CONSTRAINT [FK_stock_movements_work_orders] FOREIGN KEY([work_order_id])
REFERENCES [maintenance].[work_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_stock_movements_work_orders]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_movements]'))
ALTER TABLE [maintenance].[stock_movements] CHECK CONSTRAINT [FK_stock_movements_work_orders]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CHK_maintenance_stock_movements_unit_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_movements]'))
ALTER TABLE [maintenance].[stock_movements]  WITH CHECK ADD  CONSTRAINT [CHK_maintenance_stock_movements_unit_cost_eur_nn] CHECK  (([unit_cost_eur]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CHK_maintenance_stock_movements_unit_cost_eur_nn]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_movements]'))
ALTER TABLE [maintenance].[stock_movements] CHECK CONSTRAINT [CHK_maintenance_stock_movements_unit_cost_eur_nn]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_stock_movements_qty]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_movements]'))
ALTER TABLE [maintenance].[stock_movements]  WITH CHECK ADD  CONSTRAINT [CK_stock_movements_qty] CHECK  (([quantity]>(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_stock_movements_qty]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_movements]'))
ALTER TABLE [maintenance].[stock_movements] CHECK CONSTRAINT [CK_stock_movements_qty]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[ck_stock_movements_qty_positive]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_movements]'))
ALTER TABLE [maintenance].[stock_movements]  WITH CHECK ADD  CONSTRAINT [ck_stock_movements_qty_positive] CHECK  (([quantity]>(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[ck_stock_movements_qty_positive]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_movements]'))
ALTER TABLE [maintenance].[stock_movements] CHECK CONSTRAINT [ck_stock_movements_qty_positive]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_stock_movements_quantity_nonneg]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_movements]'))
ALTER TABLE [maintenance].[stock_movements]  WITH CHECK ADD  CONSTRAINT [CK_stock_movements_quantity_nonneg] CHECK  (([quantity] IS NULL OR [quantity]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_stock_movements_quantity_nonneg]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_movements]'))
ALTER TABLE [maintenance].[stock_movements] CHECK CONSTRAINT [CK_stock_movements_quantity_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[ck_stock_movements_type]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_movements]'))
ALTER TABLE [maintenance].[stock_movements]  WITH CHECK ADD  CONSTRAINT [ck_stock_movements_type] CHECK  (([movement_type]='return' OR [movement_type]='adjustment' OR [movement_type]='transfer' OR [movement_type]='issue' OR [movement_type]='receipt'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[ck_stock_movements_type]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_movements]'))
ALTER TABLE [maintenance].[stock_movements] CHECK CONSTRAINT [ck_stock_movements_type]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[maintenance].[TR_stock_movements_append_only_update]'))
EXEC dbo.sp_executesql @statement = N'
CREATE TRIGGER [maintenance].[TR_stock_movements_append_only_update]
ON [maintenance].[stock_movements]
INSTEAD OF UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (
        SELECT 1 FROM inserted i
        INNER JOIN deleted d ON i.id = d.id
        WHERE d.integrity_hash IS NULL AND i.integrity_hash IS NOT NULL
          AND i.component_def_id = d.component_def_id
          AND i.movement_type    = d.movement_type
          AND i.quantity         = d.quantity
          AND i.performed_by     = d.performed_by
    )
    AND NOT EXISTS (
        SELECT 1 FROM inserted i
        INNER JOIN deleted d ON i.id = d.id
        WHERE d.integrity_hash IS NOT NULL
           OR i.component_def_id <> d.component_def_id
           OR i.movement_type    <> d.movement_type
           OR i.quantity         <> d.quantity
    )
    BEGIN
        UPDATE sm
        SET sm.integrity_hash = i.integrity_hash
        FROM maintenance.stock_movements sm
        INNER JOIN inserted i ON sm.id = i.id;
    END
    ELSE
    BEGIN
        RAISERROR(N''Error: stock_movements es APPEND ONLY. Solo se permite auto-c??lculo de hash inicial.'', 16, 1);
    END
END;
' 
GO
ALTER TABLE [maintenance].[stock_movements] ENABLE TRIGGER [TR_stock_movements_append_only_update]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[maintenance].[tr_stock_movements_audit]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [maintenance].[tr_stock_movements_audit] ON [maintenance].[stock_movements]
        AFTER INSERT, UPDATE, DELETE
        AS BEGIN
            SET NOCOUNT ON
            IF NOT EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted) RETURN; -- V763 guard
            DECLARE @op NVARCHAR(10) = CASE WHEN EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) THEN N''UPDATE''
                                          WHEN EXISTS(SELECT 1 FROM inserted) THEN N''INSERT''
                                          WHEN EXISTS(SELECT 1 FROM deleted) THEN N''DELETE'' END
            DECLARE @id INT = 0
            INSERT INTO dbo.audit_ledger (table_name, record_id, operation, user_name, schema_name)
            VALUES (N''stock_movements'', @id, @op, SYSTEM_USER, N''maintenance'')
        END' 
GO
ALTER TABLE [maintenance].[stock_movements] ENABLE TRIGGER [tr_stock_movements_audit]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[maintenance].[TR_stock_movements_hash_on_insert]'))
EXEC dbo.sp_executesql @statement = N'
CREATE   TRIGGER [maintenance].[TR_stock_movements_hash_on_insert]
ON [maintenance].[stock_movements]
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE sm
    SET sm.integrity_hash = HASHBYTES(''SHA2_256'',
        CAST(sm.id AS NVARCHAR(36)) + ''|'' +
        CAST(sm.component_def_id AS NVARCHAR(36)) + ''|'' +
        sm.movement_type + ''|'' +
        CAST(sm.quantity AS NVARCHAR(10)) + ''|'' +
        CAST(sm.performed_by AS NVARCHAR(36)) + ''|'' +
        CONVERT(NVARCHAR(30), sm.created_at, 126)
    )
    FROM maintenance.stock_movements sm
    INNER JOIN inserted i ON sm.id = i.id;
END;
' 
GO
ALTER TABLE [maintenance].[stock_movements] ENABLE TRIGGER [TR_stock_movements_hash_on_insert]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[maintenance].[TR_stock_movements_modified_at]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [maintenance].[TR_stock_movements_modified_at] ON [maintenance].[stock_movements] AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE(modified_at) AND EXISTS(SELECT 1 FROM inserted)
    BEGIN
        UPDATE t SET modified_at = SYSUTCDATETIME()
        FROM [maintenance].[stock_movements] t
        INNER JOIN inserted i ON i.id = t.id;
    END
END' 
GO
ALTER TABLE [maintenance].[stock_movements] ENABLE TRIGGER [TR_stock_movements_modified_at]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[maintenance].[TR_stock_movements_no_delete]'))
EXEC dbo.sp_executesql @statement = N'
CREATE TRIGGER [maintenance].[TR_stock_movements_no_delete]
ON [maintenance].[stock_movements]
INSTEAD OF DELETE
AS
BEGIN
    SET NOCOUNT ON;
    RAISERROR(N''Error: stock_movements es APPEND ONLY. No se permiten eliminaciones.'', 16, 1);
END;
' 
GO
ALTER TABLE [maintenance].[stock_movements] ENABLE TRIGGER [TR_stock_movements_no_delete]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[maintenance].[trg_audit_maintenance_stock_movements]'))
EXEC dbo.sp_executesql @statement = N'
            CREATE TRIGGER [trg_audit_maintenance_stock_movements] ON [maintenance].[stock_movements]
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
                    ''maintenance.stock_movements'',
                    @Operation,
                    GETUTCDATE(),
                    @@ROWCOUNT,
                    SYSTEM_USER;
            END
            ' 
GO
ALTER TABLE [maintenance].[stock_movements] ENABLE TRIGGER [trg_audit_maintenance_stock_movements]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
SET ANSI_PADDING ON
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[stock_reservations]') AND type in (N'U'))
BEGIN
CREATE TABLE [maintenance].[stock_reservations](
	[id] [uniqueidentifier] NOT NULL,
	[work_order_id] [uniqueidentifier] NOT NULL,
	[component_def_id] [uniqueidentifier] NOT NULL,
	[component_instance_id] [uniqueidentifier] NULL,
	[company_id] [uniqueidentifier] NOT NULL,
	[quantity_reserved] [decimal](18, 4) NOT NULL,
	[status] [varchar](20) COLLATE Modern_Spanish_CI_AS NOT NULL,
	[reserved_at] [datetime2](7) NOT NULL,
	[consumed_at] [datetime2](7) NULL,
	[cancelled_at] [datetime2](7) NULL,
	[expires_at] [datetime2](7) NULL,
	[reserved_by] [uniqueidentifier] NOT NULL,
	[notes] [nvarchar](500) COLLATE Modern_Spanish_CI_AS NULL,
	[created_at] [datetime2](7) NOT NULL,
	[created_by] [uniqueidentifier] NOT NULL,
	[modified_at] [datetime2](7) NULL,
	[modified_by] [uniqueidentifier] NULL,
	[is_active] [bit] NOT NULL,
	[row_version] [timestamp] NOT NULL,
	[is_demo_data] [bit] NOT NULL,
 CONSTRAINT [PK_stock_reservations] PRIMARY KEY CLUSTERED 
(
	[id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
) ON [PRIMARY]
END
GO
SET ANSI_PADDING OFF
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[stock_reservations]') AND name = N'IX_stock_reservations_comp_inst')
CREATE NONCLUSTERED INDEX [IX_stock_reservations_comp_inst] ON [maintenance].[stock_reservations]
(
	[component_instance_id] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[stock_reservations]') AND name = N'IX_stock_reservations_company_status')
CREATE NONCLUSTERED INDEX [IX_stock_reservations_company_status] ON [maintenance].[stock_reservations]
(
	[company_id] ASC,
	[status] ASC
)
INCLUDE([reserved_at]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[stock_reservations]') AND name = N'IX_stock_reservations_component_def_active')
CREATE NONCLUSTERED INDEX [IX_stock_reservations_component_def_active] ON [maintenance].[stock_reservations]
(
	[component_def_id] ASC
)
INCLUDE([quantity_reserved],[reserved_at]) 
WHERE ([status]='active')
WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[stock_reservations]') AND name = N'IX_stock_reservations_reserved_by')
CREATE NONCLUSTERED INDEX [IX_stock_reservations_reserved_by] ON [maintenance].[stock_reservations]
(
	[reserved_by] ASC
)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
SET ANSI_PADDING ON

GO
IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID(N'[maintenance].[stock_reservations]') AND name = N'IX_stock_reservations_work_order_status')
CREATE NONCLUSTERED INDEX [IX_stock_reservations_work_order_status] ON [maintenance].[stock_reservations]
(
	[work_order_id] ASC,
	[status] ASC
)
INCLUDE([component_def_id],[quantity_reserved]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF_stock_reservations_id]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[stock_reservations] ADD  CONSTRAINT [DF_stock_reservations_id]  DEFAULT (newsequentialid()) FOR [id]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF_stock_reservations_status]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[stock_reservations] ADD  CONSTRAINT [DF_stock_reservations_status]  DEFAULT ('active') FOR [status]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF_stock_reservations_reserved_at]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[stock_reservations] ADD  CONSTRAINT [DF_stock_reservations_reserved_at]  DEFAULT (sysutcdatetime()) FOR [reserved_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF_stock_reservations_created_at]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[stock_reservations] ADD  CONSTRAINT [DF_stock_reservations_created_at]  DEFAULT (sysutcdatetime()) FOR [created_at]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF_stock_reservations_is_active]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[stock_reservations] ADD  CONSTRAINT [DF_stock_reservations_is_active]  DEFAULT ((1)) FOR [is_active]
END

GO
IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[DF_stockreservations_is_demo]') AND type = 'D')
BEGIN
ALTER TABLE [maintenance].[stock_reservations] ADD  CONSTRAINT [DF_stockreservations_is_demo]  DEFAULT ([dbo].[fn_resolve_is_demo_from_session]()) FOR [is_demo_data]
END

GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_stock_reservations_company]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_reservations]'))
ALTER TABLE [maintenance].[stock_reservations]  WITH CHECK ADD  CONSTRAINT [FK_stock_reservations_company] FOREIGN KEY([company_id])
REFERENCES [box00_adn].[companies] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_stock_reservations_company]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_reservations]'))
ALTER TABLE [maintenance].[stock_reservations] CHECK CONSTRAINT [FK_stock_reservations_company]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_stock_reservations_component_def]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_reservations]'))
ALTER TABLE [maintenance].[stock_reservations]  WITH CHECK ADD  CONSTRAINT [FK_stock_reservations_component_def] FOREIGN KEY([component_def_id])
REFERENCES [engineering].[die_components] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_stock_reservations_component_def]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_reservations]'))
ALTER TABLE [maintenance].[stock_reservations] CHECK CONSTRAINT [FK_stock_reservations_component_def]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_stock_reservations_component_instance]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_reservations]'))
ALTER TABLE [maintenance].[stock_reservations]  WITH CHECK ADD  CONSTRAINT [FK_stock_reservations_component_instance] FOREIGN KEY([component_instance_id])
REFERENCES [engineering].[component_instances] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_stock_reservations_component_instance]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_reservations]'))
ALTER TABLE [maintenance].[stock_reservations] CHECK CONSTRAINT [FK_stock_reservations_component_instance]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_stock_reservations_reserved_by]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_reservations]'))
ALTER TABLE [maintenance].[stock_reservations]  WITH CHECK ADD  CONSTRAINT [FK_stock_reservations_reserved_by] FOREIGN KEY([reserved_by])
REFERENCES [dome_iam].[users] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_stock_reservations_reserved_by]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_reservations]'))
ALTER TABLE [maintenance].[stock_reservations] CHECK CONSTRAINT [FK_stock_reservations_reserved_by]
GO
IF NOT EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_stock_reservations_work_order]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_reservations]'))
ALTER TABLE [maintenance].[stock_reservations]  WITH CHECK ADD  CONSTRAINT [FK_stock_reservations_work_order] FOREIGN KEY([work_order_id])
REFERENCES [maintenance].[work_orders] ([id])
GO
IF  EXISTS (SELECT * FROM sys.foreign_keys WHERE object_id = OBJECT_ID(N'[maintenance].[FK_stock_reservations_work_order]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_reservations]'))
ALTER TABLE [maintenance].[stock_reservations] CHECK CONSTRAINT [FK_stock_reservations_work_order]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_stock_reservations_cancelled_consistency]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_reservations]'))
ALTER TABLE [maintenance].[stock_reservations]  WITH CHECK ADD  CONSTRAINT [CK_stock_reservations_cancelled_consistency] CHECK  (([status]='cancelled' AND [cancelled_at] IS NOT NULL OR [status]<>'cancelled' AND [cancelled_at] IS NULL))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_stock_reservations_cancelled_consistency]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_reservations]'))
ALTER TABLE [maintenance].[stock_reservations] CHECK CONSTRAINT [CK_stock_reservations_cancelled_consistency]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_stock_reservations_consumed_consistency]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_reservations]'))
ALTER TABLE [maintenance].[stock_reservations]  WITH CHECK ADD  CONSTRAINT [CK_stock_reservations_consumed_consistency] CHECK  (([status]='consumed' AND [consumed_at] IS NOT NULL OR [status]<>'consumed' AND [consumed_at] IS NULL))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_stock_reservations_consumed_consistency]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_reservations]'))
ALTER TABLE [maintenance].[stock_reservations] CHECK CONSTRAINT [CK_stock_reservations_consumed_consistency]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_stock_reservations_quantity_positive]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_reservations]'))
ALTER TABLE [maintenance].[stock_reservations]  WITH CHECK ADD  CONSTRAINT [CK_stock_reservations_quantity_positive] CHECK  (([quantity_reserved]>(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_stock_reservations_quantity_positive]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_reservations]'))
ALTER TABLE [maintenance].[stock_reservations] CHECK CONSTRAINT [CK_stock_reservations_quantity_positive]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_stock_reservations_quantity_reserved_nonneg]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_reservations]'))
ALTER TABLE [maintenance].[stock_reservations]  WITH CHECK ADD  CONSTRAINT [CK_stock_reservations_quantity_reserved_nonneg] CHECK  (([quantity_reserved]>=(0)))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_stock_reservations_quantity_reserved_nonneg]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_reservations]'))
ALTER TABLE [maintenance].[stock_reservations] CHECK CONSTRAINT [CK_stock_reservations_quantity_reserved_nonneg]
GO
IF NOT EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_stock_reservations_status_valid]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_reservations]'))
ALTER TABLE [maintenance].[stock_reservations]  WITH CHECK ADD  CONSTRAINT [CK_stock_reservations_status_valid] CHECK  (([status]='expired' OR [status]='cancelled' OR [status]='consumed' OR [status]='active'))
GO
IF  EXISTS (SELECT * FROM sys.check_constraints WHERE object_id = OBJECT_ID(N'[maintenance].[CK_stock_reservations_status_valid]') AND parent_object_id = OBJECT_ID(N'[maintenance].[stock_reservations]'))
ALTER TABLE [maintenance].[stock_reservations] CHECK CONSTRAINT [CK_stock_reservations_status_valid]
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
IF NOT EXISTS (SELECT * FROM sys.triggers WHERE object_id = OBJECT_ID(N'[maintenance].[trg_audit_maintenance_stock_reservations]'))
EXEC dbo.sp_executesql @statement = N'CREATE TRIGGER [maintenance].[trg_audit_maintenance_stock_reservations] ON [maintenance].[stock_reservations]
AFTER INSERT, UPDATE, DELETE AS
BEGIN
  IF @@ROWCOUNT=0 RETURN;
  SET NOCOUNT ON;
  DECLARE @op NVARCHAR(10);
  IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted) SET @op=''UPDATE'';
  ELSE IF EXISTS(SELECT 1 FROM inserted) SET @op=''INSERT'';
  ELSE SET @op=''DELETE'';
  INSERT INTO dome_audit.audit_log (table_name, operation, operation_timestamp, affected_row_count, audit_user)
  SELECT ''maintenance.stock_reservations'', @op, GETUTCDATE(), @@ROWCOUNT, SYSTEM_USER;
END' 
GO
ALTER TABLE [maintenance].[stock_reservations] ENABLE TRIGGER [trg_audit_maintenance_stock_reservations]
GO

-- ##### PROCEDIMIENTOS (CREATE OR ALTER) #####
GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

/* [K2] sp_register_sharpening — cuerpo V788 verbatim + 2 params OPCIONALES (NULL) */
CREATE OR ALTER PROCEDURE maintenance.sp_register_sharpening
    @spare_part_id UNIQUEIDENTIFIER,
    @material_removed_mm DECIMAL(8,3),
    @surface_roughness_ra DECIMAL(6,3) = NULL,
    @result VARCHAR(10) = 'ok',
    @operator_id UNIQUEIDENTIFIER = NULL,
    @notes NVARCHAR(1000) = NULL,
    @failure_mode VARCHAR(30) = NULL,
    @root_cause_brief NVARCHAR(500) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @die_id UNIQUEIDENTIFIER, @current_length DECIMAL(8,3), @min_safe DECIMAL(8,3),
            @sharpening_count INT, @max_sharpenings INT, @new_length DECIMAL(8,3),
            @total_removed DECIMAL(8,3), @next_number INT, @strokes_since BIGINT;

    SELECT @die_id=die_id, @current_length=current_length_mm, @min_safe=minimum_safe_length_mm,
           @sharpening_count=ISNULL(sharpening_count,0), @max_sharpenings=max_sharpenings_before_scrap,
           @strokes_since=ISNULL(strokes_since_sharpening,0)
    FROM maintenance.spare_part_inventory WHERE id=@spare_part_id AND is_active=1;

    IF @die_id IS NULL BEGIN RAISERROR('Pieza no encontrada o inactiva.', 16, 1); RETURN; END

    SET @new_length = ISNULL(@current_length, 0) - @material_removed_mm;

    IF @min_safe IS NOT NULL AND @new_length < @min_safe
    BEGIN
        DECLARE @msg NVARCHAR(500) = CONCAT('ALERTA: Afilado dejaria pieza en ', CAST(@new_length AS VARCHAR), ' mm, minimo seguro ', CAST(@min_safe AS VARCHAR), ' mm.');
        RAISERROR(@msg, 16, 1);
        RETURN;
    END

    SELECT @next_number = ISNULL(MAX(sharpening_number), 0) + 1 FROM maintenance.sharpening_records WHERE spare_part_id = @spare_part_id;
    SELECT @total_removed = ISNULL(SUM(material_removed_mm), 0) + @material_removed_mm FROM maintenance.sharpening_records WHERE spare_part_id = @spare_part_id;

    BEGIN TRANSACTION;
    INSERT INTO maintenance.sharpening_records (id, die_id, spare_part_id, sharpening_number, sharpening_date, operator_id, strokes_since_last, material_removed_mm, total_material_removed_mm, remaining_life_mm, surface_roughness_ra, result, notes, failure_mode, root_cause_brief, created_at)
    VALUES (NEWID(), @die_id, @spare_part_id, @next_number, CAST(GETDATE() AS DATE), @operator_id, @strokes_since, @material_removed_mm, @total_removed, @new_length - ISNULL(@min_safe, 0), @surface_roughness_ra, @result, @notes, @failure_mode, @root_cause_brief, GETDATE());

    UPDATE maintenance.spare_part_inventory SET current_length_mm = @new_length, strokes_since_sharpening = 0 WHERE id = @spare_part_id;
    COMMIT;

    SELECT @spare_part_id AS spare_part_id, @next_number AS sharpening_number, @new_length AS new_length_mm, @total_removed AS total_removed_mm,
           CASE WHEN @min_safe IS NOT NULL THEN @new_length - @min_safe ELSE NULL END AS remaining_life_mm,
           CASE WHEN @max_sharpenings IS NOT NULL THEN @max_sharpenings - @sharpening_count - 1 ELSE NULL END AS sharpenings_remaining;
END;




GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

/* ===== [OBS-7A] sp_generate_reorder_drafts += @created_by (NULL default) ===== */
CREATE OR ALTER PROCEDURE maintenance.sp_generate_reorder_drafts
    @horizon_days INT = 90,
    @safety_factor DECIMAL(4,2) = 1.3,
    @created_by UNIQUEIDENTIFIER = NULL,
    @generated_count INT = 0 OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    ;WITH consumo AS (
        SELECT sl.component_def_id,
               sl.company_id,
               sl.current_quantity AS current_stock,
               ISNULL(cons.total_out * 1.0 / 180.0, 0) AS avg_daily,
               ISNULL(cs.lead_time_days, ISNULL(msm.lead_time_days, 21)) AS lead_time_days
        FROM maintenance.stock_levels sl
        LEFT JOIN maintenance.spare_part_minimum_stock msm
               ON msm.component_def_id = sl.component_def_id AND msm.is_active = 1
        LEFT JOIN (
            SELECT component_def_id, SUM(quantity) AS total_out
            FROM maintenance.stock_movements
            WHERE movement_type IN ('out','consumed','issue')
              AND created_at >= DATEADD(MONTH, -6, GETDATE())
            GROUP BY component_def_id
        ) cons ON cons.component_def_id = sl.component_def_id
        LEFT JOIN (
            SELECT normalized_component_id, lead_time_days,
                   ROW_NUMBER() OVER (PARTITION BY normalized_component_id
                       ORDER BY is_preferred DESC,
                                CASE WHEN quality_score IS NULL THEN 1 ELSE 0 END,
                                quality_score DESC) AS rn
            FROM master.component_suppliers
            WHERE is_active = 1 AND is_homologated = 1
        ) cs ON cs.normalized_component_id = sl.component_def_id AND cs.rn = 1
        WHERE sl.is_active = 1
    ),
    necesidad AS (
        SELECT component_def_id, company_id, current_stock, avg_daily, lead_time_days,
               CAST(avg_daily * @horizon_days * @safety_factor AS INT) - current_stock AS need_qty
        FROM consumo
        WHERE avg_daily > 0
          AND ( current_stock = 0
                OR (current_stock / avg_daily) < (lead_time_days + 14) )
    )
    INSERT INTO maintenance.spare_part_reorder_drafts
        (spare_id, suggested_qty, status, company_id, is_active, created_by)
    SELECT n.component_def_id,
           CASE WHEN n.need_qty > 0 THEN n.need_qty ELSE 1 END,
           'draft', n.company_id, 1, @created_by
    FROM necesidad n
    WHERE NOT EXISTS (
        SELECT 1 FROM maintenance.spare_part_reorder_drafts d
        WHERE d.spare_id = n.component_def_id
          AND d.is_active = 1
          AND d.status NOT IN ('received','cancelled')
    );

    SET @generated_count = @@ROWCOUNT;
END;




GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE OR ALTER PROCEDURE maintenance.sp_move_spare_part
    @spare_id UNIQUEIDENTIFIER,
    @movement_type VARCHAR(30),
    @to_location_id UNIQUEIDENTIFIER = NULL,
    @to_status VARCHAR(25),
    @wo_id UNIQUEIDENTIFIER = NULL,
    @of_id UNIQUEIDENTIFIER = NULL,
    @die_id UNIQUEIDENTIFIER = NULL,
    @reason NVARCHAR(500) = NULL,
    @performed_by UNIQUEIDENTIFIER = NULL,
    @authorized_by UNIQUEIDENTIFIER = NULL
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @current_status VARCHAR(25), @current_location_id UNIQUEIDENTIFIER,
                @current_die_id UNIQUEIDENTIFIER, @component_def_id UNIQUEIDENTIFIER,
                @company_id UNIQUEIDENTIFIER;

        SELECT @current_status = status, @current_location_id = location_id,
               @current_die_id = die_id, @component_def_id = component_def_id,
               @company_id = company_id
        FROM maintenance.spare_part_inventory
        WHERE id = @spare_id AND is_active = 1;

        IF @current_status IS NULL
        BEGIN RAISERROR('Recambio no encontrado o inactivo', 16, 1); RETURN; END

        IF @current_status = 'chatarra' AND @to_status <> 'chatarra'
        BEGIN RAISERROR('No se puede recuperar un recambio dado de baja (chatarra)', 16, 1); RETURN; END

        IF @to_status = 'montado' AND @die_id IS NULL
        BEGIN RAISERROR('Para montar un recambio se debe indicar el troquel destino', 16, 1); RETURN; END

        INSERT INTO maintenance.spare_part_movements (
            company_id, spare_id, movement_type,
            from_location_id, to_location_id, from_status, to_status,
            quantity, wo_id, of_id, die_id,
            reason, performed_by, authorized_by
        ) VALUES (
            @company_id, @spare_id, @movement_type,
            @current_location_id, @to_location_id, @current_status, @to_status,
            1, @wo_id, @of_id, @die_id,
            @reason, @performed_by, @authorized_by
        );

        UPDATE maintenance.spare_part_inventory
        SET status = @to_status,
            location_id = CASE WHEN @to_status IN ('disponible','cuarentena') THEN @to_location_id ELSE NULL END,
            mounted_die_id = CASE WHEN @to_status = 'montado' THEN @die_id ELSE NULL END,
            mounted_machine_id = NULL,
            current_wo_id = @wo_id,
            current_subcontract_id = NULL,
            last_mounted_at = CASE WHEN @to_status = 'montado' THEN SYSUTCDATETIME() ELSE last_mounted_at END,
            last_sharpened_at = CASE WHEN @movement_type = 'entrada_afilado' THEN SYSUTCDATETIME() ELSE last_sharpened_at END,
            strokes_since_sharpening = CASE WHEN @movement_type = 'entrada_afilado' THEN 0 ELSE strokes_since_sharpening END,
            sharpening_count = CASE WHEN @movement_type = 'entrada_afilado' THEN sharpening_count + 1 ELSE sharpening_count END,
            scrapped_at = CASE WHEN @to_status = 'chatarra' THEN SYSUTCDATETIME() ELSE scrapped_at END,
            scrap_reason = CASE WHEN @to_status = 'chatarra' THEN @reason ELSE scrap_reason END,
            modified_at = SYSUTCDATETIME()
        WHERE id = @spare_id;

        DECLARE @available_count INT, @min_qty INT, @reorder_qty INT, @die_number VARCHAR(20);

        SELECT @available_count = COUNT(*)
        FROM maintenance.spare_part_inventory
        WHERE component_def_id = @component_def_id AND is_active = 1 AND status = 'disponible';

        SELECT TOP 1 @min_qty = ISNULL(ms.minimum_qty, dc.min_stock_level),
               @reorder_qty = ISNULL(ms.reorder_qty, dc.reorder_quantity)
        FROM engineering.die_components dc
        LEFT JOIN maintenance.spare_part_minimum_stock ms ON ms.component_def_id = dc.id AND ms.is_active = 1 AND ms.die_id IS NULL
        WHERE dc.id = @component_def_id;

        SELECT @die_number = die_number FROM engineering.dies WHERE id = @current_die_id;

        IF @available_count < ISNULL(@min_qty, 0) AND @min_qty > 0
        BEGIN
            IF NOT EXISTS (
                SELECT 1 FROM maintenance.approval_proposals
                WHERE target_component_def_id = @component_def_id
                  AND status = 'pendiente'
                  AND proposal_type = 'reposicion_recambio'
            )
            BEGIN
                INSERT INTO maintenance.approval_proposals (
                    company_id, proposal_code, proposal_type, source_type,
                    target_component_def_id, target_die_id,
                    title, description, reason, priority, urgency_color,
                    estimated_quantity, status, created_at
                ) VALUES (
                    @company_id,
                    'AP-REC-' + FORMAT(SYSUTCDATETIME(), 'yyyyMMddHHmmss'),
                    'reposicion_recambio', 'auto_stock_check',
                    @component_def_id, @current_die_id,
                    N'Reposicion recambio - stock bajo minimo',
                    N'Stock disponible: ' + CAST(@available_count AS NVARCHAR) + N' / Minimo: ' + CAST(@min_qty AS NVARCHAR) + N' - Troquel: ' + ISNULL(@die_number, 'N/A'),
                    N'Generado automaticamente por movimiento de recambio',
                    3, 'yellow',
                    ISNULL(@reorder_qty, 2), 'pendiente', SYSUTCDATETIME()
                );
            END
        END

        COMMIT TRANSACTION;
        SELECT 'OK' AS result, @spare_id AS spare_id, @to_status AS new_status, @available_count AS available_stock;

    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END



GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE OR ALTER PROCEDURE maintenance.sp_predictive_reorder @horizon_days INT=90, @safety_factor DECIMAL(4,2)=1.3
AS BEGIN
    SET NOCOUNT ON;
    CREATE TABLE #consumption (component_def_id UNIQUEIDENTIFIER, component_name NVARCHAR(200), current_stock INT, min_stock INT, total_consumed INT, avg_daily DECIMAL(10,4), lead_time_days INT, supplier_name NVARCHAR(200), supplier_price_eur DECIMAL(10,2));
    INSERT INTO #consumption
    SELECT sl.component_def_id, nc.name, sl.current_quantity, ISNULL(msm.minimum_qty,0),
        ISNULL(cons.total_out,0), ISNULL(cons.total_out*1.0/180.0,0),
        ISNULL(cs.lead_time_days, ISNULL(msm.lead_time_days, 21)), sup.name, cs.last_price_eur
    FROM maintenance.stock_levels sl
    LEFT JOIN master.normalized_components nc ON sl.component_def_id=nc.id
    LEFT JOIN maintenance.spare_part_minimum_stock msm ON msm.component_def_id=sl.component_def_id AND msm.is_active=1
    LEFT JOIN (SELECT component_def_id, SUM(quantity) AS total_out FROM maintenance.stock_movements WHERE movement_type IN ('out','consumed','issue') AND created_at>=DATEADD(MONTH,-6,GETDATE()) GROUP BY component_def_id) cons ON cons.component_def_id=sl.component_def_id
    LEFT JOIN (SELECT normalized_component_id, supplier_id, lead_time_days, last_price_eur,
        ROW_NUMBER() OVER (PARTITION BY normalized_component_id ORDER BY is_preferred DESC, CASE WHEN quality_score IS NULL THEN 1 ELSE 0 END, quality_score DESC) AS rn
        FROM master.component_suppliers WHERE is_active=1 AND is_homologated=1) cs ON cs.normalized_component_id=nc.id AND cs.rn=1
    LEFT JOIN master.suppliers sup ON cs.supplier_id=sup.id
    WHERE sl.is_active=1;

    SELECT component_def_id, component_name, current_stock, min_stock, total_consumed AS consumed_6m, avg_daily, lead_time_days,
        supplier_name, supplier_price_eur,
        CAST(avg_daily*@horizon_days*@safety_factor AS INT) AS projected_need,
        CAST(avg_daily*lead_time_days*@safety_factor AS INT) AS dynamic_reorder_point,
        CASE WHEN avg_daily>0 THEN CAST(current_stock/avg_daily AS INT) ELSE 999 END AS coverage_days,
        CASE WHEN current_stock=0 AND avg_daily>0 THEN 'STOCKOUT'
             WHEN current_stock>0 AND avg_daily>0 AND (current_stock/avg_daily)<lead_time_days THEN 'URGENT'
             WHEN current_stock>0 AND avg_daily>0 AND (current_stock/avg_daily)<(lead_time_days+14) THEN 'SOON'
             ELSE 'OK' END AS urgency
    FROM #consumption ORDER BY CASE WHEN current_stock=0 AND avg_daily>0 THEN 0 WHEN avg_daily>0 AND (current_stock/avg_daily)<lead_time_days THEN 1 ELSE 3 END, avg_daily DESC;

    INSERT INTO nexus.event_bus (event_type, source_schema, source_table, source_id, payload, severity, created_at)
    SELECT 'spare.stockout_predicted','maintenance','stock_levels',component_def_id,
        CONCAT('{"component":"',component_name,'","stock":',current_stock,',"lead_time":',lead_time_days,'}'),
        CASE WHEN current_stock=0 THEN 'critical' ELSE 'warning' END, SYSUTCDATETIME()
    FROM #consumption WHERE avg_daily>0 AND (current_stock=0 OR (current_stock/avg_daily)<lead_time_days);
    DROP TABLE #consumption;
END




GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE OR ALTER PROCEDURE maintenance.sp_recalc_spare_costs
    @spare_id UNIQUEIDENTIFIER
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        
    SET NOCOUNT ON;

    -- Actualizar los 5 campos base desde cost_entries (computed col se actualiza sola)
    UPDATE maintenance.spare_part_inventory
    SET
        cost_material_eur    = ISNULL(cost_material_eur, 0) + ISNULL((SELECT SUM(amount_eur) FROM maintenance.spare_part_cost_entries WHERE spare_id=@spare_id AND cost_type='material' AND is_active=1 AND registered_at > ISNULL(modified_at, '1900-01-01')), 0),
        cost_machining_eur   = ISNULL(cost_machining_eur, 0) + ISNULL((SELECT SUM(amount_eur) FROM maintenance.spare_part_cost_entries WHERE spare_id=@spare_id AND cost_type='mecanizado' AND is_active=1 AND registered_at > ISNULL(modified_at, '1900-01-01')), 0),
        cost_subcontract_eur = ISNULL(cost_subcontract_eur, 0) + ISNULL((SELECT SUM(amount_eur) FROM maintenance.spare_part_cost_entries WHERE spare_id=@spare_id AND cost_type='subcontratacion' AND is_active=1 AND registered_at > ISNULL(modified_at, '1900-01-01')), 0),
        cost_sharpenings_eur = ISNULL(cost_sharpenings_eur, 0) + ISNULL((SELECT SUM(amount_eur) FROM maintenance.spare_part_cost_entries WHERE spare_id=@spare_id AND cost_type='afilado' AND is_active=1 AND registered_at > ISNULL(modified_at, '1900-01-01')), 0),
        cost_coatings_eur    = ISNULL(cost_coatings_eur, 0) + ISNULL((SELECT SUM(amount_eur) FROM maintenance.spare_part_cost_entries WHERE spare_id=@spare_id AND cost_type='recubrimiento' AND is_active=1 AND registered_at > ISNULL(modified_at, '1900-01-01')), 0),
        modified_at = SYSUTCDATETIME()
    WHERE id = @spare_id;

    -- Devolver el coste total actualizado (computed column)
    SELECT id, spare_code, cost_total_live_eur, life_remaining_pct, amortization_pct
    FROM maintenance.spare_part_inventory WHERE id = @spare_id;

    END TRY
    BEGIN CATCH
        INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message)
        VALUES ('maintenance', 'sp_recalc_spare_costs', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE());
        THROW;
    END CATCH
END



GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER OFF
GO
CREATE OR ALTER PROCEDURE maintenance.sp_check_spare_stock
    @die_id UNIQUEIDENTIFIER
AS
BEGIN
    SET NOCOUNT ON;

    SELECT
        dc.id AS component_def_id,
        dc.position_code AS component,
        dc.component_category AS category,
        ISNULL(ms.minimum_qty, dc.min_stock_level) AS minimum,
        (SELECT COUNT(*) FROM maintenance.spare_part_inventory spi
         WHERE spi.component_def_id = dc.id AND spi.is_active = 1 AND spi.status = 'disponible') AS available,
        (SELECT COUNT(*) FROM maintenance.spare_part_inventory spi
         WHERE spi.component_def_id = dc.id AND spi.is_active = 1 AND spi.status NOT IN ('chatarra','cuarentena')) AS total_active,
        CASE
            WHEN (SELECT COUNT(*) FROM maintenance.spare_part_inventory spi
                  WHERE spi.component_def_id = dc.id AND spi.is_active = 1 AND spi.status = 'disponible') = 0
                 AND ISNULL(ms.minimum_qty, dc.min_stock_level) > 0 THEN 'CRITICO'
            WHEN (SELECT COUNT(*) FROM maintenance.spare_part_inventory spi
                  WHERE spi.component_def_id = dc.id AND spi.is_active = 1 AND spi.status = 'disponible')
                 < ISNULL(ms.minimum_qty, dc.min_stock_level) THEN 'BAJO'
            ELSE 'OK'
        END AS status
    FROM engineering.die_components dc
    LEFT JOIN maintenance.spare_part_minimum_stock ms ON ms.component_def_id = dc.id AND ms.is_active = 1 AND ms.die_id IS NULL
    WHERE dc.die_id = @die_id AND dc.is_active = 1
    ORDER BY dc.position_code;
END;




GO
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
CREATE OR ALTER PROCEDURE maintenance.sp_register_incident
    @incident_type      VARCHAR(100),
    @severity           VARCHAR(20),
    @task_name          NVARCHAR(100),
    @task_type          VARCHAR(50),
    @error_code         INT = NULL,
    @error_message      NVARCHAR(MAX),
    @error_details      NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    BEGIN TRY
        
    SET NOCOUNT ON;

    INSERT INTO maintenance.maintenance_incidents (
        incident_type, severity, task_name, task_type,
        error_code, error_message, error_details
    )
    VALUES (
        @incident_type, @severity, @task_name, @task_type,
        @error_code, @error_message, @error_details
    );

    -- Marcar último reporte como crítico si es CRITICAL o HIGH
    IF @severity IN ('CRITICAL', 'HIGH')
    BEGIN
        UPDATE maintenance.maintenance_reports
        SET critical_incident = 1
        WHERE id = (SELECT MAX(id) FROM maintenance.maintenance_reports);
    END

    PRINT '[OK] Incidencia registrada: ' + @incident_type + ' (' + @severity + ')';

    END TRY
    BEGIN CATCH
        INSERT INTO dbo.sp_error_log (sp_schema, sp_name, error_number, error_severity, error_state, error_line, error_message)
        VALUES ('maintenance', 'sp_register_incident', ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_LINE(), ERROR_MESSAGE());
        THROW;
    END CATCH
END



GO
-- ##### POLITICAS RLS (multi-tenant company/dept/demo) #####
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_maintenance_spare_part_lot_traceability')
EXEC('CREATE SECURITY POLICY dbo.sp_rls_maintenance_spare_part_lot_traceability
  ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON maintenance.spare_part_lot_traceability,
  ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON maintenance.spare_part_lot_traceability AFTER INSERT,
  ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON maintenance.spare_part_lot_traceability AFTER UPDATE,
  ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON maintenance.spare_part_lot_traceability BEFORE UPDATE,
  ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON maintenance.spare_part_lot_traceability BEFORE DELETE
  WITH (STATE = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_maintenance_spare_part_inventory')
EXEC('CREATE SECURITY POLICY dbo.sp_rls_maintenance_spare_part_inventory
  ADD FILTER PREDICATE [dbo].[fn_rls_company_and_demo]([company_id],[is_demo_data]) ON maintenance.spare_part_inventory
  WITH (STATE = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_maintenance_spare_part_movements')
EXEC('CREATE SECURITY POLICY dbo.sp_rls_maintenance_spare_part_movements
  ADD FILTER PREDICATE [dbo].[fn_rls_company_and_demo]([company_id],[is_demo_data]) ON maintenance.spare_part_movements
  WITH (STATE = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_maintenance_spare_part_reorder_drafts')
EXEC('CREATE SECURITY POLICY maintenance.sp_rls_maintenance_spare_part_reorder_drafts
  ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON maintenance.spare_part_reorder_drafts
  WITH (STATE = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_spare_part_approvals')
EXEC('CREATE SECURITY POLICY engineering.sp_rls_spare_part_approvals
  ADD FILTER PREDICATE [dbo].[fn_rls_dept_company_demo]([department_id],[company_id],[is_demo_data]) ON engineering.spare_part_approvals,
  ADD BLOCK PREDICATE [dbo].[fn_rls_dept_company_demo]([department_id],[company_id],[is_demo_data]) ON engineering.spare_part_approvals AFTER INSERT,
  ADD BLOCK PREDICATE [dbo].[fn_rls_dept_company_demo]([department_id],[company_id],[is_demo_data]) ON engineering.spare_part_approvals AFTER UPDATE,
  ADD BLOCK PREDICATE [dbo].[fn_rls_dept_company_demo]([department_id],[company_id],[is_demo_data]) ON engineering.spare_part_approvals BEFORE UPDATE,
  ADD BLOCK PREDICATE [dbo].[fn_rls_dept_company_demo]([department_id],[company_id],[is_demo_data]) ON engineering.spare_part_approvals BEFORE DELETE
  WITH (STATE = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_maintenance_work_order_spare_parts')
EXEC('CREATE SECURITY POLICY dbo.sp_rls_maintenance_work_order_spare_parts
  ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON maintenance.work_order_spare_parts,
  ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON maintenance.work_order_spare_parts AFTER INSERT,
  ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON maintenance.work_order_spare_parts AFTER UPDATE,
  ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON maintenance.work_order_spare_parts BEFORE UPDATE,
  ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON maintenance.work_order_spare_parts BEFORE DELETE
  WITH (STATE = ON)');
GO

IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_maintenance_approval_proposals')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_maintenance_approval_proposals] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [maintenance].[approval_proposals]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_maintenance_stock_levels')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_maintenance_stock_levels] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [maintenance].[stock_levels]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_maintenance_stock_movements')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_maintenance_stock_movements] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [maintenance].[stock_movements]
WITH (STATE = ON, SCHEMABINDING = ON)');
GO
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_maintenance_stock_reservations')
EXEC('CREATE SECURITY POLICY [dbo].[sp_rls_maintenance_stock_reservations] 
ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [maintenance].[stock_reservations],
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [maintenance].[stock_reservations] AFTER INSERT,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [maintenance].[stock_reservations] AFTER UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [maintenance].[stock_reservations] BEFORE UPDATE,
ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id]) ON [maintenance].[stock_reservations] BEFORE DELETE
WITH (STATE = ON, SCHEMABINDING = ON)');
GO

/* ===== VERIFY: objetos del modulo presentes ===== */
PRINT '=== modulo recambios-troqueles: inventario ===';
SELECT 'tablas' AS tipo, COUNT(*) AS n FROM sys.tables WHERE schema_id=SCHEMA_ID('maintenance') AND name IN ('spare_part_inventory','sharpening_records','spare_part_movements','spare_part_reorder_drafts','approval_proposals','spare_part_attachments','spare_part_cost_entries','spare_part_locations','spare_part_lot_traceability','spare_part_minimum_stock','spare_obsolescence_reviews','stock_levels','stock_movements','stock_reservations');
SELECT 'procs' AS tipo, COUNT(*) AS n FROM sys.procedures WHERE schema_id=SCHEMA_ID('maintenance') AND name IN ('sp_register_sharpening','sp_generate_reorder_drafts','sp_move_spare_part','sp_predictive_reorder','sp_recalc_spare_costs','sp_check_spare_stock','sp_register_incident');
SELECT 'rls_policies' AS tipo, COUNT(*) AS n FROM sys.security_policies WHERE name LIKE '%spare%';
GO


-- ############################################################################
-- ############################################################################
-- ###  APENDICE DE REFERENCIA  (NO EJECUTABLE - todo en comentarios)        ###
-- ###  "Lo mejor de los dos" (Director 2026-06-21): este UNICO archivo de   ###
-- ###  modulo absorbe el valor de los dos ficheros que antes competian:     ###
-- ###    A) spare_parts.sql        = DISENO-OBJETIVO (to-be, NO desplegado)  ###
-- ###    C) SPARE_PARTS_QUERIES.sql= queries operativas (apuntan al diseno)  ###
-- ###  Originales archivados en core/database/modules/obsoleto/ (norma:      ###
-- ###  nunca borrar -> mover a obsoleto). El generador regenera SOLO el      ###
-- ###  cuerpo ejecutable de arriba desde la BD; este apendice se preserva.   ###
-- ############################################################################

-- ============================================================================
-- (B) MAPEO  vivo/as-is (este modulo)  <->  diseno-objetivo/to-be (spare_parts.sql)
-- ----------------------------------------------------------------------------
--   to-be spare_parts        ->  as-is: master.normalized_components (catalogo)
--                                      + maintenance.spare_part_inventory (instancias)
--   to-be spare_inventory     ->  as-is: maintenance.stock_levels (stock x almacen)
--                                      + maintenance.spare_part_inventory
--   to-be spare_movements     ->  as-is: maintenance.spare_part_movements
--                                      + maintenance.stock_movements (hash/append-only)
--   to-be spare_subcontract   ->  as-is: NO existe equivalente directo; el flujo de
--                                      aprobacion vive en maintenance.approval_proposals
--                                      + engineering.spare_part_approvals (RLS)
--   RLS to-be dome_iam.fn_rls_filter_by_company_guid -> as-is dbo.fn_rls_* (modulo seguridad)
--   Migracion vivo->diseno = refactor grande POST-IATF (no big-bang antes 2026-07-28 = Biblia 1).
-- ============================================================================
-- ============================================================================
-- (A) DISENO-OBJETIVO (spare_parts.sql, Director 2026-06-13) - NO desplegado
--     Para desplegar POST-IATF: ver original en obsoleto/, descomentar por fases.
-- ============================================================================
-- -- =============================================================================
-- -- spare_parts.sql - Módulo Recambios Completo
-- -- =============================================================================
-- -- Autor: Xavier Fontcuberta (Director PaverOS)
-- -- Fecha: 2026-06-13
-- -- Versión: 1.0 MODULAR
-- --
-- -- Objetivo:
-- --   Crear tablas, triggers, RLS, índices e índices para gestión integral
-- --   de recambios (repuestos) en el sistema PaverOS. Este módulo es copy-paste
-- --   listo para ejecutar en SSMS y está integrado con:
-- --     - Trazabilidad completa (lote material, movimientos, auditoría)
-- --     - Dual-modo IMPLEMENTACION/REAL
-- --     - RLS por company (fn_rls_filter_by_company_guid)
-- --     - Triggers audit + Inventory actualización automática
-- --     - Índices optimizados para búsqueda, movimientos, warehouse
-- --
-- -- TABLAS:
-- --   - spare_parts (master: defn. recambio, supplier, cost, lead_time)
-- --   - spare_inventory (warehouse: stock por almacén, cantidad disponible)
-- --   - spare_movements (audit trail: movimientos entre almacenes, motivos)
-- --   - spare_subcontract (linked: subcontratos fabricación recambios)
-- --   - spare_part_lot_traceability (linked: lotes material origen, IATF)
-- --
-- -- TRIGGERS:
-- --   - tr_spare_inventory_update (spare_movements INSERT → spare_inventory.available)
-- --   - tr_spare_audit (spare_parts INSERT/UPDATE/DELETE → dome_audit)
-- --   - tr_spare_movement_audit (spare_movements INSERT → audit trail)
-- --   - tr_spare_inventory_reserved_check (CHECK constraint via trigger)
-- --
-- -- RLS: fn_rls_filter_by_company_guid (hereda de dome_iam)
-- -- ÍNDICES: part_number, warehouse+available, timestamp DESC, company_id
-- --
-- -- FK INTER-MÓDULOS:
-- --   - spare_parts.die_id → engineering.dies
-- --   - spare_parts.supplier_id → master.suppliers
-- --   - spare_parts.company_id → box00_adn.companies
-- --   - spare_inventory.warehouse_id → logistics.warehouses
-- --   - spare_subcontract.subcontractor_id → master.subcontractors
-- --   - spare_movements.part_id → spare_parts (self)
-- --
-- -- COMPATIBILIDAD:
-- --   - Dual-modo: is_demo_data BIT (para IMPLEMENTACION vs REAL)
-- --   - Auditoría IATF: columnas created/modified/last_verified_at
-- --   - Seguridad: RLS automático, user_company_id_guid filtro
-- --
-- -- =============================================================================
-- 
-- SET NOCOUNT ON;
-- SET QUOTED_IDENTIFIER ON;
-- SET ANSI_NULLS ON;
-- SET ANSI_PADDING ON;
-- SET ANSI_WARNINGS ON;
-- SET CONCAT_NULL_YIELDS_NULL ON;
-- SET ARITHABORT ON;
-- SET XACT_ABORT ON;
-- GO
-- 
-- PRINT '╔═══════════════════════════════════════════════════════════════════════════╗';
-- PRINT '║ MÓDULO SPARE_PARTS v1.0 — Creación tablas + triggers + RLS + índices     ║';
-- PRINT '╚═══════════════════════════════════════════════════════════════════════════╝';
-- PRINT '';
-- 
-- -- =============================================================================
-- -- PASO 1: CREATE SCHEMA IF NOT EXISTS
-- -- =============================================================================
-- PRINT 'PASO 1: Crear schema maintenance si no existe...';
-- 
-- IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'maintenance')
-- BEGIN
--     EXEC sp_executesql N'CREATE SCHEMA maintenance';
--     PRINT '  ✓ Schema maintenance creado';
-- END
-- ELSE
--     PRINT '  ✓ Schema maintenance ya existe';
-- 
-- GO
-- 
-- -- =============================================================================
-- -- PASO 2: CREATE TABLE spare_parts
-- -- =============================================================================
-- PRINT 'PASO 2: Crear tabla spare_parts...';
-- 
-- IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE object_id = OBJECT_ID('maintenance.spare_parts'))
-- BEGIN
--     CREATE TABLE maintenance.spare_parts (
--         id UNIQUEIDENTIFIER PRIMARY KEY NONCLUSTERED DEFAULT (NEWID()),
--         company_id UNIQUEIDENTIFIER NOT NULL,
--         die_id UNIQUEIDENTIFIER NULL,
--         part_number NVARCHAR(100) NOT NULL,
--         name NVARCHAR(255) NOT NULL,
--         description NVARCHAR(MAX) NULL,
--         supplier_id UNIQUEIDENTIFIER NULL,
--         cost DECIMAL(18, 6) NOT NULL DEFAULT 0.00,
--         currency_code CHAR(3) NOT NULL DEFAULT 'EUR',
--         lead_time_days INT NOT NULL DEFAULT 14,
--         status NVARCHAR(20) NOT NULL DEFAULT 'ACTIVE'
--             CHECK (status IN ('ACTIVE', 'OBSOLETE', 'DISCONTINUED', 'SUSPENDED')),
--         reorder_level INT NOT NULL DEFAULT 5,
--         reorder_quantity INT NOT NULL DEFAULT 20,
-- 
--         -- Dual-mode (IMPLEMENTACION vs REAL)
--         is_demo_data BIT NOT NULL DEFAULT 0,
-- 
--         -- Auditoría IATF
--         created_at DATETIME2(3) NOT NULL DEFAULT SYSUTCDATETIME(),
--         created_by NVARCHAR(128) NOT NULL DEFAULT SYSTEM_USER,
--         modified_at DATETIME2(3) NOT NULL DEFAULT SYSUTCDATETIME(),
--         modified_by NVARCHAR(128) NOT NULL DEFAULT SYSTEM_USER,
--         last_verified_at DATETIME2(3) NULL,
--         verified_by NVARCHAR(128) NULL,
-- 
--         -- Integridad y version-tracking
--         row_version ROWVERSION,
-- 
--         -- ForeignKeys
--         CONSTRAINT FK_sp_company FOREIGN KEY (company_id)
--             REFERENCES box00_adn.companies(id),
--         CONSTRAINT FK_sp_die FOREIGN KEY (die_id)
--             REFERENCES engineering.dies(id),
--         CONSTRAINT FK_sp_supplier FOREIGN KEY (supplier_id)
--             REFERENCES master.suppliers(id),
-- 
--         -- UK: part_number + company (no duplicados por empresa)
--         CONSTRAINT UQ_sp_partnumber_company UNIQUE (part_number, company_id)
--     );
-- 
--     -- Índice clustered en company_id + part_number para RLS rápido
--     CREATE CLUSTERED INDEX IX_sp_company_part
--         ON maintenance.spare_parts (company_id, part_number);
-- 
--     PRINT '  ✓ Tabla spare_parts creada';
-- END
-- ELSE
--     PRINT '  ✓ Tabla spare_parts ya existe';
-- 
-- GO
-- 
-- -- =============================================================================
-- -- PASO 3: CREATE TABLE spare_inventory
-- -- =============================================================================
-- PRINT 'PASO 3: Crear tabla spare_inventory...';
-- 
-- IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE object_id = OBJECT_ID('maintenance.spare_inventory'))
-- BEGIN
--     CREATE TABLE maintenance.spare_inventory (
--         id UNIQUEIDENTIFIER PRIMARY KEY NONCLUSTERED DEFAULT (NEWID()),
--         company_id UNIQUEIDENTIFIER NOT NULL,
--         part_id UNIQUEIDENTIFIER NOT NULL,
--         warehouse_id UNIQUEIDENTIFIER NOT NULL,
-- 
--         quantity INT NOT NULL DEFAULT 0
--             CHECK (quantity >= 0),
--         reserved INT NOT NULL DEFAULT 0
--             CHECK (reserved >= 0),
--         available AS (quantity - reserved) PERSISTED,
-- 
--         -- Última transacción
--         last_movement DATETIME2(3) NULL,
--         last_movement_type NVARCHAR(20) NULL,
-- 
--         -- Dual-mode
--         is_demo_data BIT NOT NULL DEFAULT 0,
-- 
--         -- Auditoría
--         created_at DATETIME2(3) NOT NULL DEFAULT SYSUTCDATETIME(),
--         created_by NVARCHAR(128) NOT NULL DEFAULT SYSTEM_USER,
--         modified_at DATETIME2(3) NOT NULL DEFAULT SYSUTCDATETIME(),
--         modified_by NVARCHAR(128) NOT NULL DEFAULT SYSTEM_USER,
-- 
--         row_version ROWVERSION,
-- 
--         CONSTRAINT FK_si_company FOREIGN KEY (company_id)
--             REFERENCES box00_adn.companies(id),
--         CONSTRAINT FK_si_part FOREIGN KEY (part_id)
--             REFERENCES maintenance.spare_parts(id) ON DELETE CASCADE,
--         CONSTRAINT FK_si_warehouse FOREIGN KEY (warehouse_id)
--             REFERENCES logistics.warehouses(id),
-- 
--         -- UK: un registro por part+warehouse+company
--         CONSTRAINT UQ_si_part_warehouse UNIQUE (part_id, warehouse_id, company_id)
--     );
-- 
--     CREATE CLUSTERED INDEX IX_si_company_part
--         ON maintenance.spare_inventory (company_id, part_id);
-- 
--     PRINT '  ✓ Tabla spare_inventory creada';
-- END
-- ELSE
--     PRINT '  ✓ Tabla spare_inventory ya existe';
-- 
-- GO
-- 
-- -- =============================================================================
-- -- PASO 4: CREATE TABLE spare_movements
-- -- =============================================================================
-- PRINT 'PASO 4: Crear tabla spare_movements...';
-- 
-- IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE object_id = OBJECT_ID('maintenance.spare_movements'))
-- BEGIN
--     CREATE TABLE maintenance.spare_movements (
--         id UNIQUEIDENTIFIER PRIMARY KEY NONCLUSTERED DEFAULT (NEWID()),
--         company_id UNIQUEIDENTIFIER NOT NULL,
--         part_id UNIQUEIDENTIFIER NOT NULL,
-- 
--         movement_type NVARCHAR(20) NOT NULL
--             CHECK (movement_type IN ('INBOUND', 'OUTBOUND', 'TRANSFER', 'ADJUSTMENT', 'RETURN', 'SCRAP')),
--         quantity INT NOT NULL
--             CHECK (quantity > 0),
-- 
--         from_warehouse UNIQUEIDENTIFIER NULL,
--         to_warehouse UNIQUEIDENTIFIER NULL,
-- 
--         reason NVARCHAR(255) NOT NULL,
--         reference_id UNIQUEIDENTIFIER NULL, -- FK a work_orders.id, production_orders.id, etc.
--         reference_type NVARCHAR(50) NULL,   -- 'WORK_ORDER', 'PRODUCTION_ORDER', 'QUALITY_HOLD'
-- 
--         -- Trazabilidad material IATF
--         lot_id UNIQUEIDENTIFIER NULL,       -- FK materials.material_lots
--         lot_trace_id UNIQUEIDENTIFIER NULL, -- FK spare_part_lot_traceability
-- 
--         -- Dual-mode
--         is_demo_data BIT NOT NULL DEFAULT 0,
-- 
--         -- Auditoría temporal (timestamp DESC)
--         created_at DATETIME2(3) NOT NULL DEFAULT SYSUTCDATETIME(),
--         created_by NVARCHAR(128) NOT NULL DEFAULT SYSTEM_USER,
-- 
--         row_version ROWVERSION,
-- 
--         CONSTRAINT FK_spm_company FOREIGN KEY (company_id)
--             REFERENCES box00_adn.companies(id),
--         CONSTRAINT FK_spm_part FOREIGN KEY (part_id)
--             REFERENCES maintenance.spare_parts(id),
--         CONSTRAINT FK_spm_from_warehouse FOREIGN KEY (from_warehouse)
--             REFERENCES logistics.warehouses(id),
--         CONSTRAINT FK_spm_to_warehouse FOREIGN KEY (to_warehouse)
--             REFERENCES logistics.warehouses(id),
-- 
--         -- FK opcionales IATF (NOCHECK si no existen todavía)
--         CONSTRAINT FK_spm_lot FOREIGN KEY (lot_id)
--             REFERENCES materials.material_lots(id)
--     );
-- 
--     CREATE CLUSTERED INDEX IX_spm_timestamp
--         ON maintenance.spare_movements (company_id, created_at DESC);
-- 
--     PRINT '  ✓ Tabla spare_movements creada';
-- END
-- ELSE
--     PRINT '  ✓ Tabla spare_movements ya existe';
-- 
-- GO
-- 
-- -- =============================================================================
-- -- PASO 5: CREATE TABLE spare_subcontract
-- -- =============================================================================
-- PRINT 'PASO 5: Crear tabla spare_subcontract...';
-- 
-- IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE object_id = OBJECT_ID('maintenance.spare_subcontract'))
-- BEGIN
--     CREATE TABLE maintenance.spare_subcontract (
--         id UNIQUEIDENTIFIER PRIMARY KEY NONCLUSTERED DEFAULT (NEWID()),
--         company_id UNIQUEIDENTIFIER NOT NULL,
--         part_id UNIQUEIDENTIFIER NOT NULL,
--         subcontractor_id UNIQUEIDENTIFIER NOT NULL,
-- 
--         status NVARCHAR(20) NOT NULL DEFAULT 'QUOTED'
--             CHECK (status IN ('QUOTED', 'ORDERED', 'MANUFACTURING', 'QUALITY_CHECK', 'DELIVERED', 'CANCELLED')),
-- 
--         quantity_ordered INT NOT NULL DEFAULT 1,
--         unit_cost DECIMAL(18, 6) NOT NULL DEFAULT 0.00,
--         currency_code CHAR(3) NOT NULL DEFAULT 'EUR',
-- 
--         start_date DATE NOT NULL DEFAULT CAST(SYSUTCDATETIME() AS DATE),
--         delivery_date DATE NOT NULL,
--         actual_delivery_date DATE NULL,
-- 
--         -- Trazabilidad IATF
--         drawing_version NVARCHAR(50) NULL,
--         material_specification NVARCHAR(MAX) NULL,
--         quality_agreement_reference NVARCHAR(255) NULL,
-- 
--         -- Dual-mode
--         is_demo_data BIT NOT NULL DEFAULT 0,
-- 
--         -- Auditoría
--         created_at DATETIME2(3) NOT NULL DEFAULT SYSUTCDATETIME(),
--         created_by NVARCHAR(128) NOT NULL DEFAULT SYSTEM_USER,
--         modified_at DATETIME2(3) NOT NULL DEFAULT SYSUTCDATETIME(),
--         modified_by NVARCHAR(128) NOT NULL DEFAULT SYSTEM_USER,
-- 
--         row_version ROWVERSION,
-- 
--         CONSTRAINT FK_ss_company FOREIGN KEY (company_id)
--             REFERENCES box00_adn.companies(id),
--         CONSTRAINT FK_ss_part FOREIGN KEY (part_id)
--             REFERENCES maintenance.spare_parts(id) ON DELETE CASCADE,
--         CONSTRAINT FK_ss_subcontractor FOREIGN KEY (subcontractor_id)
--             REFERENCES master.subcontractors(id),
-- 
--         CONSTRAINT CK_ss_dates CHECK (start_date <= delivery_date)
--     );
-- 
--     CREATE CLUSTERED INDEX IX_ss_company_part
--         ON maintenance.spare_subcontract (company_id, part_id);
-- 
--     PRINT '  ✓ Tabla spare_subcontract creada';
-- END
-- ELSE
--     PRINT '  ✓ Tabla spare_subcontract ya existe';
-- 
-- GO
-- 
-- -- =============================================================================
-- -- PASO 6: CREAR ÍNDICES ADICIONALES (Performance)
-- -- =============================================================================
-- PRINT 'PASO 6: Crear índices adicionales...';
-- 
-- -- spare_parts.part_number (búsqueda rápida)
-- IF NOT EXISTS (SELECT 1 FROM sys.indexes
--     WHERE name = 'IX_sp_part_number' AND object_id = OBJECT_ID('maintenance.spare_parts'))
-- BEGIN
--     CREATE NONCLUSTERED INDEX IX_sp_part_number
--         ON maintenance.spare_parts (part_number)
--         INCLUDE (id, name, cost, status);
--     PRINT '  ✓ Índice IX_sp_part_number creado';
-- END
-- ELSE
--     PRINT '  ✓ Índice IX_sp_part_number ya existe';
-- 
-- -- spare_inventory: warehouse + available desc
-- IF NOT EXISTS (SELECT 1 FROM sys.indexes
--     WHERE name = 'IX_si_warehouse_available' AND object_id = OBJECT_ID('maintenance.spare_inventory'))
-- BEGIN
--     CREATE NONCLUSTERED INDEX IX_si_warehouse_available
--         ON maintenance.spare_inventory (warehouse_id, available DESC)
--         INCLUDE (part_id, quantity, reserved)
--         WHERE available > 0;
--     PRINT '  ✓ Índice IX_si_warehouse_available creado';
-- END
-- ELSE
--     PRINT '  ✓ Índice IX_si_warehouse_available ya existe';
-- 
-- -- spare_movements: part_id + timestamp para auditoría rápida
-- IF NOT EXISTS (SELECT 1 FROM sys.indexes
--     WHERE name = 'IX_spm_part_timestamp' AND object_id = OBJECT_ID('maintenance.spare_movements'))
-- BEGIN
--     CREATE NONCLUSTERED INDEX IX_spm_part_timestamp
--         ON maintenance.spare_movements (part_id, created_at DESC)
--         INCLUDE (movement_type, quantity, reason);
--     PRINT '  ✓ Índice IX_spm_part_timestamp creado';
-- END
-- ELSE
--     PRINT '  ✓ Índice IX_spm_part_timestamp ya existe';
-- 
-- -- spare_subcontract: delivery_date (próximas llegadas)
-- IF NOT EXISTS (SELECT 1 FROM sys.indexes
--     WHERE name = 'IX_ss_delivery_date' AND object_id = OBJECT_ID('maintenance.spare_subcontract'))
-- BEGIN
--     CREATE NONCLUSTERED INDEX IX_ss_delivery_date
--         ON maintenance.spare_subcontract (delivery_date)
--         INCLUDE (part_id, status, quantity_ordered)
--         WHERE status NOT IN ('DELIVERED', 'CANCELLED');
--     PRINT '  ✓ Índice IX_ss_delivery_date creado';
-- END
-- ELSE
--     PRINT '  ✓ Índice IX_ss_delivery_date ya existe';
-- 
-- GO
-- 
-- -- =============================================================================
-- -- PASO 7: CREAR TRIGGERS
-- -- =============================================================================
-- PRINT 'PASO 7: Crear triggers...';
-- 
-- -- TRIGGER 1: tr_spare_inventory_update
-- --   Cuando se inserta un movimiento en spare_movements, actualizar spare_inventory.quantity
-- PRINT '  • Creando tr_spare_inventory_update...';
-- 
-- IF EXISTS (SELECT 1 FROM sys.triggers WHERE name = 'tr_spare_inventory_update'
--     AND parent_class_desc = 'OBJECT_OR_COLUMN')
-- BEGIN
--     DROP TRIGGER maintenance.tr_spare_inventory_update;
-- END
-- 
-- CREATE TRIGGER maintenance.tr_spare_inventory_update
--     ON maintenance.spare_movements
--     AFTER INSERT
-- AS
-- BEGIN
--     SET NOCOUNT ON;
-- 
--     DECLARE @err_msg NVARCHAR(2000);
-- 
--     BEGIN TRY
--         -- INBOUND: +quantity
--         UPDATE si
--         SET si.quantity = si.quantity + i.quantity,
--             si.last_movement = i.created_at,
--             si.last_movement_type = i.movement_type,
--             si.modified_at = SYSUTCDATETIME(),
--             si.modified_by = SYSTEM_USER
--         FROM maintenance.spare_inventory si
--         INNER JOIN inserted i ON si.part_id = i.part_id
--             AND i.movement_type = 'INBOUND'
--             AND i.to_warehouse = si.warehouse_id;
-- 
--         -- OUTBOUND / TRANSFER / SCRAP: -quantity
--         UPDATE si
--         SET si.quantity = CASE
--                 WHEN si.quantity - i.quantity < 0 THEN 0
--                 ELSE si.quantity - i.quantity
--             END,
--             si.last_movement = i.created_at,
--             si.last_movement_type = i.movement_type,
--             si.modified_at = SYSUTCDATETIME(),
--             si.modified_by = SYSTEM_USER
--         FROM maintenance.spare_inventory si
--         INNER JOIN inserted i ON si.part_id = i.part_id
--             AND i.movement_type IN ('OUTBOUND', 'TRANSFER', 'SCRAP', 'RETURN')
--             AND i.from_warehouse = si.warehouse_id;
-- 
--         -- ADJUSTMENT: delta aplicado
--         UPDATE si
--         SET si.quantity = si.quantity + i.quantity,
--             si.last_movement = i.created_at,
--             si.last_movement_type = 'ADJUSTMENT',
--             si.modified_at = SYSUTCDATETIME(),
--             si.modified_by = SYSTEM_USER
--         FROM maintenance.spare_inventory si
--         INNER JOIN inserted i ON si.part_id = i.part_id
--             AND i.movement_type = 'ADJUSTMENT'
--             AND i.to_warehouse = si.warehouse_id;
--     END TRY
--     BEGIN CATCH
--         SET @err_msg = ERROR_MESSAGE();
--         RAISERROR('tr_spare_inventory_update: %s', 16, 1, @err_msg);
--     END CATCH
-- END;
-- GO
-- 
-- PRINT '  ✓ tr_spare_inventory_update creado';
-- 
-- -- TRIGGER 2: tr_spare_audit
-- --   Log INSERT/UPDATE/DELETE en dome_audit.spare_parts_audit
-- PRINT '  • Creando tr_spare_audit...';
-- 
-- IF EXISTS (SELECT 1 FROM sys.triggers WHERE name = 'tr_spare_audit'
--     AND parent_class_desc = 'OBJECT_OR_COLUMN')
-- BEGIN
--     DROP TRIGGER maintenance.tr_spare_audit;
-- END
-- 
-- CREATE TRIGGER maintenance.tr_spare_audit
--     ON maintenance.spare_parts
--     AFTER INSERT, UPDATE, DELETE
-- AS
-- BEGIN
--     SET NOCOUNT ON;
-- 
--     DECLARE @operation NVARCHAR(10);
--     DECLARE @count_affected INT;
-- 
--     SELECT @count_affected = COUNT(*) FROM inserted;
--     IF @count_affected = 0
--         SELECT @count_affected = COUNT(*) FROM deleted;
-- 
--     -- Determinar operación
--     IF EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
--         SET @operation = 'UPDATE';
--     ELSE IF EXISTS (SELECT 1 FROM inserted)
--         SET @operation = 'INSERT';
--     ELSE IF EXISTS (SELECT 1 FROM deleted)
--         SET @operation = 'DELETE';
-- 
--     -- Guardar en dome_audit si existe la tabla
--     IF OBJECT_ID('dome_audit.spare_parts_audit', 'U') IS NOT NULL
--     BEGIN
--         INSERT INTO dome_audit.spare_parts_audit (
--             operation, part_id, company_id, part_number, name,
--             supplier_id, cost, status, created_at, audit_timestamp, audit_user
--         )
--         SELECT
--             @operation,
--             ISNULL(i.id, d.id),
--             ISNULL(i.company_id, d.company_id),
--             ISNULL(i.part_number, d.part_number),
--             ISNULL(i.name, d.name),
--             ISNULL(i.supplier_id, d.supplier_id),
--             ISNULL(i.cost, d.cost),
--             ISNULL(i.status, d.status),
--             ISNULL(i.created_at, d.created_at),
--             SYSUTCDATETIME(),
--             SYSTEM_USER
--         FROM inserted i
--         FULL OUTER JOIN deleted d ON i.id = d.id;
--     END
-- END;
-- GO
-- 
-- PRINT '  ✓ tr_spare_audit creado';
-- 
-- -- TRIGGER 3: tr_spare_movement_audit
-- --   Log detallado de cada movimiento
-- PRINT '  • Creando tr_spare_movement_audit...';
-- 
-- IF EXISTS (SELECT 1 FROM sys.triggers WHERE name = 'tr_spare_movement_audit'
--     AND parent_class_desc = 'OBJECT_OR_COLUMN')
-- BEGIN
--     DROP TRIGGER maintenance.tr_spare_movement_audit;
-- END
-- 
-- CREATE TRIGGER maintenance.tr_spare_movement_audit
--     ON maintenance.spare_movements
--     AFTER INSERT
-- AS
-- BEGIN
--     SET NOCOUNT ON;
-- 
--     IF OBJECT_ID('dome_audit.spare_movements_audit', 'U') IS NOT NULL
--     BEGIN
--         INSERT INTO dome_audit.spare_movements_audit (
--             movement_id, company_id, part_id, movement_type, quantity,
--             from_warehouse, to_warehouse, reason, created_at, audit_timestamp, audit_user
--         )
--         SELECT
--             i.id, i.company_id, i.part_id, i.movement_type, i.quantity,
--             i.from_warehouse, i.to_warehouse, i.reason, i.created_at,
--             SYSUTCDATETIME(), SYSTEM_USER
--         FROM inserted i;
--     END
-- END;
-- GO
-- 
-- PRINT '  ✓ tr_spare_movement_audit creado';
-- 
-- GO
-- 
-- -- =============================================================================
-- -- PASO 8: SETUP RLS (Row-Level Security)
-- -- =============================================================================
-- PRINT 'PASO 8: Configurar RLS...';
-- 
-- -- Crear función de filtro RLS (si no existe)
-- IF OBJECT_ID('dome_iam.fn_rls_filter_by_company_guid', 'IF') IS NOT NULL
-- BEGIN
--     PRINT '  ✓ Función RLS fn_rls_filter_by_company_guid ya existe';
-- END
-- ELSE
-- BEGIN
--     PRINT '  ! ADVERTENCIA: fn_rls_filter_by_company_guid no existe. ';
--     PRINT '    Asegúrese de que dome_iam schema esté creado y la función exista.';
--     PRINT '    RLS no se habilitará hasta que la función exista.';
-- END
-- 
-- -- Aplicar RLS a spare_parts
-- IF OBJECT_ID('dome_iam.fn_rls_filter_by_company_guid', 'IF') IS NOT NULL
-- BEGIN
--     IF NOT EXISTS (
--         SELECT 1 FROM sys.security_policies
--         WHERE name = 'sp_rls_spare_parts'
--     )
--     BEGIN
--         CREATE SECURITY POLICY sp_rls_spare_parts
--             ADD FILTER PREDICATE dome_iam.fn_rls_filter_by_company_guid(company_id)
--             ON maintenance.spare_parts;
--         PRINT '  ✓ RLS habilitado en spare_parts';
--     END
--     ELSE
--         PRINT '  ✓ RLS ya existe en spare_parts';
-- 
--     -- Aplicar RLS a spare_inventory
--     IF NOT EXISTS (
--         SELECT 1 FROM sys.security_policies
--         WHERE name = 'sp_rls_spare_inventory'
--     )
--     BEGIN
--         CREATE SECURITY POLICY sp_rls_spare_inventory
--             ADD FILTER PREDICATE dome_iam.fn_rls_filter_by_company_guid(company_id)
--             ON maintenance.spare_inventory;
--         PRINT '  ✓ RLS habilitado en spare_inventory';
--     END
--     ELSE
--         PRINT '  ✓ RLS ya existe en spare_inventory';
-- 
--     -- Aplicar RLS a spare_movements
--     IF NOT EXISTS (
--         SELECT 1 FROM sys.security_policies
--         WHERE name = 'sp_rls_spare_movements'
--     )
--     BEGIN
--         CREATE SECURITY POLICY sp_rls_spare_movements
--             ADD FILTER PREDICATE dome_iam.fn_rls_filter_by_company_guid(company_id)
--             ON maintenance.spare_movements;
--         PRINT '  ✓ RLS habilitado en spare_movements';
--     END
--     ELSE
--         PRINT '  ✓ RLS ya existe en spare_movements';
-- 
--     -- Aplicar RLS a spare_subcontract
--     IF NOT EXISTS (
--         SELECT 1 FROM sys.security_policies
--         WHERE name = 'sp_rls_spare_subcontract'
--     )
--     BEGIN
--         CREATE SECURITY POLICY sp_rls_spare_subcontract
--             ADD FILTER PREDICATE dome_iam.fn_rls_filter_by_company_guid(company_id)
--             ON maintenance.spare_subcontract;
--         PRINT '  ✓ RLS habilitado en spare_subcontract';
--     END
--     ELSE
--         PRINT '  ✓ RLS ya existe en spare_subcontract';
-- END
-- 
-- GO
-- 
-- -- =============================================================================
-- -- PASO 9: CREAR TABLAS DE AUDITORÍA SI NO EXISTEN
-- -- =============================================================================
-- PRINT 'PASO 9: Crear tablas de auditoría en dome_audit...';
-- 
-- IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'dome_audit')
-- BEGIN
--     EXEC sp_executesql N'CREATE SCHEMA dome_audit';
--     PRINT '  ✓ Schema dome_audit creado';
-- END
-- ELSE
--     PRINT '  ✓ Schema dome_audit ya existe';
-- 
-- IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE object_id = OBJECT_ID('dome_audit.spare_parts_audit'))
-- BEGIN
--     CREATE TABLE dome_audit.spare_parts_audit (
--         audit_id BIGINT IDENTITY(1,1) PRIMARY KEY,
--         operation NVARCHAR(10),
--         part_id UNIQUEIDENTIFIER,
--         company_id UNIQUEIDENTIFIER,
--         part_number NVARCHAR(100),
--         name NVARCHAR(255),
--         supplier_id UNIQUEIDENTIFIER,
--         cost DECIMAL(18,6),
--         status NVARCHAR(20),
--         created_at DATETIME2(3),
--         audit_timestamp DATETIME2(3) NOT NULL DEFAULT SYSUTCDATETIME(),
--         audit_user NVARCHAR(128) NOT NULL DEFAULT SYSTEM_USER
--     );
-- 
--     CREATE NONCLUSTERED INDEX IX_spa_part_id
--         ON dome_audit.spare_parts_audit (part_id, audit_timestamp DESC);
-- 
--     PRINT '  ✓ Tabla dome_audit.spare_parts_audit creada';
-- END
-- ELSE
--     PRINT '  ✓ Tabla dome_audit.spare_parts_audit ya existe';
-- 
-- IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE object_id = OBJECT_ID('dome_audit.spare_movements_audit'))
-- BEGIN
--     CREATE TABLE dome_audit.spare_movements_audit (
--         audit_id BIGINT IDENTITY(1,1) PRIMARY KEY,
--         movement_id UNIQUEIDENTIFIER,
--         company_id UNIQUEIDENTIFIER,
--         part_id UNIQUEIDENTIFIER,
--         movement_type NVARCHAR(20),
--         quantity INT,
--         from_warehouse UNIQUEIDENTIFIER,
--         to_warehouse UNIQUEIDENTIFIER,
--         reason NVARCHAR(255),
--         created_at DATETIME2(3),
--         audit_timestamp DATETIME2(3) NOT NULL DEFAULT SYSUTCDATETIME(),
--         audit_user NVARCHAR(128) NOT NULL DEFAULT SYSTEM_USER
--     );
-- 
--     CREATE NONCLUSTERED INDEX IX_sma_movement_id
--         ON dome_audit.spare_movements_audit (movement_id, audit_timestamp DESC);
-- 
--     PRINT '  ✓ Tabla dome_audit.spare_movements_audit creada';
-- END
-- ELSE
--     PRINT '  ✓ Tabla dome_audit.spare_movements_audit ya existe';
-- 
-- GO
-- 
-- -- =============================================================================
-- -- PASO 10: INSERTAR DATOS DE EJEMPLO (Bosch — 10 spare parts)
-- -- =============================================================================
-- PRINT 'PASO 10: Insertar datos de ejemplo (Bosch)...';
-- 
-- DECLARE @company_id UNIQUEIDENTIFIER = '20'; -- Empresa Bosch (asumiendo este GUID)
-- DECLARE @die_m2395 UNIQUEIDENTIFIER;
-- DECLARE @supplier_bosch UNIQUEIDENTIFIER;
-- DECLARE @warehouse_main UNIQUEIDENTIFIER;
-- 
-- -- Obtener IDs reales (si existen)
-- -- NOTA: Ajustar según GUIDs reales en tu BD
-- -- Para demo, usamos UUIDs fijos reproducibles
-- SET @company_id = CAST('20000000-0000-0000-0000-000000000001' AS UNIQUEIDENTIFIER);
-- SET @die_m2395 = CAST('29000000-0000-0000-0000-000000000001' AS UNIQUEIDENTIFIER);
-- SET @supplier_bosch = CAST('50000000-0000-0000-0000-000000000001' AS UNIQUEIDENTIFIER);
-- SET @warehouse_main = CAST('60000000-0000-0000-0000-000000000001' AS UNIQUEIDENTIFIER);
-- 
-- -- Verificar que no existan ya
-- IF NOT EXISTS (
--     SELECT 1 FROM maintenance.spare_parts
--     WHERE part_number = 'BSH-SPRING-001'
-- )
-- BEGIN
--     PRINT '  • Insertando 10 spare parts para Bosch M-2395...';
-- 
--     INSERT INTO maintenance.spare_parts (
--         id, company_id, die_id, part_number, name, description,
--         supplier_id, cost, lead_time_days, status, reorder_level, reorder_quantity,
--         is_demo_data, created_by
--     )
--     VALUES
--         (NEWID(), @company_id, @die_m2395, 'BSH-SPRING-001', 'Muelle de compresión principal',
--             'Muelle ISO 10243, acero inoxidable, dureza 45 HRC', @supplier_bosch, 12.50, 14, 'ACTIVE', 10, 50, 1, 'SYSTEM'),
--         (NEWID(), @company_id, @die_m2395, 'BSH-PIN-001', 'Pasador de alineación Ø8x50',
--             'Pasador cilíndrico, DIN 1444, tolerancia h7', @supplier_bosch, 3.75, 21, 'ACTIVE', 25, 100, 1, 'SYSTEM'),
--         (NEWID(), @company_id, @die_m2395, 'BSH-BUSHING-A1', 'Buje de desgaste A1',
--             'Bronce fosforoso, ID 10mm, OD 14mm, L 12mm', @supplier_bosch, 8.20, 7, 'ACTIVE', 15, 60, 1, 'SYSTEM'),
--         (NEWID(), @company_id, @die_m2395, 'BSH-RUBBER-PAD-001', 'Almohadilla elastómera base',
--             'Nitrilo 70 Shore A, 50x50x10mm, fuerza 500N', @supplier_bosch, 5.40, 14, 'ACTIVE', 8, 30, 1, 'SYSTEM'),
--         (NEWID(), @company_id, @die_m2395, 'BSH-SEAL-KIT-B', 'Kit sellos hidráulicos B',
--             'Incluye O-rings + anillo de soporte, FKM (Viton), ISO 3384', @supplier_bosch, 42.00, 28, 'ACTIVE', 5, 20, 1, 'SYSTEM'),
--         (NEWID(), @company_id, @die_m2395, 'BSH-SCREW-M5-SS', 'Tornillo M5x20 acero inoxidable A2-70',
--             'DIN 960, sin cabeza, resistencia corrosión', @supplier_bosch, 0.45, 14, 'ACTIVE', 100, 500, 1, 'SYSTEM'),
--         (NEWID(), @company_id, @die_m2395, 'BSH-GASKET-001', 'Junta adhesiva de espuma',
--             'Espesor 3mm, densidad 20 kg/m³, adhesión permanente', @supplier_bosch, 2.10, 7, 'ACTIVE', 20, 80, 1, 'SYSTEM'),
--         (NEWID(), @company_id, @die_m2395, 'BSH-CABLE-ASSY-1', 'Arnés de cables control (20m)',
--             'PVC 5mm, 4 conductores 0.75mm², conector DIN 43650C', @supplier_bosch, 65.00, 35, 'ACTIVE', 3, 10, 1, 'SYSTEM'),
--         (NEWID(), @company_id, @die_m2395, 'BSH-FILTER-ELEM', 'Cartucho filtro hidráulico 10µm',
--             'Microglass, altura 110mm, caudal nominal 50L/min', @supplier_bosch, 18.50, 14, 'ACTIVE', 6, 15, 1, 'SYSTEM'),
--         (NEWID(), @company_id, @die_m2395, 'BSH-VALVE-SOL', 'Válvula solenoide 24VDC, 1/4 NPT',
--             'Bobina latching, bajo consumo 3.5W, IP67', @supplier_bosch, 95.00, 42, 'ACTIVE', 2, 8, 1, 'SYSTEM');
-- 
--     PRINT '  ✓ 10 spare parts insertados (modo DEMO)';
-- END
-- ELSE
--     PRINT '  ✓ Spare parts ya existen, skip inserción de demo';
-- 
-- -- Insertar inventarios de ejemplo
-- IF NOT EXISTS (
--     SELECT 1 FROM maintenance.spare_inventory
--     WHERE part_id = (SELECT id FROM maintenance.spare_parts WHERE part_number = 'BSH-SPRING-001')
-- )
-- BEGIN
--     PRINT '  • Insertando inventarios por warehouse...';
-- 
--     INSERT INTO maintenance.spare_inventory (
--         id, company_id, part_id, warehouse_id, quantity, reserved, is_demo_data, created_by
--     )
--     SELECT NEWID(), @company_id, sp.id, @warehouse_main,
--            CASE
--                WHEN sp.part_number LIKE '%SPRING%' THEN 125
--                WHEN sp.part_number LIKE '%PIN%' THEN 250
--                WHEN sp.part_number LIKE '%BUSHING%' THEN 80
--                WHEN sp.part_number LIKE '%RUBBER%' THEN 45
--                WHEN sp.part_number LIKE '%SEAL%' THEN 30
--                WHEN sp.part_number LIKE '%SCREW%' THEN 2000
--                WHEN sp.part_number LIKE '%GASKET%' THEN 200
--                WHEN sp.part_number LIKE '%CABLE%' THEN 12
--                WHEN sp.part_number LIKE '%FILTER%' THEN 50
--                WHEN sp.part_number LIKE '%VALVE%' THEN 8
--                ELSE 100
--            END,
--            CASE
--                WHEN sp.part_number LIKE '%SPRING%' THEN 25
--                WHEN sp.part_number LIKE '%PIN%' THEN 50
--                ELSE 10
--            END,
--            1, 'SYSTEM'
--     FROM maintenance.spare_parts sp
--     WHERE sp.company_id = @company_id
--       AND sp.part_number LIKE 'BSH-%';
-- 
--     PRINT '  ✓ Inventarios creados (demo, is_demo_data=1)';
-- END
-- ELSE
--     PRINT '  ✓ Inventarios ya existen, skip';
-- 
-- GO
-- 
-- -- =============================================================================
-- -- PASO 11: RESUMEN FINAL Y VALIDACIONES
-- -- =============================================================================
-- PRINT '';
-- PRINT '╔═══════════════════════════════════════════════════════════════════════════╗';
-- PRINT '║ VALIDACIÓN FINAL                                                         ║';
-- PRINT '╚═══════════════════════════════════════════════════════════════════════════╝';
-- PRINT '';
-- 
-- DECLARE @sp_count INT = 0;
-- DECLARE @si_count INT = 0;
-- DECLARE @spm_count INT = 0;
-- DECLARE @ss_count INT = 0;
-- DECLARE @tr_count INT = 0;
-- 
-- SELECT @sp_count = COUNT(*) FROM maintenance.spare_parts;
-- SELECT @si_count = COUNT(*) FROM maintenance.spare_inventory;
-- SELECT @spm_count = COUNT(*) FROM maintenance.spare_movements;
-- SELECT @ss_count = COUNT(*) FROM maintenance.spare_subcontract;
-- SELECT @tr_count = COUNT(*) FROM sys.triggers
--     WHERE parent_class_desc = 'OBJECT_OR_COLUMN'
--     AND OBJECT_NAME(parent_id) IN ('spare_parts', 'spare_inventory', 'spare_movements', 'spare_subcontract');
-- 
-- PRINT 'ESTADO TABLAS:';
-- PRINT '  spare_parts:         ' + CAST(@sp_count AS VARCHAR) + ' filas';
-- PRINT '  spare_inventory:     ' + CAST(@si_count AS VARCHAR) + ' filas';
-- PRINT '  spare_movements:     ' + CAST(@spm_count AS VARCHAR) + ' filas';
-- PRINT '  spare_subcontract:   ' + CAST(@ss_count AS VARCHAR) + ' filas';
-- PRINT '';
-- PRINT 'TRIGGERS INSTALADOS:   ' + CAST(@tr_count AS VARCHAR);
-- PRINT '';
-- PRINT 'CARACTERÍSTICAS:';
-- PRINT '  ✓ Dual-modo (IMPLEMENTACION vs REAL) — columna is_demo_data';
-- PRINT '  ✓ RLS by company_id (hereda fn_rls_filter_by_company_guid)';
-- PRINT '  ✓ Auditoría IATF (timestamps, user tracking)';
-- PRINT '  ✓ Trazabilidad material (lot_id, lot_trace_id)';
-- PRINT '  ✓ Inventario automático (trigger spare_movements → spare_inventory)';
-- PRINT '  ✓ Índices optimizados (part_number, warehouse+available, timestamp)';
-- PRINT '  ✓ FK validadas (engineering.dies, master.suppliers, logistics.warehouses)';
-- PRINT '';
-- PRINT 'PRÓXIMOS PASOS:';
-- PRINT '  1. Backend: crear endpoints API (GET/POST/PUT/DELETE spare parts)';
-- PRINT '  2. Frontend: UI Recambios (tabla, búsqueda, inventario por warehouse)';
-- PRINT '  3. Reportes: disponibilidad por supplier, lead-time análisis';
-- PRINT '  4. Integración: linking con work_orders para reemplazo de componentes';
-- PRINT '';
-- PRINT '═════════════════════════════════════════════════════════════════════════════';
-- PRINT '✅ MÓDULO SPARE_PARTS V1.0 COMPLETADO EXITOSAMENTE';
-- PRINT '═════════════════════════════════════════════════════════════════════════════';
-- 
-- GO
-- 

-- ============================================================================
-- (C) QUERIES OPERATIVAS (SPARE_PARTS_QUERIES.sql) - apuntan al esquema DISENO.
--     Para usarlas HOY contra el esquema vivo: mapear nombres segun (B).
-- ============================================================================
-- -- =============================================================================
-- -- SPARE_PARTS — Queries Operativas Útiles
-- -- =============================================================================
-- -- Colección de queries de uso frecuente para análisis, reportes y debugging
-- -- del módulo de recambios (spare parts) en PaverOS.
-- --
-- -- Autor: Xavier Fontcuberta (Director)
-- -- Fecha: 2026-06-13
-- -- Versión: 1.0
-- --
-- -- CÓMO USAR:
-- --   1. Copiar query completa (incluida DECLARE si aplica)
-- --   2. Pegar en SSMS
-- --   3. Modificar @variables según necesidad
-- --   4. Ejecutar (F5)
-- --
-- -- =============================================================================
-- 
-- USE PaverBD;
-- GO
-- 
-- -- ============================================================================
-- -- DASHBOARD: Estado general de recambios por empresa
-- -- ============================================================================
-- PRINT '═════════════════════════════════════════════════════════════════';
-- PRINT 'QUERY 1: Dashboard Recambios por Empresa';
-- PRINT '═════════════════════════════════════════════════════════════════';
-- GO
-- 
-- DECLARE @company_id UNIQUEIDENTIFIER = '20000000-0000-0000-0000-000000000001';  -- Bosch
-- 
-- SELECT
--     c.name AS empresa,
--     COUNT(DISTINCT sp.id) AS num_recambios,
--     COUNT(DISTINCT si.id) AS num_registros_inventario,
--     SUM(si.quantity) AS stock_total_unidades,
--     SUM(si.available) AS stock_disponible_unidades,
--     SUM(si.reserved) AS stock_reservado_unidades,
--     SUM(sp.cost * si.quantity) AS valor_inventario_EUR,
--     COUNT(DISTINCT spm.id) AS num_movimientos_total,
--     MAX(spm.created_at) AS ultimo_movimiento
-- FROM box00_adn.companies c
-- LEFT JOIN maintenance.spare_parts sp ON c.id = sp.company_id
-- LEFT JOIN maintenance.spare_inventory si ON sp.id = si.part_id
-- LEFT JOIN maintenance.spare_movements spm ON sp.id = spm.part_id
-- WHERE c.id = @company_id
-- GROUP BY c.id, c.name;
-- 
-- GO
-- 
-- -- ============================================================================
-- -- STOCK BAJO: Recambios por debajo del nivel de reorden
-- -- ============================================================================
-- PRINT '═════════════════════════════════════════════════════════════════';
-- PRINT 'QUERY 2: Recambios con Stock Bajo (Reorden)';
-- PRINT '═════════════════════════════════════════════════════════════════';
-- GO
-- 
-- DECLARE @company_id UNIQUEIDENTIFIER = '20000000-0000-0000-0000-000000000001';
-- 
-- SELECT
--     sp.part_number,
--     sp.name,
--     sp.cost,
--     sp.reorder_level,
--     sp.reorder_quantity,
--     COALESCE(SUM(si.available), 0) AS stock_actual,
--     COALESCE(SUM(si.available), 0) - sp.reorder_level AS diferencia,
--     CASE
--         WHEN COALESCE(SUM(si.available), 0) = 0 THEN 'AGOTADO'
--         WHEN COALESCE(SUM(si.available), 0) < sp.reorder_level / 2 THEN 'CRÍTICO'
--         ELSE 'BAJO'
--     END AS nivel_criticidad,
--     COALESCE(SUM(si.available), 0) * sp.cost AS valor_stock_EUR,
--     sp.lead_time_days,
--     MAX(spm.created_at) AS ultimo_movimiento
-- FROM maintenance.spare_parts sp
-- LEFT JOIN maintenance.spare_inventory si ON sp.id = si.part_id
-- LEFT JOIN maintenance.spare_movements spm ON sp.id = spm.part_id
-- WHERE sp.company_id = @company_id
--   AND sp.status = 'ACTIVE'
-- GROUP BY sp.id, sp.part_number, sp.name, sp.cost, sp.reorder_level, sp.reorder_quantity, sp.lead_time_days
-- HAVING COALESCE(SUM(si.available), 0) <= sp.reorder_level
-- ORDER BY diferencia ASC;
-- 
-- GO
-- 
-- -- ============================================================================
-- -- INVENTARIO POR ALMACÉN: Distribución de stock
-- -- ============================================================================
-- PRINT '═════════════════════════════════════════════════════════════════';
-- PRINT 'QUERY 3: Inventario por Almacén (Distribución)';
-- PRINT '═════════════════════════════════════════════════════════════════';
-- GO
-- 
-- DECLARE @company_id UNIQUEIDENTIFIER = '20000000-0000-0000-0000-000000000001';
-- 
-- SELECT
--     lw.name AS almacen,
--     COUNT(DISTINCT sp.id) AS num_recambios,
--     SUM(si.quantity) AS cantidad_total,
--     SUM(si.reserved) AS cantidad_reservada,
--     SUM(si.available) AS cantidad_disponible,
--     ROUND(SUM(sp.cost * si.quantity), 2) AS valor_EUR,
--     ROUND(CAST(SUM(si.available) AS FLOAT) / NULLIF(SUM(si.quantity), 0) * 100, 1) AS disponibilidad_pct,
--     MAX(si.last_movement) AS ultimo_movimiento
-- FROM maintenance.spare_inventory si
-- JOIN maintenance.spare_parts sp ON si.part_id = sp.id
-- JOIN logistics.warehouses lw ON si.warehouse_id = lw.id
-- WHERE sp.company_id = @company_id
--   AND si.company_id = @company_id
-- GROUP BY lw.id, lw.name
-- ORDER BY SUM(si.available) DESC;
-- 
-- GO
-- 
-- -- ============================================================================
-- -- TOP RECAMBIOS: Por valor, rotación, costo
-- -- ============================================================================
-- PRINT '═════════════════════════════════════════════════════════════════';
-- PRINT 'QUERY 4: Top 10 Recambios por Valor de Inventario';
-- PRINT '═════════════════════════════════════════════════════════════════';
-- GO
-- 
-- DECLARE @company_id UNIQUEIDENTIFIER = '20000000-0000-0000-0000-000000000001';
-- 
-- SELECT TOP 10
--     sp.part_number,
--     sp.name,
--     sp.cost,
--     SUM(si.quantity) AS stock_total,
--     SUM(si.available) AS stock_disponible,
--     ROUND(SUM(si.quantity) * sp.cost, 2) AS valor_inventario_EUR,
--     COUNT(DISTINCT spm.id) AS movimientos_ultimo_año,
--     DATEDIFF(DAY, MAX(spm.created_at), SYSUTCDATETIME()) AS dias_sin_movimiento,
--     sp.status
-- FROM maintenance.spare_parts sp
-- LEFT JOIN maintenance.spare_inventory si ON sp.id = si.part_id
-- LEFT JOIN maintenance.spare_movements spm ON sp.id = spm.part_id
--     AND spm.created_at >= DATEADD(YEAR, -1, SYSUTCDATETIME())
-- WHERE sp.company_id = @company_id
-- GROUP BY sp.id, sp.part_number, sp.name, sp.cost, sp.status
-- ORDER BY SUM(si.quantity * sp.cost) DESC;
-- 
-- GO
-- 
-- -- ============================================================================
-- -- ROTACIÓN: Recambios con movimiento frecuente
-- -- ============================================================================
-- PRINT '═════════════════════════════════════════════════════════════════';
-- PRINT 'QUERY 5: Top Recambios por Rotación (Mayor Movimiento)';
-- PRINT '═════════════════════════════════════════════════════════════════';
-- GO
-- 
-- DECLARE @company_id UNIQUEIDENTIFIER = '20000000-0000-0000-0000-000000000001';
-- 
-- SELECT TOP 10
--     sp.part_number,
--     sp.name,
--     COUNT(DISTINCT spm.id) AS total_movimientos,
--     SUM(spm.quantity) AS cantidad_movida_total,
--     DATEDIFF(DAY, MIN(spm.created_at), MAX(spm.created_at)) AS rango_dias,
--     ROUND(CAST(COUNT(DISTINCT spm.id) AS FLOAT) /
--           NULLIF(DATEDIFF(DAY, MIN(spm.created_at), SYSUTCDATETIME()), 0) * 30, 2) AS movimientos_por_mes,
--     MAX(spm.created_at) AS ultimo_movimiento,
--     COALESCE(SUM(si.available), 0) AS stock_actual
-- FROM maintenance.spare_parts sp
-- LEFT JOIN maintenance.spare_movements spm ON sp.id = spm.part_id
-- LEFT JOIN maintenance.spare_inventory si ON sp.id = si.part_id
-- WHERE sp.company_id = @company_id
--   AND sp.status = 'ACTIVE'
-- GROUP BY sp.id, sp.part_number, sp.name
-- HAVING COUNT(DISTINCT spm.id) > 0
-- ORDER BY COUNT(DISTINCT spm.id) DESC;
-- 
-- GO
-- 
-- -- ============================================================================
-- -- AUDITORÍA: Historial completo de movimientos de un recambio
-- -- ============================================================================
-- PRINT '═════════════════════════════════════════════════════════════════';
-- PRINT 'QUERY 6: Auditoría de Movimientos (Historial Completo)';
-- PRINT '═════════════════════════════════════════════════════════════════';
-- GO
-- 
-- DECLARE @part_number NVARCHAR(100) = 'BSH-SPRING-001';
-- DECLARE @company_id UNIQUEIDENTIFIER = '20000000-0000-0000-0000-000000000001';
-- 
-- SELECT
--     sp.part_number,
--     sp.name,
--     spm.id AS movement_id,
--     spm.movement_type,
--     spm.quantity,
--     lw_from.name AS desde_almacen,
--     lw_to.name AS hacia_almacen,
--     spm.reason,
--     spm.reference_type,
--     spm.reference_id,
--     spm.created_at,
--     spm.created_by,
--     LEAD(spm.created_at) OVER (PARTITION BY spm.part_id ORDER BY spm.created_at DESC)
--         AS siguiente_movimiento,
--     DATEDIFF(DAY, spm.created_at, SYSUTCDATETIME()) AS dias_atras
-- FROM maintenance.spare_movements spm
-- JOIN maintenance.spare_parts sp ON spm.part_id = sp.id
-- LEFT JOIN logistics.warehouses lw_from ON spm.from_warehouse = lw_from.id
-- LEFT JOIN logistics.warehouses lw_to ON spm.to_warehouse = lw_to.id
-- WHERE sp.part_number = @part_number
--   AND sp.company_id = @company_id
-- ORDER BY spm.created_at DESC;
-- 
-- GO
-- 
-- -- ============================================================================
-- -- AUDITORÍA TABLA: Cambios en definición de recambios
-- -- ============================================================================
-- PRINT '═════════════════════════════════════════════════════════════════';
-- PRINT 'QUERY 7: Auditoría de Cambios (spare_parts_audit)';
-- PRINT '═════════════════════════════════════════════════════════════════';
-- GO
-- 
-- DECLARE @part_number NVARCHAR(100) = 'BSH-SPRING-001';
-- 
-- SELECT
--     spa.audit_id,
--     spa.operation,
--     spa.part_number,
--     spa.name,
--     spa.cost,
--     spa.status,
--     spa.audit_timestamp,
--     spa.audit_user
-- FROM dome_audit.spare_parts_audit spa
-- WHERE spa.part_number = @part_number
-- ORDER BY spa.audit_timestamp DESC;
-- 
-- GO
-- 
-- -- ============================================================================
-- -- ANÁLISIS COSTO: Gasto total en recambios por periodo
-- -- ============================================================================
-- PRINT '═════════════════════════════════════════════════════════════════';
-- PRINT 'QUERY 8: Análisis de Costo Mensual (Movimientos)';
-- PRINT '═════════════════════════════════════════════════════════════════';
-- GO
-- 
-- DECLARE @company_id UNIQUEIDENTIFIER = '20000000-0000-0000-0000-000000000001';
-- DECLARE @months_back INT = 12;
-- 
-- SELECT
--     YEAR(spm.created_at) AS año,
--     MONTH(spm.created_at) AS mes,
--     DATEFROMPARTS(YEAR(spm.created_at), MONTH(spm.created_at), 1) AS periodo,
--     spm.movement_type,
--     COUNT(DISTINCT spm.id) AS num_movimientos,
--     SUM(spm.quantity) AS cantidad_movida,
--     ROUND(SUM(spm.quantity * sp.cost), 2) AS valor_EUR,
--     COUNT(DISTINCT spm.part_id) AS num_recambios_distintos
-- FROM maintenance.spare_movements spm
-- JOIN maintenance.spare_parts sp ON spm.part_id = sp.id
-- WHERE spm.company_id = @company_id
--   AND spm.created_at >= DATEADD(MONTH, -@months_back, SYSUTCDATETIME())
-- GROUP BY YEAR(spm.created_at), MONTH(spm.created_at), spm.movement_type
-- ORDER BY año DESC, mes DESC;
-- 
-- GO
-- 
-- -- ============================================================================
-- -- ANÁLISIS SUPPLIER: Performance de proveedores
-- -- ============================================================================
-- PRINT '═════════════════════════════════════════════════════════════════';
-- PRINT 'QUERY 9: Performance de Proveedores';
-- PRINT '═════════════════════════════════════════════════════════════════';
-- GO
-- 
-- DECLARE @company_id UNIQUEIDENTIFIER = '20000000-0000-0000-0000-000000000001';
-- 
-- SELECT
--     COALESCE(ms.name, 'Sin Proveedor') AS proveedor,
--     COUNT(DISTINCT sp.id) AS num_recambios,
--     AVG(sp.cost) AS costo_promedio_EUR,
--     MIN(sp.cost) AS costo_minimo_EUR,
--     MAX(sp.cost) AS costo_maximo_EUR,
--     AVG(sp.lead_time_days) AS lead_time_promedio_dias,
--     COUNT(DISTINCT spm.id) AS total_movimientos,
--     SUM(spm.quantity) AS cantidad_total_movida,
--     ROUND(SUM(spm.quantity * sp.cost), 2) AS gasto_total_EUR
-- FROM maintenance.spare_parts sp
-- LEFT JOIN master.suppliers ms ON sp.supplier_id = ms.id
-- LEFT JOIN maintenance.spare_movements spm ON sp.id = spm.part_id
-- WHERE sp.company_id = @company_id
--   AND sp.status = 'ACTIVE'
-- GROUP BY sp.supplier_id, ms.name
-- ORDER BY COUNT(DISTINCT sp.id) DESC;
-- 
-- GO
-- 
-- -- ============================================================================
-- -- OBSOLETOS Y DISCONTINUADOS: Auditoría de ciclo de vida
-- -- ============================================================================
-- PRINT '═════════════════════════════════════════════════════════════════';
-- PRINT 'QUERY 10: Recambios Obsoletos/Discontinuados';
-- PRINT '═════════════════════════════════════════════════════════════════';
-- GO
-- 
-- DECLARE @company_id UNIQUEIDENTIFIER = '20000000-0000-0000-0000-000000000001';
-- 
-- SELECT
--     sp.part_number,
--     sp.name,
--     sp.status,
--     sp.cost,
--     COALESCE(SUM(si.available), 0) AS stock_restante,
--     CASE
--         WHEN COALESCE(SUM(si.available), 0) > 0 THEN 'STOCK ACTIVO'
--         ELSE 'AGOTADO'
--     END AS estado_stock,
--     DATEDIFF(DAY, sp.modified_at, SYSUTCDATETIME()) AS dias_cambio_status,
--     sp.modified_by,
--     MAX(spm.created_at) AS ultimo_movimiento,
--     COUNT(DISTINCT spm.id) AS movimientos_posdiscontinuacion
-- FROM maintenance.spare_parts sp
-- LEFT JOIN maintenance.spare_inventory si ON sp.id = si.part_id
-- LEFT JOIN maintenance.spare_movements spm ON sp.id = spm.part_id
--     AND spm.created_at >= sp.modified_at
-- WHERE sp.company_id = @company_id
--   AND sp.status IN ('OBSOLETE', 'DISCONTINUED', 'SUSPENDED')
-- GROUP BY sp.id, sp.part_number, sp.name, sp.status, sp.cost, sp.modified_at, sp.modified_by
-- ORDER BY sp.modified_at DESC;
-- 
-- GO
-- 
-- -- ============================================================================
-- -- SUBCONTRATOS: Status y próximas entregas
-- -- ============================================================================
-- PRINT '═════════════════════════════════════════════════════════════════';
-- PRINT 'QUERY 11: Subcontratos - Próximas Entregas';
-- PRINT '═════════════════════════════════════════════════════════════════';
-- GO
-- 
-- DECLARE @company_id UNIQUEIDENTIFIER = '20000000-0000-0000-0000-000000000001';
-- DECLARE @dias_adelante INT = 30;
-- 
-- SELECT
--     ss.id,
--     sp.part_number,
--     sp.name,
--     ms.name AS subcontratista,
--     ss.status,
--     ss.quantity_ordered,
--     ss.unit_cost,
--     ROUND(ss.quantity_ordered * ss.unit_cost, 2) AS valor_total_EUR,
--     ss.start_date,
--     ss.delivery_date,
--     ss.actual_delivery_date,
--     DATEDIFF(DAY, SYSUTCDATETIME(), ss.delivery_date) AS dias_hasta_entrega,
--     CASE
--         WHEN ss.actual_delivery_date IS NOT NULL THEN 'ENTREGADO'
--         WHEN SYSUTCDATETIME() > ss.delivery_date THEN 'ATRASADO'
--         WHEN DATEDIFF(DAY, SYSUTCDATETIME(), ss.delivery_date) <= 7 THEN 'PRÓXIMO'
--         ELSE 'NORMAL'
--     END AS criticidad,
--     ss.quality_agreement_reference
-- FROM maintenance.spare_subcontract ss
-- JOIN maintenance.spare_parts sp ON ss.part_id = sp.id
-- LEFT JOIN master.subcontractors ms ON ss.subcontractor_id = ms.id
-- WHERE ss.company_id = @company_id
--   AND ss.status NOT IN ('DELIVERED', 'CANCELLED')
--   AND ss.delivery_date <= DATEADD(DAY, @dias_adelante, SYSUTCDATETIME())
-- ORDER BY ss.delivery_date ASC;
-- 
-- GO
-- 
-- -- ============================================================================
-- -- DISPONIBILIDAD: Recambios con 100% stock en todos los almacenes
-- -- ============================================================================
-- PRINT '═════════════════════════════════════════════════════════════════';
-- PRINT 'QUERY 12: Recambios 100% Disponibles';
-- PRINT '═════════════════════════════════════════════════════════════════';
-- GO
-- 
-- DECLARE @company_id UNIQUEIDENTIFIER = '20000000-0000-0000-0000-000000000001';
-- 
-- SELECT
--     sp.part_number,
--     sp.name,
--     COUNT(DISTINCT si.warehouse_id) AS num_almacenes,
--     SUM(si.available) AS stock_disponible_total,
--     SUM(si.quantity) AS stock_total,
--     SUM(si.reserved) AS stock_reservado,
--     ROUND(CAST(SUM(si.available) AS FLOAT) / NULLIF(SUM(si.quantity), 0) * 100, 1) AS disponibilidad_pct,
--     ROUND(SUM(si.available * sp.cost), 2) AS valor_disponible_EUR
-- FROM maintenance.spare_parts sp
-- JOIN maintenance.spare_inventory si ON sp.id = si.part_id
-- WHERE sp.company_id = @company_id
--   AND sp.status = 'ACTIVE'
-- GROUP BY sp.id, sp.part_number, sp.name
-- HAVING CAST(SUM(si.available) AS FLOAT) / NULLIF(SUM(si.quantity), 0) = 1.0
-- ORDER BY sp.part_number;
-- 
-- GO
-- 
-- -- ============================================================================
-- -- CONTROL CALIDAD: Recambios con lote material trazable (IATF)
-- -- ============================================================================
-- PRINT '═════════════════════════════════════════════════════════════════';
-- PRINT 'QUERY 13: Recambios con Trazabilidad Lote (IATF)';
-- PRINT '═════════════════════════════════════════════════════════════════';
-- GO
-- 
-- DECLARE @company_id UNIQUEIDENTIFIER = '20000000-0000-0000-0000-000000000001';
-- 
-- SELECT
--     sp.part_number,
--     sp.name,
--     COUNT(DISTINCT spm.lot_id) AS num_lotes_distintos,
--     COUNT(DISTINCT spm.id) AS num_movimientos_trazables,
--     MIN(spm.created_at) AS primer_movimiento_con_lote,
--     MAX(spm.created_at) AS ultimo_movimiento_con_lote,
--     COUNT(DISTINCT spm.lot_trace_id) AS referencias_trazabilidad
-- FROM maintenance.spare_parts sp
-- LEFT JOIN maintenance.spare_movements spm ON sp.id = spm.part_id
--     AND (spm.lot_id IS NOT NULL OR spm.lot_trace_id IS NOT NULL)
-- WHERE sp.company_id = @company_id
-- GROUP BY sp.id, sp.part_number, sp.name
-- HAVING COUNT(DISTINCT spm.lot_id) > 0 OR COUNT(DISTINCT spm.lot_trace_id) > 0
-- ORDER BY sp.part_number;
-- 
-- GO
-- 
-- -- ============================================================================
-- -- VALIDACIÓN INTEGRIDAD: FKs huérfanas y datos inconsistentes
-- -- ============================================================================
-- PRINT '═════════════════════════════════════════════════════════════════';
-- PRINT 'QUERY 14: Validación de Integridad (Huérfanos)';
-- PRINT '═════════════════════════════════════════════════════════════════';
-- GO
-- 
-- DECLARE @company_id UNIQUEIDENTIFIER = '20000000-0000-0000-0000-000000000001';
-- 
-- -- Inventory sin parte asociada
-- SELECT 'HUÉRFANO: inventory sin spare_part' AS validacion_issue, COUNT(*) as count
-- FROM maintenance.spare_inventory si
-- LEFT JOIN maintenance.spare_parts sp ON si.part_id = sp.id
-- WHERE sp.id IS NULL;
-- 
-- -- Movimientos sin parte asociada
-- SELECT 'HUÉRFANO: movement sin spare_part' AS validacion_issue, COUNT(*) as count
-- FROM maintenance.spare_movements spm
-- LEFT JOIN maintenance.spare_parts sp ON spm.part_id = sp.id
-- WHERE sp.id IS NULL;
-- 
-- -- Partes sin almacén pero con inventory
-- SELECT 'ADVERTENCIA: part con inventory pero warehouse inactivo' AS validacion_issue, COUNT(*) as count
-- FROM maintenance.spare_inventory si
-- LEFT JOIN logistics.warehouses lw ON si.warehouse_id = lw.id
-- WHERE si.company_id = @company_id
--   AND lw.id IS NULL;
-- 
-- -- Inconsistencia de quantities
-- SELECT
--     'INCONSISTENCIA: quantity < reserved' AS validacion_issue,
--     COUNT(*) as count
-- FROM maintenance.spare_inventory
-- WHERE quantity < reserved;
-- 
-- GO
-- 
-- -- ============================================================================
-- -- PERFORMANCE: Índices y fragmentación
-- -- ============================================================================
-- PRINT '═════════════════════════════════════════════════════════════════';
-- PRINT 'QUERY 15: Performance - Uso de Índices';
-- PRINT '═════════════════════════════════════════════════════════════════';
-- GO
-- 
-- SELECT
--     OBJECT_NAME(i.object_id) AS tabla,
--     i.name AS indice,
--     s.user_updates AS actualizaciones,
--     s.user_seeks AS busquedas,
--     s.user_scans AS scans,
--     s.user_lookups AS lookups,
--     CASE
--         WHEN s.user_seeks + s.user_scans + s.user_lookups = 0 THEN 'NO USADO'
--         ELSE 'USADO'
--     END AS uso
-- FROM sys.indexes i
-- LEFT JOIN sys.dm_db_index_usage_stats s
--     ON i.object_id = s.object_id
--     AND i.index_id = s.index_id
--     AND s.database_id = DB_ID()
-- WHERE OBJECT_NAME(i.object_id) LIKE 'spare_%'
--   AND i.index_id > 0  -- Saltar clustered
-- ORDER BY i.name;
-- 
-- GO
-- 
-- -- ============================================================================
-- -- FIN DE QUERIES
-- -- ============================================================================
-- PRINT '';
-- PRINT '═════════════════════════════════════════════════════════════════';
-- PRINT 'Fin del script de Queries Operativas';
-- PRINT '═════════════════════════════════════════════════════════════════';
-- 
