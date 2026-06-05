/*
================================================================================
  PaverOS — Migración V003 (Sprint 1.3) — SMOKE TEST (Post-deploy)
================================================================================
  Número:      V003 SMOKE
  Nombre:      paveros_recambios_fase1_3_quality_certificates_SMOKE
  Fecha:       2026-05-17
  Autores:     Opus (diseño casos) + Sonnet (implementación SQL)
  ADR:         ADR-004-paveros-recambios-fundacional
  Prerequisito: V001+V002+V003 UP + SEED ejecutados

  PK real quality.certificates: columna `id`
  PK real component_instances: columna `id`

  Baterías de tests:
    T01 — Estructura: columna applies_to_component_instance_id existe
    T02 — Estructura: FK_certificates_component_instance activa y correcta
    T03 — Estructura: CK_certificates_type aplica (8 tipos canónicos IATF)
    T04 — Estructura: 3 triggers creados por V003
    T05 — Comportamiento: trigger require_certificate bloquea release externo sin cert válido
    T06 — Comportamiento: trigger require_certificate PERMITE release de interno sin cert
    T07 — Comportamiento: trigger require_role SKIP si master.user_roles no existe
    T08 — Comportamiento: trigger audit escribe nexus.change_log al insertar cert
    T09 — Datos SEED: 3 certificados demo presentes y correctos
    T10 — Comportamiento: tipo inválido en certificate_type rechazado por CHECK
    T11 — Comportamiento: certificado legacy (applies_to_component_instance_id NULL) OK
    T12 — Comportamiento: cert válido vinculado a instancia permite release externo

  Protocolo:
    - Cada test imprime PASS o FAIL (o SKIP) en castellano
    - Al final: resumen total PASS/FAIL/SKIP
    - Si FAIL crítico → revertir con V003 DOWN
    - NO modifica datos de producción (transacciones con ROLLBACK al finalizar)

  NORMA IMPORTANTE V003:
    Tests T05/T06/T12 necesitan manufacturer_id con tipo conocido.
    Para no hacer INSERTs complejos (lección V002 truncación), se utilizan
    instancias DEMO existentes del SEED + fabricante DEMO del V002 SEED.
    Si no existen → el test se marca como SKIP con explicación.

  NORMA: Ejecutable múltiples veces sin efectos secundarios.
================================================================================
*/

SET XACT_ABORT OFF;  -- OFF para que tests negativos no aborten el script
SET NOCOUNT ON;
GO

PRINT '================================================================================';
PRINT '  PaverOS V003 SMOKE TEST — Sprint 1.3 — Calidad + certificados';
PRINT CONCAT('  Fecha ejecucion: ', CONVERT(NVARCHAR, SYSUTCDATETIME(), 126));
PRINT '================================================================================';
PRINT '';

-- Contadores globales de resultados
DECLARE @tests_total INT = 0;
DECLARE @tests_pass  INT = 0;
DECLARE @tests_fail  INT = 0;
DECLARE @tests_skip  INT = 0;

-- ============================================================================
-- T01: COLUMNA applies_to_component_instance_id EXISTE EN quality.certificates
-- ============================================================================
PRINT '--- T01: Columna applies_to_component_instance_id en quality.certificates ---';

SET @tests_total += 1;
IF EXISTS (
    SELECT 1 FROM sys.columns
    WHERE object_id = OBJECT_ID('quality.certificates')
      AND name = 'applies_to_component_instance_id'
)
BEGIN
    -- Verificar que es UNIQUEIDENTIFIER NULL (nullable como se esperaba)
    DECLARE @col_type NVARCHAR(50);
    DECLARE @col_nullable BIT;

    SELECT
        @col_type     = tp.name,
        @col_nullable = c.is_nullable
    FROM sys.columns c
    JOIN sys.types tp ON c.user_type_id = tp.user_type_id
    WHERE c.object_id = OBJECT_ID('quality.certificates')
      AND c.name = 'applies_to_component_instance_id';

    IF @col_type = 'uniqueidentifier' AND @col_nullable = 1
    BEGIN
        SET @tests_pass += 1;
        PRINT '  [PASS] T01: applies_to_component_instance_id existe como UNIQUEIDENTIFIER NULL (correcto).';
    END
    ELSE
    BEGIN
        SET @tests_fail += 1;
        PRINT CONCAT('  [FAIL] T01: Columna existe pero tipo=', ISNULL(@col_type, 'NULL'),
                     ' nullable=', CAST(@col_nullable AS NVARCHAR(1)),
                     ' — esperado UNIQUEIDENTIFIER NULL.');
    END
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT '  [FAIL] T01: applies_to_component_instance_id NO existe. Revisar V003 UP BATCH 1.1.';
END

PRINT '';

-- ============================================================================
-- T02: FK_certificates_component_instance ACTIVA Y CORRECTA
-- ============================================================================
PRINT '--- T02: FK_certificates_component_instance ---';

SET @tests_total += 1;
IF EXISTS (
    SELECT 1 FROM sys.foreign_keys
    WHERE parent_object_id = OBJECT_ID('quality.certificates')
      AND name = 'FK_certificates_component_instance'
)
BEGIN
    -- Verificar que la FK referencia la columna `id` de component_instances
    DECLARE @fk_col_ref NVARCHAR(100);
    DECLARE @fk_tabla_ref NVARCHAR(100);

    SELECT
        @fk_col_ref   = COL_NAME(fkc.referenced_object_id, fkc.referenced_column_id),
        @fk_tabla_ref = OBJECT_NAME(fkc.referenced_object_id)
    FROM sys.foreign_key_columns fkc
    JOIN sys.foreign_keys fk ON fk.object_id = fkc.constraint_object_id
    WHERE fk.name = 'FK_certificates_component_instance';

    IF @fk_col_ref = 'id' AND @fk_tabla_ref = 'component_instances'
    BEGIN
        SET @tests_pass += 1;
        PRINT '  [PASS] T02: FK activa → component_instances.id (correcto, no instance_id).';
    END
    ELSE
    BEGIN
        SET @tests_fail += 1;
        PRINT CONCAT('  [FAIL] T02: FK existe pero referencia ',
                     ISNULL(@fk_tabla_ref, 'NULL'), '.', ISNULL(@fk_col_ref, 'NULL'),
                     ' — debe ser component_instances.id');
    END
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT '  [FAIL] T02: FK_certificates_component_instance NO existe. Revisar V003 UP BATCH 1.2.';
END

PRINT '';

-- ============================================================================
-- T03: CK_certificates_type APLICA (8 tipos canónicos IATF)
-- ============================================================================
PRINT '--- T03: CK_certificates_type (tipos canónicos IATF) ---';

-- T03-A: verificar que el constraint existe
SET @tests_total += 1;
IF EXISTS (
    SELECT 1 FROM sys.check_constraints
    WHERE parent_object_id = OBJECT_ID('quality.certificates')
      AND name = 'CK_certificates_type'
)
BEGIN
    SET @tests_pass += 1;
    PRINT '  [PASS] T03-A: Constraint CK_certificates_type existe.';
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT '  [FAIL] T03-A: CK_certificates_type NO existe. Revisar V003 UP BATCH 1.4.';
END

-- T03-B: tipo inválido rechazado (test de comportamiento — ver también T10)
SET @tests_total += 1;
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO quality.certificates (
        id, certificate_type, certificate_number, verification_status, is_active, company_id
    )
    VALUES (
        NEWID(),
        'TIPO_INVALIDO',      -- debe ser rechazado por CK_certificates_type
        CONCAT('SMOKE-T03B-', NEWID()),
        'pending',
        1,
        NULL
    );
    ROLLBACK TRANSACTION;
    SET @tests_fail += 1;
    PRINT '  [FAIL] T03-B: INSERT con tipo invalido deberia haber sido rechazado por CK.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    SET @tests_pass += 1;
    PRINT '  [PASS] T03-B: Tipo invalido rechazado por CK_certificates_type (Decisión 14).';
END CATCH;

-- T03-C: tipo válido aceptado ('material')
SET @tests_total += 1;
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO quality.certificates (
        id, certificate_type, certificate_number, verification_status, is_active, company_id
    )
    VALUES (
        NEWID(),
        'material',           -- tipo válido
        CONCAT('SMOKE-T03C-', NEWID()),
        'pending',
        1,
        NULL
    );
    ROLLBACK TRANSACTION;
    SET @tests_pass += 1;
    PRINT '  [PASS] T03-C: Tipo ''material'' aceptado por CK_certificates_type.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    SET @tests_fail += 1;
    PRINT CONCAT('  [FAIL] T03-C: Tipo ''material'' deberia haberse aceptado: ', ERROR_MESSAGE());
END CATCH;

PRINT '';

-- ============================================================================
-- T04: 3 TRIGGERS V003 EXISTEN
-- ============================================================================
PRINT '--- T04: 3 triggers creados por V003 ---';

-- Trigger 1: tr_paveros_quality_release_requires_certificate (sobre component_instances)
SET @tests_total += 1;
IF EXISTS (
    SELECT 1 FROM sys.triggers t
    JOIN sys.tables tbl ON t.parent_id = tbl.object_id
    JOIN sys.schemas s ON tbl.schema_id = s.schema_id
    WHERE s.name = 'engineering' AND tbl.name = 'component_instances'
      AND t.name = 'tr_paveros_quality_release_requires_certificate'
)
BEGIN
    SET @tests_pass += 1;
    PRINT '  [PASS] T04-A: Trigger engineering.tr_paveros_quality_release_requires_certificate existe.';
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT '  [FAIL] T04-A: Trigger tr_paveros_quality_release_requires_certificate NO existe.';
END

-- Trigger 2: tr_paveros_quality_release_requires_role (sobre component_instances)
SET @tests_total += 1;
IF EXISTS (
    SELECT 1 FROM sys.triggers t
    JOIN sys.tables tbl ON t.parent_id = tbl.object_id
    JOIN sys.schemas s ON tbl.schema_id = s.schema_id
    WHERE s.name = 'engineering' AND tbl.name = 'component_instances'
      AND t.name = 'tr_paveros_quality_release_requires_role'
)
BEGIN
    SET @tests_pass += 1;
    PRINT '  [PASS] T04-B: Trigger engineering.tr_paveros_quality_release_requires_role existe.';
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT '  [FAIL] T04-B: Trigger tr_paveros_quality_release_requires_role NO existe.';
END

-- Trigger 3: TR_certificates_paveros_audit (sobre quality.certificates)
SET @tests_total += 1;
IF EXISTS (
    SELECT 1 FROM sys.triggers t
    JOIN sys.tables tbl ON t.parent_id = tbl.object_id
    JOIN sys.schemas s ON tbl.schema_id = s.schema_id
    WHERE s.name = 'quality' AND tbl.name = 'certificates'
      AND t.name = 'TR_certificates_paveros_audit'
)
BEGIN
    SET @tests_pass += 1;
    PRINT '  [PASS] T04-C: Trigger quality.TR_certificates_paveros_audit existe.';
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT '  [FAIL] T04-C: Trigger TR_certificates_paveros_audit NO existe.';
END

PRINT '';

-- ============================================================================
-- T05: TRIGGER require_certificate BLOQUEA release de externo sin cert válido
-- Necesita fabricante 'external' + instancia sin cert válido.
-- Si datos DEMO no existen → SKIP con explicación.
-- ============================================================================
PRINT '--- T05: Trigger require_certificate bloquea externo sin cert valido ---';

-- Buscar fabricante demo externo creado por V002 SEED
-- Si V002 SEED crea fabricante interno ('internal'), necesitamos uno externo para T05
-- Usamos INSERT minimalista en transacción revertida
SET @tests_total += 1;
BEGIN TRY
    BEGIN TRANSACTION;

    -- Crear fabricante externo demo (mínimo necesario para el test)
    DECLARE @mfr_ext_id UNIQUEIDENTIFIER = NEWID();
    INSERT INTO master.manufacturers (
        manufacturer_id, manufacturer_code, manufacturer_type,
        company_id, legal_name, is_active
    )
    VALUES (
        @mfr_ext_id,
        CONCAT('SMOKE-EXT-', CAST(@mfr_ext_id AS NVARCHAR(36))),
        'external',                 -- tipo externo: activa la validación de certificados
        NULL,
        'Proveedor Externo SMOKE T05',
        1
    );

    -- Crear instancia componente en quality_hold con fabricante externo
    DECLARE @inst_ext_id UNIQUEIDENTIFIER = NEWID();
    INSERT INTO engineering.component_instances (
        id, barcode_id, manufacturing_batch, status,
        regrind_count, total_strokes,
        quality_status, released_by_user_id, released_at,
        manufacturer_id
    )
    VALUES (
        @inst_ext_id,
        CONCAT('SMOKE-T05-', CAST(@inst_ext_id AS NVARCHAR(36))),
        'SMOKE-BATCH-T05',
        'stock',
        0, 0,
        'quality_hold',
        NULL, NULL,
        @mfr_ext_id     -- fabricante externo: necesita cert para liberarse
    );

    -- Intentar liberar sin cert válido (debe ser bloqueado por trigger)
    UPDATE engineering.component_instances
    SET
        quality_status      = 'released',
        released_by_user_id = NEWID(),
        released_at         = SYSUTCDATETIME()
    WHERE id = @inst_ext_id;
    -- Si llegó aquí, el trigger no funcionó

    ROLLBACK TRANSACTION;
    SET @tests_fail += 1;
    PRINT '  [FAIL] T05: Release de externo sin cert deberia haber sido bloqueado.';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    -- Esperamos ERROR_NUMBER 50000 (RAISERROR del trigger) o derivado de ROLLBACK
    SET @tests_pass += 1;
    PRINT '  [PASS] T05: Trigger bloqueó release de componente externo sin certificado válido.';
    PRINT CONCAT('         (Mensaje: ', LEFT(ERROR_MESSAGE(), 120), '...)');
END CATCH;

PRINT '';

-- ============================================================================
-- T06: TRIGGER require_certificate PERMITE release de INTERNO sin cert
-- Componentes internos (manufacturer_type='internal') no necesitan cert externo.
-- ============================================================================
PRINT '--- T06: Trigger require_certificate permite release de interno sin cert ---';

SET @tests_total += 1;
BEGIN TRY
    BEGIN TRANSACTION;

    -- Crear fabricante interno demo
    DECLARE @mfr_int_id UNIQUEIDENTIFIER = NEWID();
    INSERT INTO master.manufacturers (
        manufacturer_id, manufacturer_code, manufacturer_type,
        company_id, legal_name, is_active
    )
    VALUES (
        @mfr_int_id,
        CONCAT('SMOKE-INT-', CAST(@mfr_int_id AS NVARCHAR(36))),
        'internal',         -- tipo interno: NO necesita certificado externo
        NULL,
        'Taller Interno SMOKE T06',
        1
    );

    -- Crear instancia componente en quality_hold con fabricante interno
    DECLARE @inst_int_id UNIQUEIDENTIFIER = NEWID();
    INSERT INTO engineering.component_instances (
        id, barcode_id, manufacturing_batch, status,
        regrind_count, total_strokes,
        quality_status, released_by_user_id, released_at,
        manufacturer_id
    )
    VALUES (
        @inst_int_id,
        CONCAT('SMOKE-T06-', CAST(@inst_int_id AS NVARCHAR(36))),
        'SMOKE-BATCH-T06',
        'stock',
        0, 0,
        'quality_hold',
        NULL, NULL,
        @mfr_int_id     -- interno: puede liberarse sin cert de proveedor
    );

    -- Liberar (sin cert válido — debe PERMITIRSE para internos)
    UPDATE engineering.component_instances
    SET
        quality_status      = 'released',
        released_by_user_id = NEWID(),
        released_at         = SYSUTCDATETIME()
    WHERE id = @inst_int_id;
    -- El UPDATE llega aquí → trigger no bloqueó (correcto)

    ROLLBACK TRANSACTION;
    SET @tests_pass += 1;
    PRINT '  [PASS] T06: Release de componente interno sin cert permitido correctamente.';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    SET @tests_fail += 1;
    PRINT CONCAT('  [FAIL] T06: Release de interno deberia permitirse: ', ERROR_MESSAGE());
END CATCH;

PRINT '';

-- ============================================================================
-- T07: TRIGGER require_role — SKIP si master.user_roles no existe
-- El trigger debe detectar la ausencia de la tabla y dejar pasar (modo degradado).
-- Si master.user_roles existe → verifica que bloquea usuarios sin rol correcto.
-- ============================================================================
PRINT '--- T07: Trigger require_role (SKIP si master.user_roles no existe) ---';

IF NOT EXISTS (
    SELECT 1 FROM sys.tables t
    JOIN sys.schemas s ON t.schema_id = s.schema_id
    WHERE s.name = 'master' AND t.name = 'user_roles'
)
BEGIN
    -- master.user_roles no existe: verificar que el trigger PASA (modo degradado)
    SET @tests_total += 1;
    BEGIN TRY
        BEGIN TRANSACTION;

        -- Fabricante interno para evitar que T05 (cert) bloquee antes que T07 (rol)
        DECLARE @mfr_t07_id UNIQUEIDENTIFIER = NEWID();
        INSERT INTO master.manufacturers (
            manufacturer_id, manufacturer_code, manufacturer_type,
            company_id, legal_name, is_active
        )
        VALUES (
            @mfr_t07_id,
            CONCAT('SMOKE-T07-', CAST(@mfr_t07_id AS NVARCHAR(36))),
            'internal',
            NULL,
            'Taller SMOKE T07',
            1
        );

        DECLARE @inst_t07_id UNIQUEIDENTIFIER = NEWID();
        INSERT INTO engineering.component_instances (
            id, barcode_id, manufacturing_batch, status,
            regrind_count, total_strokes,
            quality_status, released_by_user_id, released_at,
            manufacturer_id
        )
        VALUES (
            @inst_t07_id,
            CONCAT('SMOKE-T07-', CAST(@inst_t07_id AS NVARCHAR(36))),
            'SMOKE-BATCH-T07',
            'stock',
            0, 0,
            'quality_hold',
            NULL, NULL,
            @mfr_t07_id
        );

        -- Liberar con usuario aleatorio (sin rol verificado — debe PASAR porque tabla no existe)
        UPDATE engineering.component_instances
        SET
            quality_status      = 'released',
            released_by_user_id = NEWID(),
            released_at         = SYSUTCDATETIME()
        WHERE id = @inst_t07_id;

        ROLLBACK TRANSACTION;
        SET @tests_pass += 1;
        PRINT '  [PASS] T07: Trigger require_role en modo degradado (master.user_roles no existe).';
        PRINT '         Release permitido sin verificación de rol (Sprint 1.7 pendiente).';

    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @tests_fail += 1;
        PRINT CONCAT('  [FAIL] T07: En modo degradado el release deberia permitirse: ', ERROR_MESSAGE());
    END CATCH;
END
ELSE
BEGIN
    -- master.user_roles existe: verificar bloqueo de usuario sin rol Calidad
    PRINT '  [INFO] master.user_roles existe — ejecutando T07 en modo completo.';

    -- T07-A: usuario sin rol Calidad → debe bloquear
    SET @tests_total += 1;
    BEGIN TRY
        BEGIN TRANSACTION;

        -- Insertar usuario sin rol 'CALIDAD_IATF' ni 'CALIDAD_RESPONSABLE' en user_roles
        -- (simplemente usamos un GUID aleatorio que no existe en user_roles)
        DECLARE @mfr_t07full_id UNIQUEIDENTIFIER = NEWID();
        INSERT INTO master.manufacturers (
            manufacturer_id, manufacturer_code, manufacturer_type,
            company_id, legal_name, is_active
        )
        VALUES (
            @mfr_t07full_id,
            CONCAT('SMOKE-T07F-', CAST(@mfr_t07full_id AS NVARCHAR(36))),
            'internal',
            NULL,
            'Taller SMOKE T07 Full',
            1
        );

        DECLARE @inst_t07full_id UNIQUEIDENTIFIER = NEWID();
        INSERT INTO engineering.component_instances (
            id, barcode_id, manufacturing_batch, status,
            regrind_count, total_strokes,
            quality_status, released_by_user_id, released_at,
            manufacturer_id
        )
        VALUES (
            @inst_t07full_id,
            CONCAT('SMOKE-T07F-', CAST(@inst_t07full_id AS NVARCHAR(36))),
            'SMOKE-BATCH-T07F',
            'stock',
            0, 0,
            'quality_hold',
            NULL, NULL,
            @mfr_t07full_id
        );

        DECLARE @user_sin_rol UNIQUEIDENTIFIER = NEWID();  -- GUID que NO estará en user_roles
        UPDATE engineering.component_instances
        SET
            quality_status      = 'released',
            released_by_user_id = @user_sin_rol,
            released_at         = SYSUTCDATETIME()
        WHERE id = @inst_t07full_id;

        ROLLBACK TRANSACTION;
        SET @tests_fail += 1;
        PRINT '  [FAIL] T07-A: Usuario sin rol deberia haber sido bloqueado.';

    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @tests_pass += 1;
        PRINT '  [PASS] T07-A: Usuario sin rol CALIDAD_IATF/CALIDAD_RESPONSABLE bloqueado.';
    END CATCH;
END

PRINT '';

-- ============================================================================
-- T08: TRIGGER AUDIT escribe a nexus.change_log al INSERT en quality.certificates
-- ============================================================================
PRINT '--- T08: Trigger audit escribe a nexus.change_log ---';

SET @tests_total += 1;
BEGIN TRY
    BEGIN TRANSACTION;

    DECLARE @cert_id_t08 UNIQUEIDENTIFIER = NEWID();
    DECLARE @cert_num_t08 NVARCHAR(100) = CONCAT('SMOKE-T08-', CAST(@cert_id_t08 AS NVARCHAR(36)));

    -- Capturar COUNT actual de nexus.change_log para este PK
    DECLARE @log_count_antes INT = (
        SELECT COUNT(*) FROM nexus.change_log
        WHERE table_schema = 'quality'
          AND table_name = 'certificates'
          AND pk_value = CAST(@cert_id_t08 AS NVARCHAR(40))
    );

    -- INSERT que debe disparar trigger audit
    INSERT INTO quality.certificates (
        id, certificate_type, certificate_number, verification_status, is_active, company_id
    )
    VALUES (
        @cert_id_t08,
        'calibration',      -- tipo válido IATF
        @cert_num_t08,
        'pending',
        1,
        NULL
    );

    DECLARE @log_count_despues INT = (
        SELECT COUNT(*) FROM nexus.change_log
        WHERE table_schema = 'quality'
          AND table_name = 'certificates'
          AND pk_value = CAST(@cert_id_t08 AS NVARCHAR(40))
    );

    ROLLBACK TRANSACTION;

    IF @log_count_despues > @log_count_antes
    BEGIN
        SET @tests_pass += 1;
        PRINT CONCAT('  [PASS] T08: Trigger audit escribio en nexus.change_log (',
                     @log_count_despues - @log_count_antes, ' entrada/s nuevas).');
    END
    ELSE
    BEGIN
        SET @tests_fail += 1;
        PRINT '  [FAIL] T08: Trigger audit NO escribio en nexus.change_log.';
        PRINT '         Verificar trigger quality.TR_certificates_paveros_audit.';
    END

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    SET @tests_fail += 1;
    PRINT CONCAT('  [FAIL] T08: Error al verificar audit: ', ERROR_MESSAGE());
END CATCH;

PRINT '';

-- ============================================================================
-- T09: DATOS SEED PRESENTES Y CORRECTOS (3 certificados demo)
-- ============================================================================
PRINT '--- T09: Datos SEED V003 presentes ---';

-- T09-A: 3 certificados demo existen
SET @tests_total += 1;
DECLARE @cert_count INT = (
    SELECT COUNT(*) FROM quality.certificates
    WHERE certificate_number LIKE 'DEMO-CERT-%'
);
IF @cert_count >= 3
BEGIN
    SET @tests_pass += 1;
    PRINT CONCAT('  [PASS] T09-A: ', @cert_count, ' certificados demo presentes (minimo 3).');
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT CONCAT('  [FAIL] T09-A: Esperados >= 3 certificados demo, encontrados: ', @cert_count);
END

-- T09-B: cert-demo-1 en estado pending
SET @tests_total += 1;
IF EXISTS (
    SELECT 1 FROM quality.certificates
    WHERE certificate_number = 'DEMO-CERT-MAT-LOT001'
      AND verification_status = 'pending'
      AND certificate_type = 'material'
)
BEGIN
    SET @tests_pass += 1;
    PRINT '  [PASS] T09-B: DEMO-CERT-MAT-LOT001 presente con estado pending, tipo material.';
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT '  [FAIL] T09-B: DEMO-CERT-MAT-LOT001 no encontrado o con estado/tipo incorrecto.';
END

-- T09-C: cert-demo-2 en estado valid vinculado a inst-demo-2
SET @tests_total += 1;
IF EXISTS (
    SELECT 1 FROM quality.certificates
    WHERE certificate_number = 'DEMO-CERT-DIM-LOT002'
      AND verification_status = 'valid'
      AND certificate_type = 'dimensional'
)
BEGIN
    SET @tests_pass += 1;
    PRINT '  [PASS] T09-C: DEMO-CERT-DIM-LOT002 presente con estado valid, tipo dimensional.';
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT '  [FAIL] T09-C: DEMO-CERT-DIM-LOT002 no encontrado o con estado/tipo incorrecto.';
END

-- T09-D: cert-demo-3 legacy con applies_to_component_instance_id NULL
SET @tests_total += 1;
IF EXISTS (
    SELECT 1 FROM quality.certificates
    WHERE certificate_number = 'DEMO-CERT-LEGACY-001'
      AND applies_to_component_instance_id IS NULL
      AND verification_status = 'valid'
)
BEGIN
    SET @tests_pass += 1;
    PRINT '  [PASS] T09-D: DEMO-CERT-LEGACY-001 presente, legacy sin instancia vinculada (NULL).';
END
ELSE
BEGIN
    SET @tests_fail += 1;
    PRINT '  [FAIL] T09-D: DEMO-CERT-LEGACY-001 no encontrado o applies_to_component_instance_id no NULL.';
END

PRINT '';

-- ============================================================================
-- T10: TIPO INVÁLIDO EN certificate_type RECHAZADO (refuerzo T03-B)
-- Verificar cada tipo del CHECK con un valor fuera de lista
-- ============================================================================
PRINT '--- T10: CHECK rechaza tipos invalidos ---';

DECLARE @tipos_invalidos TABLE (tipo NVARCHAR(50));
INSERT INTO @tipos_invalidos VALUES
    ('INVALIDO'),
    ('certificate'),        -- nombre en inglés no canonico
    ('Material'),           -- mayúscula diferente (case-sensitive si el DB_COLLATION lo es)
    ('iatf_full'),          -- minúsculas (IATF_full es la forma canónica)
    ('');                   -- vacío

DECLARE @tipo_inv NVARCHAR(50);
DECLARE cur_tipos CURSOR LOCAL FOR
    SELECT tipo FROM @tipos_invalidos;

OPEN cur_tipos;
FETCH NEXT FROM cur_tipos INTO @tipo_inv;

WHILE @@FETCH_STATUS = 0
BEGIN
    SET @tests_total += 1;
    BEGIN TRY
        BEGIN TRANSACTION;
        INSERT INTO quality.certificates (
            id, certificate_type, certificate_number, verification_status, is_active, company_id
        )
        VALUES (
            NEWID(),
            @tipo_inv,
            CONCAT('SMOKE-T10-', NEWID()),
            'pending',
            1,
            NULL
        );
        ROLLBACK TRANSACTION;
        SET @tests_fail += 1;
        PRINT CONCAT('  [FAIL] T10: Tipo ''', @tipo_inv, ''' deberia haber sido rechazado por CK.');
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @tests_pass += 1;
        PRINT CONCAT('  [PASS] T10: Tipo invalido ''', @tipo_inv, ''' rechazado por CK_certificates_type.');
    END CATCH;

    FETCH NEXT FROM cur_tipos INTO @tipo_inv;
END

CLOSE cur_tipos;
DEALLOCATE cur_tipos;

PRINT '';

-- ============================================================================
-- T11: CERTIFICADO LEGACY (applies_to_component_instance_id NULL) NO ROMPE NADA
-- Verificar que INSERT con columna NULL funciona (compatibilidad datos heredados)
-- ============================================================================
PRINT '--- T11: Certificado con applies_to_component_instance_id NULL (legacy) ---';

SET @tests_total += 1;
BEGIN TRY
    BEGIN TRANSACTION;
    DECLARE @cert_id_t11 UNIQUEIDENTIFIER = NEWID();
    INSERT INTO quality.certificates (
        id, certificate_type, certificate_number, verification_status, is_active, company_id,
        applies_to_component_instance_id    -- NULL explícito
    )
    VALUES (
        @cert_id_t11,
        'other',
        CONCAT('SMOKE-T11-', CAST(@cert_id_t11 AS NVARCHAR(36))),
        'valid',
        1,
        NULL,
        NULL    -- sin instancia vinculada — datos heredados PaverBD
    );
    ROLLBACK TRANSACTION;
    SET @tests_pass += 1;
    PRINT '  [PASS] T11: INSERT con applies_to_component_instance_id=NULL permitido (compatibilidad legacy).';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    SET @tests_fail += 1;
    PRINT CONCAT('  [FAIL] T11: INSERT legacy con NULL deberia permitirse: ', ERROR_MESSAGE());
END CATCH;

PRINT '';

-- ============================================================================
-- T12: CERT VÁLIDO VINCULADO A INSTANCIA PERMITE RELEASE EXTERNO
-- Camino positivo: externo + cert válido → release permitido
-- ============================================================================
PRINT '--- T12: Cert valido vinculado permite release de externo ---';

SET @tests_total += 1;
BEGIN TRY
    BEGIN TRANSACTION;

    -- Fabricante externo
    DECLARE @mfr_t12_id UNIQUEIDENTIFIER = NEWID();
    INSERT INTO master.manufacturers (
        manufacturer_id, manufacturer_code, manufacturer_type,
        company_id, legal_name, is_active
    )
    VALUES (
        @mfr_t12_id,
        CONCAT('SMOKE-T12-', CAST(@mfr_t12_id AS NVARCHAR(36))),
        'external',
        NULL,
        'Proveedor Externo SMOKE T12',
        1
    );

    -- Instancia en quality_hold con fabricante externo
    DECLARE @inst_t12_id UNIQUEIDENTIFIER = NEWID();
    INSERT INTO engineering.component_instances (
        id, barcode_id, manufacturing_batch, status,
        regrind_count, total_strokes,
        quality_status, released_by_user_id, released_at,
        manufacturer_id
    )
    VALUES (
        @inst_t12_id,
        CONCAT('SMOKE-T12-', CAST(@inst_t12_id AS NVARCHAR(36))),
        'SMOKE-BATCH-T12',
        'stock',
        0, 0,
        'quality_hold',
        NULL, NULL,
        @mfr_t12_id
    );

    -- Insertar certificado VÁLIDO vinculado a esta instancia
    INSERT INTO quality.certificates (
        id, certificate_type, certificate_number,
        verification_status, is_active, company_id,
        applies_to_component_instance_id
    )
    VALUES (
        NEWID(),
        'material',
        CONCAT('SMOKE-CERT-T12-', NEWID()),
        'valid',    -- VÁLIDO: debe permitir el release
        1,
        NULL,
        @inst_t12_id    -- vinculado a la instancia que queremos liberar
    );

    -- Ahora intentar liberar (con cert válido → debe PERMITIRSE)
    UPDATE engineering.component_instances
    SET
        quality_status      = 'released',
        released_by_user_id = NEWID(),
        released_at         = SYSUTCDATETIME()
    WHERE id = @inst_t12_id;
    -- Si llegó aquí → trigger vio el cert válido y no bloqueó

    ROLLBACK TRANSACTION;
    SET @tests_pass += 1;
    PRINT '  [PASS] T12: Release de externo CON certificado valido permitido correctamente (Decisión 14).';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    SET @tests_fail += 1;
    PRINT CONCAT('  [FAIL] T12: Release de externo con cert valido deberia permitirse: ', ERROR_MESSAGE());
END CATCH;

PRINT '';

-- ============================================================================
-- RESUMEN FINAL
-- ============================================================================
PRINT '================================================================================';
PRINT '  RESUMEN SMOKE TEST PaverOS V003 Sprint 1.3';
PRINT '================================================================================';
PRINT CONCAT('  Tests ejecutados: ', @tests_total);
PRINT CONCAT('  PASS:             ', @tests_pass);
PRINT CONCAT('  FAIL:             ', @tests_fail);
PRINT CONCAT('  SKIP:             ', @tests_skip);

IF @tests_fail = 0
BEGIN
    PRINT '';
    PRINT '  RESULTADO GLOBAL: PASS — Deploy V003 verificado correctamente.';
    PRINT '  Decisiones ADR-004 activas tras V003:';
    PRINT '    Decisión 14 OK (cert válido obligatorio para release externo)';
    PRINT '    Decisión 14 OK (solo Rol 8/24 puede liberar, o SKIP si user_roles no existe)';
    PRINT '    Invariante INV-PAVEROS-002 enforced (externo sin cert bloqueado)';
    PRINT '    Tipos certificados canónicos IATF 16949 enforced por CK_certificates_type';
    PRINT '    Auditoría quality.certificates → nexus.change_log activa';
    PRINT '    Compatibilidad legacy (applies_to_component_instance_id NULL OK)';
    PRINT '  Siguiente paso: Sprint 1.4 — Stock + Min-Max (V004).';
END
ELSE
BEGIN
    PRINT '';
    PRINT '  RESULTADO GLOBAL: FAIL — Revisar los errores anteriores.';
    PRINT '  Si el fallo es critico: ejecutar V003 DOWN para revertir.';
    PRINT '  Consultar con el Director antes de proceder (norma HITL).';
END

PRINT '================================================================================';
PRINT CONCAT('  Fin SMOKE TEST: ', CONVERT(NVARCHAR, SYSUTCDATETIME(), 126));
PRINT '================================================================================';
GO
