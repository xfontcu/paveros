-- Caja-16 RLS predicates specific
-- Server-side filtering (V554+ ADR-005 fase 3)
-- Aplicado a cada query mediante fn_rls_company_and_demo

-- Resumen políticas RLS aplicables esta caja:
--   1. Filtro por company_id (Pàver = <uuid_paver>)
--   2. Filtro por is_demo_data (Director real ve solo is_demo_data=0 en NORMAL mode)
--   3. Filtro por security_level (algunos campos masked si < L5)

-- TODAS las queries SELECT desde código backend caja-16 ejecutan implícitamente:
SET SESSION_CONTEXT(N'user_company_id_guid', '<paver_company_uuid>');
SET SESSION_CONTEXT(N'see_demo_data', 'false');
SET SESSION_CONTEXT(N'user_security_level', '5');

-- Las tablas con RLS aplicado para esta caja (read-mostly via réplica RO):
--   master.spare_parts                        FILTER company_id + is_demo_data
--   master.suppliers                          (compartido grupo, NO filter company)
--   engineering.die_components                FILTER company_id + is_demo_data
--   engineering.dies                          FILTER company_id + is_demo_data
--   maintenance.stock_movements               FILTER company_id + is_demo_data
--   maintenance.work_orders                   FILTER company_id + is_demo_data
--   procurement.purchase_orders               FILTER company_id + is_demo_data
--   procurement.supplier_comparison_drafts    FILTER company_id

-- Sanity check (post-connection siempre):
SELECT COUNT(*) AS visible_spares
FROM master.spare_parts
WHERE is_active = 1;
-- En NORMAL mode con session_context Pàver → debe devolver ~150-300 reales
-- Si devuelve 0 → RLS roto, alertar SecOps inmediato

-- DDM (Dynamic Data Masking) aplicado a campos PII operario:
--   master.suppliers.tax_id        -- L5+ ve, L<5 enmascarado XXX-XX-XXXX
--   master.suppliers.bank_iban     -- L5+ ve, L<5 enmascarado
