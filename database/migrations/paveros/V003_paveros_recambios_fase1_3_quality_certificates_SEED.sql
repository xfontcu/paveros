/*
================================================================================
  PaverOS — Migración V003 (Sprint 1.3) — SEED (Datos demo / staging)
================================================================================
  Número:      V003 SEED
  Nombre:      paveros_recambios_fase1_3_quality_certificates_SEED
  Fecha:       2026-05-17
  Autores:     Opus (definición datos demo) + Sonnet (implementación SQL)
  ADR:         ADR-004-paveros-recambios-fundacional
  Prerequisito: V001 UP + V001 SEED + V002 UP + V002 SEED + V003 UP ejecutados

  Propósito:
    Datos mínimos para verificar el flujo de certificación en STAGING:
      1. Un certificado demo vinculado a inst-demo-1 (quality_hold)
         → cert en estado 'pending' → instancia NO puede liberarse aún
      2. Un certificado demo vinculado a inst-demo-2 (released)
         → cert en estado 'valid' → fue el que permitió la liberación
      3. Un certificado demo SIN instancia vinculada (datos heredados PaverBD)
         → Para testear que certificados legacy no rompen nada

  PK real quality.certificates: columna `id` (UNIQUEIDENTIFIER)
  PK real component_instances: columna `id` (UNIQUEIDENTIFIER)
  Columna reutilizada para hash: file_hash (YA EXISTE — NO añadir file_sha256)
  Referencia proveedor: supplier_id → master.suppliers.id (PK real NO supplier_id)

  NORMAS:
    - IDEMPOTENTE: INSERT WHERE NOT EXISTS (detectado por certificate_number único)
    - Solo datos de DEMO (certificate_number con prefijo 'DEMO-')
    - No modifica datos de producción
    - Todos los INSERTs minimalistas (solo campos obligatorios + campos PaverOS V003)
    - manufacturer_id en component_instances puede ser NULL (backfill posterior)
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

BEGIN TRY
    BEGIN TRANSACTION;

    PRINT '=== PaverOS V003 SEED — Inicio carga datos demo certificados ===';

    -- =========================================================================
    -- SECCIÓN A: Obtener IDs de instancias demo existentes (creadas por V002 SEED)
    -- Si no existen (STAGING sin V002 SEED) → las variables quedan NULL
    -- y los certificados se insertan igualmente sin applies_to_component_instance_id
    -- =========================================================================
    PRINT '[SEED V003] Buscando instancias demo V002 SEED...';

    DECLARE @inst_demo1_id UNIQUEIDENTIFIER;
    DECLARE @inst_demo2_id UNIQUEIDENTIFIER;

    SELECT @inst_demo1_id = id
    FROM engineering.component_instances
    WHERE barcode_id = 'DEMO-P010-0042-01-LOT001';

    SELECT @inst_demo2_id = id
    FROM engineering.component_instances
    WHERE barcode_id = 'DEMO-P010-0042-01-LOT002';

    IF @inst_demo1_id IS NOT NULL
        PRINT '[SEED V003] inst-demo-1 (LOT001) encontrada.';
    ELSE
        PRINT '[SEED V003] AVISO: inst-demo-1 no encontrada — cert-demo-1 sin instancia vinculada.';

    IF @inst_demo2_id IS NOT NULL
        PRINT '[SEED V003] inst-demo-2 (LOT002) encontrada.';
    ELSE
        PRINT '[SEED V003] AVISO: inst-demo-2 no encontrada — cert-demo-2 sin instancia vinculada.';

    -- =========================================================================
    -- SECCIÓN B: Certificado demo 1
    -- Vinculado a inst-demo-1 (quality_hold, punzón nuevo sin liberar)
    -- Estado: 'pending' → el componente NO puede liberarse aún
    -- Tipo: 'material' (certificado de material del punzón)
    -- =========================================================================
    PRINT '[SEED V003] Creando certificado demo 1 (pending — bloquea release)...';

    IF NOT EXISTS (
        SELECT 1 FROM quality.certificates
        WHERE certificate_number = 'DEMO-CERT-MAT-LOT001'
    )
    BEGIN
        INSERT INTO quality.certificates (
            id,
            certificate_type,
            certificate_number,
            supplier_id,
            issue_date,
            expiry_date,
            file_path,
            file_hash,
            verification_status,
            is_active,
            company_id,
            applies_to_component_instance_id
        )
        VALUES (
            NEWID(),
            'material',                                         -- tipo canónico IATF
            'DEMO-CERT-MAT-LOT001',                             -- número certificado demo
            NULL,                                               -- sin proveedor vinculado (DEMO)
            CAST('2026-01-15' AS DATE),                         -- fecha emisión
            CAST('2027-01-15' AS DATE),                         -- caducidad 1 año
            N'\\servidor\certificados\DEMO\mat_LOT001.pdf',     -- ruta fichero
            N'demo-hash-sha256-pending-LOT001',                 -- file_hash (columna existente)
            'pending',                                          -- estado: pendiente verificación
            1,                                                  -- activo
            NULL,                                               -- company_id NULL (DEMO staging)
            @inst_demo1_id                                      -- vinculado a inst-demo-1 (puede ser NULL)
        );
        PRINT '[SEED V003] cert-demo-1 (DEMO-CERT-MAT-LOT001, pending) creado.';
    END
    ELSE
        PRINT '[SEED V003] cert-demo-1 ya existía — omitido.';

    -- =========================================================================
    -- SECCIÓN C: Certificado demo 2
    -- Vinculado a inst-demo-2 (released, punzón liberado en stock)
    -- Estado: 'valid' → fue el que permitió la liberación (Decisión 14)
    -- Tipo: 'dimensional' (certificado de inspección dimensional)
    -- =========================================================================
    PRINT '[SEED V003] Creando certificado demo 2 (valid — permite release)...';

    IF NOT EXISTS (
        SELECT 1 FROM quality.certificates
        WHERE certificate_number = 'DEMO-CERT-DIM-LOT002'
    )
    BEGIN
        INSERT INTO quality.certificates (
            id,
            certificate_type,
            certificate_number,
            supplier_id,
            issue_date,
            expiry_date,
            file_path,
            file_hash,
            verified_by,
            verified_at,
            verification_status,
            is_active,
            company_id,
            applies_to_component_instance_id
        )
        VALUES (
            NEWID(),
            'dimensional',                                      -- tipo canónico IATF
            'DEMO-CERT-DIM-LOT002',                             -- número certificado demo
            NULL,                                               -- sin proveedor vinculado (DEMO)
            CAST('2026-01-10' AS DATE),                         -- fecha emisión (antes del release)
            CAST('2027-01-10' AS DATE),                         -- caducidad
            N'\\servidor\certificados\DEMO\dim_LOT002.pdf',
            N'demo-hash-sha256-valid-LOT002',                   -- file_hash
            NEWID(),                                            -- verified_by: GUID usuario Calidad demo
            SYSUTCDATETIME(),                                   -- verified_at: ahora
            'valid',                                            -- estado: VÁLIDO (permitió release)
            1,
            NULL,
            @inst_demo2_id                                      -- vinculado a inst-demo-2 (puede ser NULL)
        );
        PRINT '[SEED V003] cert-demo-2 (DEMO-CERT-DIM-LOT002, valid) creado.';
    END
    ELSE
        PRINT '[SEED V003] cert-demo-2 ya existía — omitido.';

    -- =========================================================================
    -- SECCIÓN D: Certificado demo 3 (legacy PaverBD — sin instancia vinculada)
    -- Simula datos heredados de PaverBD antes de V003 (applies_to_component_instance_id NULL)
    -- Para verificar que la columna nueva nullable no rompe datos existentes
    -- Tipo: 'other' (certificado genérico heredado)
    -- =========================================================================
    PRINT '[SEED V003] Creando certificado demo 3 (legacy sin instancia vinculada)...';

    IF NOT EXISTS (
        SELECT 1 FROM quality.certificates
        WHERE certificate_number = 'DEMO-CERT-LEGACY-001'
    )
    BEGIN
        INSERT INTO quality.certificates (
            id,
            certificate_type,
            certificate_number,
            supplier_id,
            issue_date,
            expiry_date,
            file_path,
            file_hash,
            verification_status,
            is_active,
            company_id,
            applies_to_component_instance_id    -- NULL: dato heredado pre-V003
        )
        VALUES (
            NEWID(),
            'other',                                            -- tipo heredado genérico
            'DEMO-CERT-LEGACY-001',
            NULL,
            CAST('2025-06-01' AS DATE),
            CAST('2026-06-01' AS DATE),
            N'\\servidor\certificados\DEMO\legacy_001.pdf',
            N'demo-hash-sha256-legacy-001',
            'valid',                                            -- válido aunque sin instancia
            1,
            NULL,
            NULL                                                -- sin instancia vinculada (legacy)
        );
        PRINT '[SEED V003] cert-demo-3 (DEMO-CERT-LEGACY-001, legacy sin instancia) creado.';
    END
    ELSE
        PRINT '[SEED V003] cert-demo-3 ya existía — omitido.';

    COMMIT TRANSACTION;

    PRINT '=== PaverOS V003 SEED completado (COMMIT) ===';
    PRINT 'Datos demo cargados:';
    PRINT '  - quality.certificates: 3 certificados demo';
    PRINT '    * DEMO-CERT-MAT-LOT001:    type=material,    status=pending  (bloquea release inst-demo-1)';
    PRINT '    * DEMO-CERT-DIM-LOT002:    type=dimensional, status=valid    (permitió release inst-demo-2)';
    PRINT '    * DEMO-CERT-LEGACY-001:    type=other,       status=valid    (legacy, sin instancia)';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en PaverOS V003 SEED — Se hizo ROLLBACK ===';
    THROW;
END CATCH;
GO

-- Verificación visual post-seed
PRINT '';
PRINT '--- Verificación post-seed V003 ---';

SELECT
    c.certificate_number,
    c.certificate_type,
    c.verification_status,
    c.is_active,
    c.applies_to_component_instance_id,
    ISNULL(ci.barcode_id, '(sin instancia)') AS barcode_instancia
FROM quality.certificates c
LEFT JOIN engineering.component_instances ci
    ON ci.id = c.applies_to_component_instance_id
WHERE c.certificate_number LIKE 'DEMO-%'
ORDER BY c.certificate_number;
-- Esperado: 3 filas DEMO con tipos y estados correctos

GO
