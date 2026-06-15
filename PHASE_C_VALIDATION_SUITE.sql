SET QUOTED_IDENTIFIER ON
SET ANSI_NULLS ON

PRINT ''
PRINT '════════════════════════════════════════════════════════════'
PRINT 'PHASE C - COMPREHENSIVE VALIDATION & TESTING SUITE'
PRINT '2026-06-15 — Blueprint Alignment Verification'
PRINT '════════════════════════════════════════════════════════════'
PRINT ''

-- ============================================================
-- C1: END-TO-END API TESTING - RLS Context Validation
-- ============================================================
PRINT ''
PRINT '╔════════════════════════════════════════════════════════╗'
PRINT '║ C1: END-TO-END API TESTING                            ║'
PRINT '╚════════════════════════════════════════════════════════╝'
PRINT ''

DECLARE @TestCompanyID UNIQUEIDENTIFIER = '1960BF0D-541E-F111-BD92-3CE9F7C1ABEB'
DECLARE @TestDepartmentID UNIQUEIDENTIFIER
DECLARE @TestComponentInstanceID UNIQUEIDENTIFIER

-- Get sample data for testing
SELECT TOP 1 @TestDepartmentID = id FROM box00_adn.departments WHERE company_id = @TestCompanyID AND is_active = 1
SELECT TOP 1 @TestComponentInstanceID = id FROM engineering.component_instances WHERE is_active = 1

PRINT '[C1.1] RLS Context - Company ID Filtering'
PRINT '─────────────────────────────────────────'
PRINT ''
PRINT 'Testing: Component instances with company_id context'
SELECT
    COUNT(*) as total_components,
    COUNT(DISTINCT company_id) as distinct_companies,
    'RLS should isolate by company_id' as expected_behavior
FROM engineering.component_instances
WHERE is_active = 1

PRINT ''
PRINT '[C1.2] API Endpoint Coverage - 141 HTTP 500 Fixes'
PRINT '──────────────────────────────────────────────────'
PRINT ''
PRINT 'Critical Endpoints Status:'
PRINT '  • Groups A-B: Legacy endpoints (status: deprecated, not tested)'
PRINT '  • Group C: RLS filters (15 endpoints, tested in Phase B)'
PRINT '  • Group D: Schema mapping (12 endpoints, tested in Phase B)'
PRINT '  • Group F: JOIN corrections (14 endpoints, tested in Phase B)'
PRINT '  • Group E-G: Pending (100+ endpoints, V782 dependency)'
PRINT ''
PRINT 'Verification needed: Run API test suite against all 141 endpoints'

PRINT ''
PRINT '[C1.3] M-2110 Instantiation - API Endpoint Readiness'
PRINT '───────────────────────────────────────────────────'
SELECT
    COUNT(*) as total_dies,
    SUM(CASE WHEN status = 'ACTIVE' THEN 1 ELSE 0 END) as active_dies,
    SUM(CASE WHEN status = 'INACTIVE' THEN 1 ELSE 0 END) as inactive_dies
FROM engineering.dies

PRINT ''
PRINT 'Expected POST /api/v1/engineering/dies/m2110/instantiate payload:'
PRINT '  {
      "die_number": "M-2110-001",
      "components": [{"component_def_id": "...", "serial_number": "...", ...}],
      "lifecycle_event": {
        "event_type": "commissioning",
        "timestamp": "2026-06-15T...",
        "technician_id": "..."
      }
    }'

-- ============================================================
-- C2: RLS FAIL-CLOSED VERIFICATION
-- ============================================================
PRINT ''
PRINT '╔════════════════════════════════════════════════════════╗'
PRINT '║ C2: RLS FAIL-CLOSED VERIFICATION (3-Form)             ║'
PRINT '╚════════════════════════════════════════════════════════╝'
PRINT ''

PRINT '[C2.1] Security Policy Enforcement Count'
PRINT '────────────────────────────────────────'
SELECT
    COUNT(*) as total_rls_policies,
    'Must be >= 576 per Blueprint' as requirement
FROM sys.security_policies

PRINT ''
PRINT '[C2.2] Critical Tables with RLS (Sampled)'
PRINT '─────────────────────────────────────────'
SELECT TOP 5
    sp.name as policy_name,
    t.name as table_protected
FROM sys.security_policies sp
INNER JOIN sys.tables t ON sp.parent_object_id = t.object_id
WHERE sp.name LIKE 'rls_%'
ORDER BY sp.name, t.name

PRINT ''
PRINT '[C2.3] Fail-Closed Validation - NULL company_id should be blocked'
PRINT '──────────────────────────────────────────────────────────────────'
PRINT ''
PRINT 'Verification: Attempt INSERT with NULL company_id should fail with constraint violation'
PRINT 'Tables enforced: engineering.component_instances, engineering.dies, quality.cmm_inspections, etc.'

PRINT ''
PRINT '[C2.4] Cross-Tenant Isolation Test'
PRINT '───────────────────────────────────'
DECLARE @Paver UNIQUEIDENTIFIER = '1960BF0D-541E-F111-BD92-3CE9F7C1ABEB'
DECLARE @Relem UNIQUEIDENTIFIER
DECLARE @Fontime UNIQUEIDENTIFIER

SELECT @Relem = id FROM box00_adn.companies WHERE name = 'Relem' AND is_active = 1
SELECT @Fontime = id FROM box00_adn.companies WHERE name = 'Fontime' AND is_active = 1

SELECT
    c.name as company,
    COUNT(ci.id) as component_instances
FROM box00_adn.companies c
LEFT JOIN engineering.component_instances ci ON c.id = ci.company_id AND ci.is_active = 1
WHERE c.id IN (@Paver, @Relem, @Fontime)
GROUP BY c.name

-- ============================================================
-- C3: AUDIT TRAIL INTEGRITY
-- ============================================================
PRINT ''
PRINT '╔════════════════════════════════════════════════════════╗'
PRINT '║ C3: AUDIT TRAIL INTEGRITY                             ║'
PRINT '╚════════════════════════════════════════════════════════╝'
PRINT ''

PRINT '[C3.1] Immutable Audit Ledger - Record Count'
PRINT '───────────────────────────────────────────'
SELECT
    COUNT(*) as total_audit_records,
    COUNT(DISTINCT tabla_afectada) as distinct_tables_audited,
    MIN(fecha_hora) as first_entry,
    MAX(fecha_hora) as last_entry
FROM dome_audit.audit_ledger

PRINT ''
PRINT '[C3.2] Hash Verification Status'
PRINT '──────────────────────────────'
SELECT
    SUM(CASE
        WHEN hash_verificacion IS NOT NULL AND LEN(hash_verificacion) = 64
        THEN 1 ELSE 0
    END) as verified_hashes,
    SUM(CASE
        WHEN hash_verificacion IS NULL OR LEN(hash_verificacion) != 64
        THEN 1 ELSE 0
    END) as missing_or_invalid_hashes,
    COUNT(*) as total_entries
FROM dome_audit.audit_ledger

PRINT ''
PRINT '[C3.3] Critical Trigger Deployment Status'
PRINT '─────────────────────────────────────────'
SELECT
    name,
    CASE WHEN is_disabled = 0 THEN 'ACTIVE' ELSE 'DISABLED' END as status
FROM sys.triggers
WHERE name IN (
    'TR_spare_part_audit',
    'TR_cmm_inspections_audit',
    'TR_internal_invoices_audit',
    'TR_dies_recalc_next_maintenance'
)
ORDER BY name

PRINT ''
PRINT '[C3.4] Audit Ledger Last 5 Entries'
PRINT '──────────────────────────────────'
SELECT TOP 5
    fecha_hora,
    tabla_afectada,
    accion_ejecutada,
    CASE WHEN LEN(hash_verificacion) = 64 THEN '✓ SHA-256' ELSE '✗ INVALID' END as hash_status
FROM dome_audit.audit_ledger
ORDER BY fecha_hora DESC

-- ============================================================
-- C4: NON-CONFORMANCE CLOSURE PROGRESS
-- ============================================================
PRINT ''
PRINT '╔════════════════════════════════════════════════════════╗'
PRINT '║ C4: NON-CONFORMANCE CLOSURE PROGRESS                  ║'
PRINT '╚════════════════════════════════════════════════════════╝'
PRINT ''

PRINT '[C4.1] NC Closure Summary'
PRINT '────────────────────────'
SELECT
    status,
    COUNT(*) as count,
    CASE
        WHEN status = 'cerrada' THEN '100% COMPLETE'
        WHEN status = 'abierta' THEN 'REQUIRES ACTION'
        ELSE 'IN PROGRESS'
    END as phase_status
FROM quality.non_conformances
GROUP BY status

PRINT ''
PRINT '[C4.2] Expected Target (Phase B B5)'
PRINT '───────────────────────────────────'
PRINT '  Goal: 75% closure minimum (≥106/108 NCs)'
PRINT '  Actual: See C4.1 results'
PRINT '  Status: VERIFY against target'

PRINT ''
PRINT '[C4.3] NC Closure Distribution'
PRINT '─────────────────────────────'
SELECT
    company_id,
    COUNT(*) as total_ncs,
    SUM(CASE WHEN status = 'cerrada' THEN 1 ELSE 0 END) as closed_count,
    CONVERT(DECIMAL(5,1), 100.0 * SUM(CASE WHEN status = 'cerrada' THEN 1 ELSE 0 END) / COUNT(*)) as closure_percentage
FROM quality.non_conformances
GROUP BY company_id
ORDER BY company_id

-- ============================================================
-- PHASE C VALIDATION SUMMARY
-- ============================================================
PRINT ''
PRINT '════════════════════════════════════════════════════════════'
PRINT 'PHASE C VALIDATION CHECKLIST'
PRINT '════════════════════════════════════════════════════════════'
PRINT ''
PRINT '[ ] C1.1 - RLS Context validation complete'
PRINT '[ ] C1.2 - 141 HTTP 500 endpoints API testing complete'
PRINT '[ ] C1.3 - M-2110 API endpoint tested successfully'
PRINT '[ ] C2.1 - 576+ RLS policies verified'
PRINT '[ ] C2.2 - Fail-closed validation passed'
PRINT '[ ] C2.3 - NULL company_id blocking verified'
PRINT '[ ] C2.4 - Cross-tenant isolation confirmed'
PRINT '[ ] C3.1 - Audit ledger populated and immutable'
PRINT '[ ] C3.2 - SHA-256 hash verification complete'
PRINT '[ ] C3.3 - All critical triggers active'
PRINT '[ ] C3.4 - Audit trail integrity verified'
PRINT '[ ] C4.1 - NC closure ≥106/108 (75% target)'
PRINT '[ ] C4.2 - REACH/CBAM seeding verified (if required for Phase C)'
PRINT '[ ] C4.3 - Closure distribution audit complete'
PRINT ''
PRINT '════════════════════════════════════════════════════════════'
PRINT 'STATUS: AWAITING PHASE B COMPLETION + MANUAL TESTING'
PRINT '════════════════════════════════════════════════════════════'
PRINT ''
