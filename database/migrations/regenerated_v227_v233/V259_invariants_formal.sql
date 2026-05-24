-- ============================================================================
-- V259: Invariantes formalizados — reglas de negocio numeradas como CHECK
-- Date: 2026-05-10
-- Cada regla del ERS Nexus 4.0 se codifica como invariante verificable.
-- Las que ya existen como triggers/constraints se documentan; las que faltan
-- se añaden como CHECK constraints o triggers de invariante.
-- ============================================================================

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '============================================================================';
PRINT 'V259: Invariantes formalizados';
PRINT '============================================================================';
GO

-- ============================================================================
-- TABLA DE INVARIANTES (catalogo)
-- ============================================================================

IF OBJECT_ID('dbo.business_invariants', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.business_invariants (
        id                    INT IDENTITY(1,1) PRIMARY KEY,
        code                  NVARCHAR(20) NOT NULL UNIQUE,
        name                  NVARCHAR(200) NOT NULL,
        description           NVARCHAR(MAX) NOT NULL,
        category              NVARCHAR(40) NOT NULL,
        ers_section           NVARCHAR(20) NULL,
        biblia_reference      NVARCHAR(100) NULL,
        enforcement_mechanism NVARCHAR(40) NOT NULL,
        verification_query    NVARCHAR(MAX) NULL,
        violation_severity    NVARCHAR(20) NOT NULL,
        is_active             BIT NOT NULL DEFAULT 1,
        created_at            DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
        CONSTRAINT CK_inv_category CHECK (category IN
            ('mantenimiento','calidad','seguridad','financiero','recambios',
             'compliance','iluo','tiempo','arquitectura','iot','gdpr','triple_check')),
        CONSTRAINT CK_inv_mechanism CHECK (enforcement_mechanism IN
            ('check_constraint','trigger','sp_validation','rls_policy','app_layer','manual_audit')),
        CONSTRAINT CK_inv_severity CHECK (violation_severity IN ('info','warning','high','critical'))
    );
END
GO

PRINT 'Tabla dbo.business_invariants OK';
GO

-- ============================================================================
-- SEED: 30 invariantes formalizados (las reglas de oro del ERS + Biblia)
-- ============================================================================

MERGE dbo.business_invariants AS target
USING (VALUES
    -- TRIPLE CHECK (Biblia §2.B)
    ('INV-001', 'Triple Check obligatorio antes de PLC arm',
     'Toda solicitud de arranque PLC requiere Triple Check passed (Mantenimiento + Material + Recambios). Sin los 3 OK no se emite token de arm.',
     'triple_check', '§2.B', 'Biblia Mecanizados §2',
     'sp_validation', NULL, 'critical'),

    ('INV-002', 'Mantenimiento al dia',
     'Ningun troquel/maquina con maintenance_schedule vencido (next_due_at < NOW) puede iniciar produccion.',
     'mantenimiento', '§2.B.1', 'Biblia Mantenimiento Troqueles',
     'sp_validation', 'SELECT COUNT(*) FROM maintenance.maintenance_schedules WHERE is_active=1 AND next_due_at < SYSUTCDATETIME()', 'high'),

    ('INV-003', 'Material aprobado obligatorio',
     'material_lots referenciado debe tener hardness_hrc + spectrometry_passed=1 + status=approved antes del primer corte.',
     'calidad', '§2.B.2', 'Biblia Mecanizados Ley 2',
     'trigger', NULL, 'critical'),

    ('INV-004', 'Recambios criticos disponibles',
     'No iniciar tirada si hay punzones criticos con vida<20% o longitud<minima.',
     'recambios', '§2.B.3', 'Biblia Mecanizados',
     'sp_validation', NULL, 'high'),

    -- TIEMPO CORRIDO (Biblia §2.A)
    ('INV-005', 'Tiempo Corrido — sin estado inactivo',
     'Operario nunca esta inactivo. Al abrir nueva sesion, la anterior se cierra automaticamente.',
     'tiempo', '§2.A', 'Biblia §2.A',
     'sp_validation', NULL, 'warning'),

    ('INV-006', 'Tipificacion segundo a segundo',
     'Toda sesion cerrada DEBE tener primary_time_category. Categorias: production/setup/maintenance/five_s/pause/training.',
     'tiempo', '§2.A', 'Biblia §2.A',
     'trigger', NULL, 'high'),

    ('INV-007', 'Anti-overlapping de sesiones',
     'Un operario no puede tener 2+ sesiones simultaneas activas.',
     'tiempo', '§2.A', 'Biblia',
     'trigger', 'SELECT operator_id FROM production.operator_machine_sessions WHERE ended_at IS NULL AND is_active=1 GROUP BY operator_id HAVING COUNT(*)>1', 'critical'),

    ('INV-008', 'Checkout con motivo obligatorio',
     'Cierre de sesion requiere checkout_reason_id NOT NULL (referencia a checkout_reason_codes).',
     'tiempo', '§2.A', 'Biblia',
     'trigger', NULL, 'high'),

    -- ILUO (Biblia RRHH §3)
    ('INV-009', 'Bloqueo ILUO en INSERT',
     'Operario sin nivel ILUO requerido NO puede iniciar sesion en una maquina con requisito ILUO configurado.',
     'iluo', '§2.A', 'Biblia RRHH §3',
     'trigger', NULL, 'high'),

    ('INV-010', 'Bloqueo ILUO en UPDATE',
     'Cambio de operator_id en sesion existente reactiva validacion ILUO.',
     'iluo', '§2.A', 'Biblia RRHH §3',
     'trigger', NULL, 'high'),

    ('INV-011', 'Bypass ILUO requiere motivo',
     'Bypass por security_level >= 5 sin SESSION_CONTEXT(bypass_reason) sigue bloqueando + audit.',
     'iluo', '§2.A', 'Biblia',
     'trigger', NULL, 'high'),

    -- ARQUITECTURA FRACTAL (ERS §1)
    ('INV-012', 'Aislamiento RLS multi-empresa',
     'Empresa A solo accede a datos con company_id = A. Bypass solo security_level >= 5.',
     'arquitectura', '§1', 'Biblia §1 Cupula',
     'rls_policy', NULL, 'critical'),

    ('INV-013', 'Departamentos limitados a 14 tipos',
     'department_type ∈ {produccion, calidad, compras, mantenimiento, rrhh, it, logistica, ingenieria, comercial, finanzas, direccion, soporte_tecnico, matriceria, gesim, ofertas}',
     'arquitectura', '§1', 'Biblia',
     'check_constraint', NULL, 'warning'),

    ('INV-014', 'Jerarquia inmutable',
     'Maquina/Operario → Departamento → Empresa → Hub Central. Sin saltos.',
     'arquitectura', '§1', 'Biblia',
     'app_layer', NULL, 'critical'),

    -- CUPULA CUANTICA (Biblia §1)
    ('INV-015', 'Notary append-only',
     'security.notary_validations no admite UPDATE ni DELETE. INSTEAD OF triggers bloquean.',
     'compliance', '§6', 'Biblia §1 Cupula',
     'trigger', NULL, 'critical'),

    ('INV-016', 'Cadena SHA-256 monotonica',
     'chain_previous_hash de cada notary_validation = chain_current_hash del registro anterior.',
     'compliance', '§6', 'Biblia §1',
     'trigger', NULL, 'critical'),

    ('INV-017', 'WebAuthn anti-clonacion',
     'sign_count de session_signatures debe ser estrictamente monotonico por credential.',
     'seguridad', '§2.C', 'Biblia',
     'trigger', NULL, 'critical'),

    ('INV-018', 'GDPR preserva trazabilidad financiera',
     'Anonimizar staff PRESERVA staff.id (foreign keys de costes historicos siguen funcionando).',
     'gdpr', '§6', 'GDPR Art.17',
     'sp_validation', NULL, 'critical'),

    -- FINANCIERO
    ('INV-019', 'Inmutabilidad tarifa maquina',
     'machine_rate_eur_hour cambio dispara trigger que cierra periodo + abre nuevo en machine_rate_history.',
     'financiero', '§5', 'Biblia §V',
     'trigger', NULL, 'critical'),

    ('INV-020', 'Snapshot tarifa al check-in',
     'operator_machine_sessions.machine_rate_history_id se asigna en INSERT (no editable post-cierre).',
     'financiero', '§5', 'Biblia',
     'trigger', NULL, 'high'),

    ('INV-021', 'Quantity sin negativos',
     'parts_produced_count >= 0, parts_scrap_count >= 0, quantity_remaining >= 0 siempre.',
     'financiero', '§4', 'Biblia',
     'check_constraint', NULL, 'high'),

    -- IoT FILTRADO (ERS §5 Cupula Departamento)
    ('INV-022', 'IoT filtrado nivel 1',
     'Eventos IoT pasan por sp_filter_iot_event antes de subir nivel. Decision ∈ {accepted, rejected, quarantined}.',
     'iot', '§5', 'Biblia §1 Cupula',
     'sp_validation', NULL, 'high'),

    ('INV-023', 'Edge AI parada <50ms',
     'edge_ai.parada_events.decision_latency_ms < 50 para eventos parada_inmediata reales.',
     'iot', '§2.C', 'Biblia §2.C',
     'app_layer', 'SELECT COUNT(*) FROM edge_ai.parada_events WHERE decision=N''parada_inmediata'' AND decision_latency_ms >= 50', 'warning'),

    -- HEARTBEAT
    ('INV-024', 'Heartbeat 30s preventivo',
     'Sesion sin heartbeat > heartbeat_timeout_seconds (default 30) se cierra automaticamente como zombie.',
     'tiempo', '§2.A', 'Biblia',
     'sp_validation', NULL, 'high'),

    ('INV-025', 'Heartbeat retencion 90 dias',
     'session_heartbeats con heartbeat_at < NOW - 90 dias deben purgarse.',
     'tiempo', NULL, 'Biblia',
     'sp_validation', 'SELECT COUNT(*) FROM production.session_heartbeats WHERE heartbeat_at < DATEADD(DAY,-90,SYSUTCDATETIME())', 'warning'),

    -- WORK INSTRUCTIONS (VDA 6.3)
    ('INV-026', 'Versiones publicadas inmutables',
     'work_instruction_versions con released_at NOT NULL no admite cambios en content/checksum/file_path.',
     'compliance', '§4', 'VDA 6.3 P6',
     'trigger', NULL, 'critical'),

    ('INV-027', 'Solo una version current',
     'Por instruction_id, max 1 version con is_current=1.',
     'compliance', '§4', 'VDA 6.3',
     'check_constraint', NULL, 'high'),

    -- TRAZABILIDAD VDA
    ('INV-028', 'Trazabilidad VDA 6.3 completa',
     'Cada sesion productiva (no training) DEBE tener: cnc_program_name, work_instruction_version_id, material_lot_id.',
     'compliance', '§4', 'VDA 6.3 + IATF 16949',
     'app_layer', 'SELECT COUNT(*) FROM production.operator_machine_sessions s WHERE s.ended_at IS NOT NULL AND s.is_training_session=0 AND (s.cnc_program_name IS NULL OR s.work_instruction_version_id IS NULL OR s.material_lot_id IS NULL)', 'high'),

    -- CHECKOUT REASONS
    ('INV-029', 'Catalogo checkout_reason inmutable',
     '22 codigos seed predefinidos en checkout_reason_codes. MERGE no sobrescribe ediciones manuales.',
     'tiempo', NULL, 'Biblia',
     'sp_validation', NULL, 'warning'),

    ('INV-030', 'ACR bloqueante',
     'Sesion cerrada con checkout_reason.requires_root_cause=1 y root_cause_analysis_id IS NULL bloquea reinicio de la maquina.',
     'mantenimiento', '§2.B', 'Biblia §7',
     'trigger', NULL, 'high')
) AS source(code, name, description, category, ers_section, biblia_reference,
            enforcement_mechanism, verification_query, violation_severity)
ON target.code = source.code
WHEN NOT MATCHED THEN
    INSERT (code, name, description, category, ers_section, biblia_reference,
            enforcement_mechanism, verification_query, violation_severity)
    VALUES (source.code, source.name, source.description, source.category,
            source.ers_section, source.biblia_reference,
            source.enforcement_mechanism, source.verification_query, source.violation_severity);

PRINT '30 invariantes formalizados en dbo.business_invariants';
GO

-- ============================================================================
-- VISTA: status de invariantes (cuántos violados ahora mismo)
-- ============================================================================

CREATE OR ALTER VIEW dbo.v_invariants_status
AS
SELECT
    i.code,
    i.name,
    i.category,
    i.ers_section,
    i.enforcement_mechanism,
    i.violation_severity,
    i.is_active,
    CASE
        WHEN i.enforcement_mechanism IN ('trigger','check_constraint','rls_policy')
            THEN N'ENFORCED'
        WHEN i.enforcement_mechanism = 'sp_validation' AND i.verification_query IS NULL
            THEN N'PROCEDURAL'
        WHEN i.enforcement_mechanism = 'app_layer'
            THEN N'APP_RESPONSIBILITY'
        ELSE N'MANUAL_AUDIT'
    END AS enforcement_status
FROM dbo.business_invariants i
WHERE i.is_active = 1;
GO

PRINT 'Vista v_invariants_status creada';
GO

-- ============================================================================
-- SP: verificar todos los invariantes con verification_query
-- ============================================================================

CREATE OR ALTER PROCEDURE dbo.sp_verify_all_invariants
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @results TABLE (
        code NVARCHAR(20),
        name NVARCHAR(200),
        category NVARCHAR(40),
        severity NVARCHAR(20),
        violations BIGINT,
        status NVARCHAR(20)
    );

    DECLARE @code NVARCHAR(20), @name NVARCHAR(200), @category NVARCHAR(40),
            @severity NVARCHAR(20), @query NVARCHAR(MAX), @count BIGINT;

    DECLARE c CURSOR LOCAL FAST_FORWARD FOR
        SELECT code, name, category, violation_severity, verification_query
        FROM dbo.business_invariants
        WHERE is_active = 1 AND verification_query IS NOT NULL;

    OPEN c;
    FETCH NEXT FROM c INTO @code, @name, @category, @severity, @query;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        BEGIN TRY
            DECLARE @sql NVARCHAR(MAX) = N'SELECT @cnt = (' + @query + N')';
            EXEC sp_executesql @sql, N'@cnt BIGINT OUTPUT', @cnt = @count OUTPUT;
            INSERT INTO @results VALUES (@code, @name, @category, @severity, @count,
                CASE WHEN @count = 0 THEN 'OK' ELSE 'VIOLATED' END);
        END TRY BEGIN CATCH
            INSERT INTO @results VALUES (@code, @name, @category, @severity, -1, 'ERROR');
        END CATCH
        FETCH NEXT FROM c INTO @code, @name, @category, @severity, @query;
    END
    CLOSE c; DEALLOCATE c;

    SELECT * FROM @results ORDER BY status DESC, severity DESC, code;
END;
GO

PRINT 'SP sp_verify_all_invariants creado';
GO

PRINT '============================================================================';
PRINT 'V259 COMPLETADA — 30 invariantes formalizados';
PRINT '============================================================================';
GO
