-- =============================================================================
-- INV-TDE-CERT-EXP: Cert TDE no prÃ³ximo a expirar
-- =============================================================================
--   Categoria:    security
--   Severidad:    critical
--   ERS seccion:  17c
--   Biblia ref:   ADR-021 V431 TDE Cert Expiry
--   Mecanismo:    Job SQL Agent PaverBD_Cert_Expiry_Alert diario 08:00 + INV_check nightly
--   Activa:       1 (activa)
--
-- Descripcion:
--   PaverBD_TDE_Cert no debe expirar en <90 dÃ­as. Expira 2027-03-21 (301d al 2026-05-24). Alerta vÃ­a job PaverBD_Cert_Expiry_Alert.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN DATEDIFF(DAY,GETDATE(),expiry_date)<=90 THEN 1 ELSE 0 END FROM master.sys.certificates WHERE name='PaverBD_TDE_Cert'
