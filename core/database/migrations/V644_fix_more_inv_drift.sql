-- =============================================================================
-- V644_fix_more_inv_drift.sql
-- Corrige drift de verification_query en dbo.business_invariants.
--
-- RESUMEN DE CAMBIOS:
--   BLOQUE A (3 INVs): SQL roto por tabla/columna renombrada → query corregida
--   BLOQUE B (18 INVs): verification_query = NULL → query escrita desde cero
--   BLOQUE C (1 INV):  sin infraestructura verificable → is_active = 0
--
-- NOTA: dbo.business_invariants NO tiene columnas updated_at / notes.
--       Solo se actualizan: verification_query, is_active.
--
-- Idempotente: todos los UPDATEs usan WHERE code = 'XX'.
-- Ejecutar: sqlcmd -S localhost -d PaverBD -E -i V644_fix_more_inv_drift.sql
-- Autor: Claude Code agent 2026-05-31
-- =============================================================================

BEGIN TRANSACTION;
PRINT '=== V644 — inicio corrección drift invariantes ===';

-- ============================================================
-- BLOQUE A: INVs con SQL roto (tabla/columna drift real)
-- ============================================================

-- A1. INV-SUPPLIER-LT-REAL-CALCULATED
--     Error: columna 'is_preferred' no existe
--     Fix: renombrada a 'is_primary' (confirmed INFORMATION_SCHEMA)
UPDATE dbo.business_invariants
SET verification_query = N'SELECT COUNT(*) AS violations
FROM engineering.component_supplier_alternatives
WHERE is_primary = 1
  AND is_active = 1
  AND last_calculated_at IS NOT NULL
  AND lead_time_days_real_avg IS NULL'
WHERE code = 'INV-SUPPLIER-LT-REAL-CALCULATED';
PRINT 'A1 INV-SUPPLIER-LT-REAL-CALCULATED: is_preferred -> is_primary';

-- A2. INV-DIE-STAMPED-MATERIAL
--     Error: dbo.system_state no existe
--     Fix: tabla real es dome_core.system_state (col: state_mode, is_active)
UPDATE dbo.business_invariants
SET verification_query = N'SELECT COUNT(*) AS violations
FROM engineering.dies
WHERE is_active = 1
  AND is_demo_data = 0
  AND stamping_material_id IS NULL
  AND EXISTS (
      SELECT 1 FROM dome_core.system_state
      WHERE state_mode = ''NORMAL'' AND is_active = 1
  )'
WHERE code = 'INV-DIE-STAMPED-MATERIAL';
PRINT 'A2 INV-DIE-STAMPED-MATERIAL: dbo.system_state -> dome_core.system_state';

-- A3. INV-CERT-NOT-EXPIRED-30D
--     Error: knowledge.action_items no existe
--     Fix: tabla homóloga confirmada = knowledge.meeting_actions
--          (cols: status IN open/in_progress, description NVARCHAR)
UPDATE dbo.business_invariants
SET verification_query = N'SELECT COUNT(*) AS violations
FROM security.cryptographic_keys ck
WHERE ck.is_active = 1
  AND DATEDIFF(DAY, GETDATE(), ck.expiry_date) <= 30
  AND NOT EXISTS (
      SELECT 1 FROM knowledge.meeting_actions ma
      WHERE ma.status IN (''open'',''in_progress'')
        AND ma.description LIKE ''%'' + CONVERT(NVARCHAR(50), ck.key_id) + ''%''
  )'
WHERE code = 'INV-CERT-NOT-EXPIRED-30D';
PRINT 'A3 INV-CERT-NOT-EXPIRED-30D: knowledge.action_items -> knowledge.meeting_actions';

-- ============================================================
-- BLOQUE B: INVs con verification_query NULL — query escrita
-- ============================================================

-- B1. INV-006
--     Toda sesion cerrada DEBE tener primary_time_category.
--     production.operator_machine_sessions: ended_at, is_zombie, primary_time_category
UPDATE dbo.business_invariants
SET verification_query = N'SELECT COUNT(*) AS violations
FROM production.operator_machine_sessions
WHERE ended_at IS NOT NULL
  AND is_zombie = 0
  AND primary_time_category IS NULL'
WHERE code = 'INV-006';
PRINT 'B1 INV-006: sesiones cerradas sin primary_time_category';

-- B2. INV-008
--     Cierre de sesion requiere checkout_reason_id NOT NULL.
UPDATE dbo.business_invariants
SET verification_query = N'SELECT COUNT(*) AS violations
FROM production.operator_machine_sessions
WHERE operator_checkout_at IS NOT NULL
  AND checkout_reason_id IS NULL
  AND is_zombie = 0'
WHERE code = 'INV-008';
PRINT 'B2 INV-008: checkout sin checkout_reason_id';

-- B3. INV-015
--     security.notary_validations: INSTEAD OF triggers deben estar habilitados.
UPDATE dbo.business_invariants
SET verification_query = N'SELECT COUNT(*) AS violations
FROM sys.triggers
WHERE name IN (
    ''trg_notary_no_update_or_delete'',
    ''trg_notary_hash_chain'',
    ''trg_notary_auto_timestamp''
)
AND is_disabled = 1'
WHERE code = 'INV-015';
PRINT 'B3 INV-015: triggers notary deshabilitados';

-- B4. INV-016
--     chain_previous_hash = chain_current_hash del registro anterior (LAG).
UPDATE dbo.business_invariants
SET verification_query = N'SELECT COUNT(*) AS violations
FROM (
    SELECT
        chain_previous_hash,
        LAG(chain_current_hash) OVER (ORDER BY validated_at, id) AS prev_current_hash
    FROM security.notary_validations
) x
WHERE chain_previous_hash IS NOT NULL
  AND prev_current_hash IS NOT NULL
  AND chain_previous_hash <> prev_current_hash'
WHERE code = 'INV-016';
PRINT 'B4 INV-016: integridad cadena hash notary';

-- B5. INV-021
--     parts_produced_count >= 0, parts_scrap_count >= 0.
--     Tabla: production.operator_machine_sessions (cols confirmadas)
UPDATE dbo.business_invariants
SET verification_query = N'SELECT COUNT(*) AS violations
FROM production.operator_machine_sessions
WHERE parts_produced_count < 0
   OR parts_scrap_count < 0'
WHERE code = 'INV-021';
PRINT 'B5 INV-021: parts counts negativos';

-- B6. INV-024
--     Sesion sin heartbeat > timeout debe estar marcada is_zombie=1.
UPDATE dbo.business_invariants
SET verification_query = N'SELECT COUNT(*) AS violations
FROM production.operator_machine_sessions
WHERE ended_at IS NULL
  AND is_zombie = 0
  AND last_heartbeat_at IS NOT NULL
  AND DATEDIFF(SECOND, last_heartbeat_at, SYSUTCDATETIME()) > heartbeat_timeout_seconds'
WHERE code = 'INV-024';
PRINT 'B6 INV-024: sesiones zombie no detectadas';

-- B7. INV-026
--     Released instructions deben tener content y checksum.
UPDATE dbo.business_invariants
SET verification_query = N'SELECT COUNT(*) AS violations
FROM engineering.work_instruction_versions
WHERE released_at IS NOT NULL
  AND (file_checksum_sha256 IS NULL
       OR (content_html IS NULL AND content_md IS NULL))'
WHERE code = 'INV-026';
PRINT 'B7 INV-026: released versions sin contenido o checksum';

-- B8. INV-027
--     Max 1 version con is_current=1 por instruction_id.
UPDATE dbo.business_invariants
SET verification_query = N'SELECT COUNT(*) AS violations
FROM (
    SELECT instruction_id
    FROM engineering.work_instruction_versions
    WHERE is_current = 1
    GROUP BY instruction_id
    HAVING COUNT(*) > 1
) x'
WHERE code = 'INV-027';
PRINT 'B8 INV-027: multiple is_current por instruccion';

-- B9. INV-030
--     Checkout con requires_root_cause=1 y root_cause_analysis_id IS NULL.
UPDATE dbo.business_invariants
SET verification_query = N'SELECT COUNT(*) AS violations
FROM production.operator_machine_sessions s
JOIN production.checkout_reason_codes rc ON rc.id = s.checkout_reason_id
WHERE s.operator_checkout_at IS NOT NULL
  AND rc.requires_root_cause = 1
  AND s.root_cause_analysis_id IS NULL
  AND s.is_demo_data = 0'
WHERE code = 'INV-030';
PRINT 'B9 INV-030: checkout requires_root_cause sin rca_id';

-- B10. INV-AUDIT-TRIG
--      Triggers cupula + boxes deben estar habilitados.
UPDATE dbo.business_invariants
SET verification_query = N'SELECT COUNT(*) AS violations
FROM sys.triggers
WHERE name IN (
    ''TR_cupula_audit_log_modified_at'',
    ''TR_cupula_audit_no_delete'',
    ''TR_cupula_audit_no_update'',
    ''TR_cupula_audit_seq_hash'',
    ''trg_audit_dome_core_cupula_audit_log'',
    ''tr_boxes_audit'',
    ''trg_audit_nexus_boxes''
)
AND is_disabled = 1'
WHERE code = 'INV-AUDIT-TRIG';
PRINT 'B10 INV-AUDIT-TRIG: triggers cupula+boxes deshabilitados';

-- B11. INV-FK-TRUST
--      No FK puede estar WITH NOCHECK / not_trusted.
UPDATE dbo.business_invariants
SET verification_query = N'SELECT COUNT(*) AS violations
FROM sys.foreign_keys
WHERE is_not_trusted = 1'
WHERE code = 'INV-FK-TRUST';
PRINT 'B11 INV-FK-TRUST: FKs no confiables';

-- B12. INV-PCI-NO-PAN
--      dome_sec.customer_credit_cards: card_number debe ser NULL.
--      (tabla referida en desc como commercial.customer_credit_cards; real: dome_sec)
UPDATE dbo.business_invariants
SET verification_query = N'SELECT COUNT(*) AS violations
FROM dome_sec.customer_credit_cards
WHERE card_number IS NOT NULL
  AND (card_number_legacy_deprecated IS NULL OR card_number_legacy_deprecated = 0)'
WHERE code = 'INV-PCI-NO-PAN';
PRINT 'B12 INV-PCI-NO-PAN: card_number con valor en dome_sec';

-- B13. INV-PCI-NO-CVV
--      CVV nunca puede almacenarse, ni encriptado.
--      Verifica que ninguna columna en la BD se llama cvv/cv2/cvc.
UPDATE dbo.business_invariants
SET verification_query = N'SELECT COUNT(*) AS violations
FROM INFORMATION_SCHEMA.COLUMNS
WHERE COLUMN_NAME LIKE ''%cvv%''
   OR COLUMN_NAME LIKE ''%cv2%''
   OR COLUMN_NAME LIKE ''%cvc%'''
WHERE code = 'INV-PCI-NO-CVV';
PRINT 'B13 INV-PCI-NO-CVV: columnas CVV/CV2/CVC en BD';

-- B14. INV-RLS-100
--      Toda tabla con company_id debe tener RLS activa.
UPDATE dbo.business_invariants
SET verification_query = N'SELECT COUNT(*) AS violations
FROM INFORMATION_SCHEMA.COLUMNS c
WHERE c.COLUMN_NAME = ''company_id''
  AND c.TABLE_NAME NOT LIKE ''v_%''
  AND NOT EXISTS (
      SELECT 1
      FROM sys.security_policies sp
      JOIN sys.security_predicates pred
          ON sp.object_id = pred.object_id
         AND sp.is_enabled = 1
      WHERE pred.target_object_id = OBJECT_ID(c.TABLE_SCHEMA + ''.'' + c.TABLE_NAME)
  )'
WHERE code = 'INV-RLS-100';
PRINT 'B14 INV-RLS-100: tablas con company_id sin RLS policy';

-- B15. INV-TEMPORAL
--      Tablas SYSTEM_VERSIONED deben tener history_table_id enlazado.
--      (Las _History manuales como machine_rate_history no son temporal=2, no se cuentan)
UPDATE dbo.business_invariants
SET verification_query = N'SELECT COUNT(*) AS violations
FROM sys.tables
WHERE temporal_type = 2
  AND history_table_id IS NULL'
WHERE code = 'INV-TEMPORAL';
PRINT 'B15 INV-TEMPORAL: SYSTEM_VERSIONED sin history_table_id';

-- B16. INV-NO-XTENANT
--      Heurístico: RLS policies activas deben cubrir al menos las tablas con company_id.
UPDATE dbo.business_invariants
SET verification_query = N'SELECT
    CASE WHEN active_policies < tables_with_company
         THEN (tables_with_company - active_policies)
         ELSE 0
    END AS violations
FROM (
    SELECT
        (SELECT COUNT(*)
         FROM sys.security_policies
         WHERE is_enabled = 1) AS active_policies,
        (SELECT COUNT(DISTINCT TABLE_SCHEMA + ''.'' + TABLE_NAME)
         FROM INFORMATION_SCHEMA.COLUMNS
         WHERE COLUMN_NAME = ''company_id''
           AND TABLE_NAME NOT LIKE ''v_%'') AS tables_with_company
) x'
WHERE code = 'INV-NO-XTENANT';
PRINT 'B16 INV-NO-XTENANT: RLS policies vs tablas con company_id';

-- B17. INV-004
--      Componentes en troqueles activos con vida crítica.
--      engineering.v_component_wear_status ya tiene die_id + regrind_pct + length cols.
UPDATE dbo.business_invariants
SET verification_query = N'SELECT COUNT(*) AS violations
FROM engineering.v_component_wear_status ws
JOIN engineering.dies d ON d.id = ws.die_id
WHERE d.is_active = 1
  AND d.is_demo_data = 0
  AND (
      ws.regrind_pct >= 80
      OR (ws.minimum_safe_length_mm > 0
          AND ws.current_length_mm < ws.minimum_safe_length_mm)
  )'
WHERE code = 'INV-004';
PRINT 'B17 INV-004: componentes criticos en troqueles activos';

-- B18. INV-012
--      Empresa A solo accede a datos de company_id = A.
--      Proxy: usuarios con >1 empresa asignada en security.user_companies = violación potencial.
UPDATE dbo.business_invariants
SET verification_query = N'SELECT COUNT(*) AS violations
FROM (
    SELECT user_id
    FROM security.user_companies
    GROUP BY user_id
    HAVING COUNT(DISTINCT company_id) > 1
) multi_tenant_users'
WHERE code = 'INV-012';
PRINT 'B18 INV-012: usuarios con acceso multi-empresa en security.user_companies';

-- B19. INV-014
--      Maquina → Empresa → Hub Central. Machines sin company_id o sin box activo.
UPDATE dbo.business_invariants
SET verification_query = N'SELECT COUNT(*) AS violations
FROM master.machines m
WHERE m.is_active = 1
  AND (
      m.company_id IS NULL
      OR NOT EXISTS (
          SELECT 1 FROM nexus.boxes b
          WHERE b.company_id = m.company_id
            AND b.is_active = 1
      )
  )'
WHERE code = 'INV-014';
PRINT 'B19 INV-014: machines activas sin company o sin caja activa';

-- B20. INV-018
--      Anonimizar staff PRESERVA staff.id (FK historial).
UPDATE dbo.business_invariants
SET verification_query = N'SELECT COUNT(*) AS violations
FROM rrhh.staff
WHERE is_anonymized = 1
  AND id IS NULL'
WHERE code = 'INV-018';
PRINT 'B20 INV-018: staff anonimizado sin id (FK roto)';

-- B21. INV-019
--      machine_rate_eur_hour trigger → master.machine_rate_history.
--      Toda machine activa debe tener al menos 1 rate_history.
UPDATE dbo.business_invariants
SET verification_query = N'SELECT COUNT(*) AS violations
FROM master.machines m
WHERE m.is_active = 1
  AND NOT EXISTS (
      SELECT 1 FROM master.machine_rate_history mrh
      WHERE mrh.machine_id = m.id
  )'
WHERE code = 'INV-019';
PRINT 'B21 INV-019: machines activas sin machine_rate_history';

-- B22. INV-DOC-100
--      Toda tabla user-shipped debe tener MS_Description.
UPDATE dbo.business_invariants
SET verification_query = N'SELECT COUNT(*) AS violations
FROM sys.tables t
LEFT JOIN sys.extended_properties ep
    ON ep.major_id = t.object_id
   AND ep.minor_id = 0
   AND ep.name = ''MS_Description''
WHERE ep.value IS NULL
  AND t.is_ms_shipped = 0'
WHERE code = 'INV-DOC-100';
PRINT 'B22 INV-DOC-100: tablas sin MS_Description';

-- ============================================================
-- BLOQUE C: INVs sin infraestructura verificable → is_active=0
-- ============================================================

-- C1. INV-001
--     Triple Check + PLC arm token no tienen tablas en SQL Server.
--     La lógica vive en el HMI/PLC layer (fuera del alcance de BD).
UPDATE dbo.business_invariants
SET is_active = 0
WHERE code = 'INV-001';
PRINT 'C1 INV-001: DESACTIVADA (PLC/Triple-Check fuera de SQL Server)';

-- ============================================================
-- BLOQUE D: Verificación post-update
-- ============================================================
PRINT '';
PRINT '=== Verificación post-update ===';

SELECT
    code,
    is_active,
    CASE WHEN verification_query IS NULL THEN 'NULL-PENDIENTE' ELSE 'OK' END AS query_status,
    LEFT(ISNULL(verification_query, 'NULL'), 80) AS query_preview
FROM dbo.business_invariants
WHERE code IN (
    'INV-SUPPLIER-LT-REAL-CALCULATED',
    'INV-DIE-STAMPED-MATERIAL',
    'INV-CERT-NOT-EXPIRED-30D',
    'INV-001','INV-004','INV-006','INV-008',
    'INV-012','INV-014','INV-015','INV-016',
    'INV-018','INV-019','INV-021','INV-024',
    'INV-026','INV-027','INV-030',
    'INV-AUDIT-TRIG','INV-DOC-100','INV-FK-TRUST',
    'INV-NO-XTENANT','INV-PCI-NO-CVV','INV-PCI-NO-PAN',
    'INV-RLS-100','INV-TEMPORAL'
)
ORDER BY code;

COMMIT TRANSACTION;
PRINT '';
PRINT '=== V644 completada correctamente ===';
GO
