-- =============================================================================
-- INV-V64-COHERENT: position_code y revision_code varchar(20) uniformes
-- =============================================================================
--   Categoria:    arquitectura
--   Severidad:    high
--   ERS seccion:  V64-MDCT
--   Biblia ref:   Manual MDCT v6.3 â€” contrato proveedores: POS-REV-TRQ-LOTE
--   Mecanismo:    V427 migraciÃ³n masiva. INV nightly check.
--   Activa:       1 (activa)
--
-- Descripcion:
--   position_code y revision_code uniformes varchar(20) en todas las tablas non-history. V64 Smart Coding contractual Manual MDCT v6.3. Implicit convert en joins cross-dominio = regresiÃ³n.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM sys.columns c JOIN sys.tables t ON c.object_id=t.object_id JOIN sys.types tp ON tp.user_type_id=c.user_type_id WHERE c.name IN ('position_code','revision_code') AND t.is_ms_shipped=0 AND RIGHT(t.name,8)<>'_History' AND t.temporal_type<>1 AND NOT (tp.name='varchar' AND c.max_length=20)
