-- =============================================================================
-- V607 — Adjuntos de componentes de troquel (plano / VISI / STEP)
-- =============================================================================
-- Director 2026-05-31: cada engineering.die_components debe poder tener
-- vinculados hasta 3 tipos de archivos técnicos:
--   · drawing  — Plano técnico (PDF típicamente, también DWG/DXF)
--   · visi     — Archivo propietario VISI 2025.2 (.wkf)
--   · step     — Archivo intercambio CAD ISO 10303 (.step / .stp)
--
-- COMPLIANCE:
--   · IATF 16949 §8.3.2  — Diseño y desarrollo de productos (registros)
--   · IATF 16949 §8.3.5.2 — Registros de salida del diseño
--   · ISO 9001 §7.5.3     — Control de la información documentada
--
-- SEGURIDAD / AUDITORÍA:
--   · SHA-256 CHAR(64) hex — hash inmutable del contenido del archivo
--   · Firma digital (uploaded_by → box00_adn.staff) — quién subió
--   · Soft delete (is_active BIT) — nunca DELETE físico
--   · Versionado explícito: version INT creciente + is_current BIT filtrado
--   · RLS company_id via fn_rls_company_and_demo (V554d)
--   · is_demo_data via DEFAULT fn_resolve_is_demo_from_session (V579)
--   · audit_ledger alimentado por trigger AFTER INSERT/UPDATE
--   · ADR-014 optimistic locking: row_version ROWVERSION (patrón V398b)
--
-- RESTRICCIONES EXTENSIÓN ARCHIVO (regla CHECK comentada):
--   · drawing → extensiones válidas: pdf, dwg, dxf
--     (PDF = formato más frecuente en oficina técnica; DWG/DXF = AutoCAD)
--   · visi    → extensión válida: wkf
--     (formato propietario VISI 2025.2 — único formato soportado)
--   · step    → extensiones válidas: step, stp
--     (ambas son equivalentes en ISO 10303; proveedores usan las dos)
--
-- UNICIDAD FILTRADA:
--   Máximo 1 fila con is_current=1 AND is_active=1 por (die_component_id,
--   attachment_type). Cuando se sube versión nueva, el anterior se actualiza
--   is_current=0 ANTES del INSERT del nuevo (protocolo backend).
--
-- SOLO ADITIVO:
--   · CREATE TABLE engineering.die_component_attachments
--   · 4 índices (PK incluida)
--   · UNIQUE INDEX filtrado UX_die_component_attachments_current
--   · Security Policy RLS (sp_rls_die_component_attachments)
--   · Trigger AFTER INSERT/UPDATE para audit_ledger
--   · 3 business_invariants nuevos
--   · Entrada migration_history
--
-- CERO DROP. Idempotente completo.
-- =============================================================================

SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
SET XACT_ABORT ON;
USE PaverBD;
GO

PRINT '════ V607 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- =============================================================================
-- F1. Tabla principal engineering.die_component_attachments
-- =============================================================================
IF OBJECT_ID('engineering.die_component_attachments') IS NULL
BEGIN
    CREATE TABLE engineering.die_component_attachments (
        -- ── Identidad ──────────────────────────────────────────────────────────
        id                  UNIQUEIDENTIFIER NOT NULL
                                CONSTRAINT DF_dca_id DEFAULT NEWSEQUENTIALID(),
        -- NEWSEQUENTIALID() genera GUIDs secuenciales, más eficientes en el
        -- índice clustered que NEWID() aleatorio (ADR-008 §perf).

        -- ── Multi-tenant ───────────────────────────────────────────────────────
        company_id          UNIQUEIDENTIFIER NOT NULL,
        -- FK → box00_adn.companies(id). RLS filtrará por SESSION_CONTEXT.

        -- ── Vínculo al componente ──────────────────────────────────────────────
        die_component_id    UNIQUEIDENTIFIER NOT NULL,
        -- FK → engineering.die_components(id). Obligatorio, no nullable.

        -- ── Tipo de adjunto ────────────────────────────────────────────────────
        attachment_type     VARCHAR(20)      NOT NULL,
        -- CHECK: solo 'drawing', 'visi', 'step' (ver CK_dca_type).

        -- ── Metadatos del archivo ──────────────────────────────────────────────
        file_name           NVARCHAR(255)    NOT NULL,
        -- Nombre original del archivo tal como lo subió el usuario.

        file_ext            VARCHAR(10)      NOT NULL,
        -- Extensión normalizada en minúsculas sin punto (pdf, dwg, dxf, wkf, step, stp).
        -- REGLA: debe ser coherente con attachment_type (ver CK_dca_ext_type).

        file_size_bytes     BIGINT           NOT NULL,
        -- Tamaño en bytes del archivo. Obligatorio para auditoría IATF.

        -- ── Integridad criptográfica ───────────────────────────────────────────
        sha256_hash         CHAR(64)         NOT NULL,
        -- SHA-256 del contenido del archivo, expresado en hexadecimal (64 chars).
        -- Ejemplo: 'a7f3d2...c9b1' (64 dígitos 0-9 a-f en minúsculas).
        -- CHAR(64) fixed-length: SHA-256 siempre produce 256 bits = 32 bytes
        -- = exactamente 64 caracteres hex. Nunca puede ser más corto ni más largo.
        -- CK_dca_sha256_hex garantiza formato mediante LIKE pattern.

        mime_type           VARCHAR(100)     NOT NULL,
        -- RFC 2045 MIME type. Ejemplos: 'application/pdf',
        -- 'application/octet-stream' (wkf), 'model/step' (step/stp).

        -- ── Almacenamiento ─────────────────────────────────────────────────────
        storage_path        NVARCHAR(500)    NOT NULL,
        -- Ruta relativa desde la raíz F:/PaverOS/storage/components/.
        -- Formato sugerido: {company_id}/{die_component_id}/{attachment_type}/v{version}/{file_name}
        -- El backend gestiona la ruta física; BD solo la referencia relativa.

        -- ── Versionado ────────────────────────────────────────────────────────
        version             INT              NOT NULL DEFAULT 1,
        -- Número de versión del adjunto para este (component, type).
        -- El backend incrementa antes del INSERT: MAX(version)+1 por (component_id, type).

        is_current          BIT              NOT NULL DEFAULT 1,
        -- Solo UNA fila puede tener is_current=1 AND is_active=1
        -- por (die_component_id, attachment_type). Garantizado por
        -- UX_die_component_attachments_current (unique index filtrado).
        -- Cuando se sube nueva versión: UPDATE SET is_current=0 al anterior
        -- ANTES del INSERT del nuevo.

        -- ── Firma digital ──────────────────────────────────────────────────────
        uploaded_by         UNIQUEIDENTIFIER NOT NULL,
        -- FK → box00_adn.staff(id). Quién subió el archivo.
        -- Obligatorio para trazabilidad IATF §8.3.5.2.

        uploaded_at         DATETIME2(3)     NOT NULL DEFAULT SYSUTCDATETIME(),
        -- Timestamp UTC del upload. DATETIME2(3) = precisión milisegundos.

        -- ── Notas y control ───────────────────────────────────────────────────
        notes               NVARCHAR(500)    NULL,
        -- Comentarios opcionales del técnico al subir el archivo.

        is_active           BIT              NOT NULL DEFAULT 1,
        -- Soft delete: 0 = eliminado lógicamente. Nunca DELETE físico.

        -- ── is_demo_data (V579 patrón universal) ──────────────────────────────
        is_demo_data        BIT              NOT NULL
                                CONSTRAINT DF_dca_is_demo_data
                                    DEFAULT dbo.fn_resolve_is_demo_from_session(),
        -- DEFAULT lee SESSION_CONTEXT(see_demo_data): Director real (false) → 0,
        -- usuario demo / NULL → 1. Garantiza que login real no crea filas demo.

        -- ── Auditoría estándar ─────────────────────────────────────────────────
        created_at          DATETIME2(3)     NOT NULL DEFAULT SYSUTCDATETIME(),
        created_by          UNIQUEIDENTIFIER NULL,
        modified_at         DATETIME2(3)     NOT NULL DEFAULT SYSUTCDATETIME(),
        modified_by         UNIQUEIDENTIFIER NULL,

        -- ── ADR-014 Optimistic Locking ─────────────────────────────────────────
        row_version         ROWVERSION       NOT NULL,
        -- ROWVERSION auto-incrementado por SQL Server en cada INSERT/UPDATE.
        -- El backend compara el valor leído contra el actual antes de UPDATE
        -- para detectar edición concurrente sin bloqueos pesimistas.

        -- ── Constraints ───────────────────────────────────────────────────────
        CONSTRAINT PK_die_component_attachments
            PRIMARY KEY CLUSTERED (id),

        CONSTRAINT CK_dca_type
            CHECK (attachment_type IN ('drawing', 'visi', 'step')),
        -- Solo los 3 tipos documentales soportados por este módulo.

        CONSTRAINT CK_dca_ext_type
            CHECK (
                -- drawing: plano técnico. Formatos 2D aceptados:
                --   pdf  → formato archivo definitivo / distribución
                --   dwg  → AutoCAD native format (ISO/FDIS 17541)
                --   dxf  → Drawing Exchange Format (Autodesk interoperability)
                (attachment_type = 'drawing' AND file_ext IN ('pdf', 'dwg', 'dxf'))
                OR
                -- visi: archivo propietario VISI 2025.2.
                --   wkf  → VISI Workfile — único formato exportado por VISI
                (attachment_type = 'visi'    AND file_ext IN ('wkf'))
                OR
                -- step: intercambio CAD neutral ISO 10303.
                --   step → extensión completa más habitual
                --   stp  → extensión corta equivalente (mismo estándar)
                --   Ambas son idénticas en contenido; proveedores varían.
                (attachment_type = 'step'    AND file_ext IN ('step', 'stp'))
            ),

        CONSTRAINT CK_dca_sha256_hex
            CHECK (sha256_hash LIKE REPLICATE('[0-9a-f]', 64)),
        -- CHAR(64) con patrón LIKE garantiza 64 caracteres hexadecimales
        -- en minúsculas. El backend debe normalizar a lowercase antes de INSERT.
        -- SHA-256 = 256 bits = 32 bytes = exactamente 64 dígitos hex (nunca más, nunca menos).

        CONSTRAINT CK_dca_version_positive
            CHECK (version >= 1),
        -- Versión comienza en 1. El backend no puede insertar versión 0 ni negativa.

        CONSTRAINT CK_dca_file_size_positive
            CHECK (file_size_bytes > 0),
        -- Un archivo válido siempre tiene tamaño positivo (nunca 0 bytes).

        -- ── Foreign Keys ──────────────────────────────────────────────────────
        CONSTRAINT FK_dca_company
            FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id),

        CONSTRAINT FK_dca_die_component
            FOREIGN KEY (die_component_id) REFERENCES engineering.die_components(id),

        CONSTRAINT FK_dca_uploaded_by
            FOREIGN KEY (uploaded_by) REFERENCES box00_adn.staff(id)
    );
    PRINT '  [F1] engineering.die_component_attachments creada';
END
ELSE PRINT '  [F1] engineering.die_component_attachments ya existía';
GO

-- =============================================================================
-- F2. Índices de soporte
-- =============================================================================

-- Índice principal de consulta: adjuntos actuales de un componente
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'IX_dca_component_type_current'
      AND object_id = OBJECT_ID('engineering.die_component_attachments')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_dca_component_type_current
        ON engineering.die_component_attachments (die_component_id, attachment_type, is_current)
        INCLUDE (file_name, file_ext, version, sha256_hash, uploaded_by, uploaded_at)
        WHERE is_active = 1;
    PRINT '  [F2] IX_dca_component_type_current creado';
END
ELSE PRINT '  [F2] IX_dca_component_type_current ya existía';
GO

-- Índice por company_id (apoyo RLS + consultas cross-company admin)
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'IX_dca_company_type'
      AND object_id = OBJECT_ID('engineering.die_component_attachments')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_dca_company_type
        ON engineering.die_component_attachments (company_id, attachment_type, uploaded_at DESC)
        WHERE is_active = 1;
    PRINT '  [F2] IX_dca_company_type creado';
END
ELSE PRINT '  [F2] IX_dca_company_type ya existía';
GO

-- Índice para búsqueda por SHA-256 (detección duplicados / verificación integridad)
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'IX_dca_sha256'
      AND object_id = OBJECT_ID('engineering.die_component_attachments')
)
BEGIN
    CREATE NONCLUSTERED INDEX IX_dca_sha256
        ON engineering.die_component_attachments (sha256_hash)
        WHERE is_active = 1;
    -- Útil para detectar si el mismo archivo (misma hash) ya está subido
    -- en otro componente o versión anterior (deduplicación de storage).
    PRINT '  [F2] IX_dca_sha256 creado';
END
ELSE PRINT '  [F2] IX_dca_sha256 ya existía';
GO

-- =============================================================================
-- F3. Unique Index filtrado — máximo 1 "current" por (componente, tipo)
-- =============================================================================
-- IATF §8.3.5.2: solo debe existir UNA versión vigente de cada documento
-- técnico por componente. El índice filtrado WHERE is_current=1 AND is_active=1
-- garantiza esto en la propia BD, sin depender solo de lógica backend.
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE name = 'UX_die_component_attachments_current'
      AND object_id = OBJECT_ID('engineering.die_component_attachments')
)
BEGIN
    CREATE UNIQUE NONCLUSTERED INDEX UX_die_component_attachments_current
        ON engineering.die_component_attachments (die_component_id, attachment_type)
        WHERE is_current = 1 AND is_active = 1;
    PRINT '  [F3] UX_die_component_attachments_current creado';
END
ELSE PRINT '  [F3] UX_die_component_attachments_current ya existía';
GO

-- =============================================================================
-- F4. RLS — Security Policy (patrón V554d fn_rls_company_and_demo)
-- =============================================================================
-- La función dbo.fn_rls_company_and_demo(@company_id, @is_demo_data) ya existe
-- desde V554d. Solo se crea la policy si no existe.
IF NOT EXISTS (
    SELECT 1 FROM sys.security_policies
    WHERE name = 'sp_rls_die_component_attachments'
)
BEGIN
    EXEC('
    CREATE SECURITY POLICY dbo.sp_rls_die_component_attachments
        ADD FILTER PREDICATE dbo.fn_rls_company_and_demo([company_id], [is_demo_data])
            ON engineering.die_component_attachments
        WITH (STATE = ON, SCHEMABINDING = OFF);
    ');
    PRINT '  [F4] sp_rls_die_component_attachments creada y activada';
END
ELSE PRINT '  [F4] sp_rls_die_component_attachments ya existía';
GO

-- =============================================================================
-- F5. Trigger AFTER INSERT/UPDATE → audit_ledger
-- =============================================================================
-- Cada subida o cambio de estado de un adjunto queda registrado en audit_ledger
-- para la cadena de custodia IATF. El trigger usa el patrón estándar del
-- proyecto (XACT_ABORT ON, NOCOUNT ON, referencia tabla INSERTED/DELETED).
IF OBJECT_ID('engineering.TR_dca_audit', 'TR') IS NULL
BEGIN
    EXEC('
    CREATE TRIGGER engineering.TR_dca_audit
    ON engineering.die_component_attachments
    AFTER INSERT, UPDATE
    AS
    BEGIN
        SET NOCOUNT ON;
        SET XACT_ABORT ON;

        -- Detectar operación
        DECLARE @op VARCHAR(10) = CASE
            WHEN EXISTS (SELECT 1 FROM DELETED) THEN ''UPDATE''
            ELSE ''INSERT''
        END;

        -- Insertar una entrada en audit_ledger por fila afectada
        INSERT INTO dbo.audit_ledger
            (id, table_name, operation, record_id, user_name, operation_date,
             payload_json, company_id, created_at, created_by, modified_at, modified_by)
        SELECT
            NEWID(),
            ''engineering.die_component_attachments'',
            @op,
            CAST(i.id AS NVARCHAR(36)),
            ISNULL(CONVERT(NVARCHAR(256), SESSION_CONTEXT(N''user_login'')), SUSER_SNAME()),
            SYSUTCDATETIME(),
            (SELECT
                i.id              AS id,
                i.die_component_id AS die_component_id,
                i.attachment_type  AS attachment_type,
                i.file_name        AS file_name,
                i.file_ext         AS file_ext,
                i.version          AS version,
                i.is_current       AS is_current,
                i.sha256_hash      AS sha256_hash,
                i.is_active        AS is_active,
                i.is_demo_data     AS is_demo_data
             FOR JSON PATH, WITHOUT_ARRAY_WRAPPER),
            i.company_id,
            SYSUTCDATETIME(),
            SUSER_SNAME(),
            SYSUTCDATETIME(),
            SUSER_SNAME()
        FROM INSERTED i;
    END
    ');
    PRINT '  [F5] engineering.TR_dca_audit creado';
END
ELSE PRINT '  [F5] engineering.TR_dca_audit ya existía';
GO

-- =============================================================================
-- F6. Business Invariants (3 nuevos)
-- =============================================================================

-- INV-COMP-ATTACH-SHA256-VALID
-- Todo hash almacenado debe ser exactamente 64 chars hex minúsculas.
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-COMP-ATTACH-SHA256-VALID')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-COMP-ATTACH-SHA256-VALID',
        'SHA-256 de adjunto componente debe ser 64 chars hex',
        N'Cada fila de engineering.die_component_attachments debe tener sha256_hash '
        + N'de exactamente 64 caracteres hexadecimales en minúsculas (0-9, a-f). '
        + N'SHA-256 = 256 bits = 32 bytes = 64 hex digits. '
        + N'La CHECK constraint CK_dca_sha256_hex aplica en BD; este invariante '
        + N'verifica que no existan filas previas o bypass que violen el formato. '
        + N'Compliance: IATF §8.3.5.2 integridad registros.',
        'integrity',
        'BD',
        N'V607 Director 2026-05-31 adjuntos componentes troquel',
        N'CHECK constraint CK_dca_sha256_hex + verificación nightly.',
        N'SELECT COUNT(*) AS violations '
        + N'FROM engineering.die_component_attachments '
        + N'WHERE LEN(sha256_hash) <> 64 '
        + N'   OR sha256_hash NOT LIKE REPLICATE(''[0-9a-f]'', 64)',
        'HIGH',
        1,
        SYSUTCDATETIME()
    );
    PRINT '  [F6] INV-COMP-ATTACH-SHA256-VALID registrado';
END
ELSE PRINT '  [F6] INV-COMP-ATTACH-SHA256-VALID ya existía';
GO

-- INV-COMP-ATTACH-ONE-CURRENT
-- Máximo 1 fila con is_current=1 AND is_active=1 por (die_component_id, attachment_type).
-- El UNIQUE INDEX filtrado ya lo garantiza, pero el invariante permite auditoría nightly
-- ante posibles bypass (DISABLE TRIGGER, importación masiva, etc.).
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-COMP-ATTACH-ONE-CURRENT')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-COMP-ATTACH-ONE-CURRENT',
        'Máximo 1 adjunto current por (componente, tipo)',
        N'Por cada par (die_component_id, attachment_type) solo puede existir '
        + N'UNA fila con is_current=1 AND is_active=1. '
        + N'Garantiza que el frontend siempre encuentra un único adjunto vigente. '
        + N'Enforcement primario: UX_die_component_attachments_current (unique index filtrado). '
        + N'Este invariante detecta anomalías post-bypass (bulk import, trigger disabled). '
        + N'Compliance: IATF §8.3.5.2 versión única vigente por documento.',
        'integrity',
        'BD',
        N'V607 Director 2026-05-31 adjuntos componentes troquel',
        N'UNIQUE INDEX filtrado UX_die_component_attachments_current + verificación nightly.',
        N'SELECT COUNT(*) AS violations '
        + N'FROM ('
        + N'    SELECT die_component_id, attachment_type, COUNT(*) AS cnt '
        + N'    FROM engineering.die_component_attachments '
        + N'    WHERE is_current = 1 AND is_active = 1 '
        + N'    GROUP BY die_component_id, attachment_type '
        + N'    HAVING COUNT(*) > 1'
        + N') AS dup',
        'CRITICAL',
        1,
        SYSUTCDATETIME()
    );
    PRINT '  [F6] INV-COMP-ATTACH-ONE-CURRENT registrado';
END
ELSE PRINT '  [F6] INV-COMP-ATTACH-ONE-CURRENT ya existía';
GO

-- INV-COMP-ATTACH-FILE-EXT-VALID
-- Coherencia entre attachment_type y file_ext. La CHECK constraint CK_dca_ext_type
-- la garantiza en INSERT/UPDATE, pero el invariante detecta datos previos incoherentes.
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-COMP-ATTACH-FILE-EXT-VALID')
BEGIN
    INSERT INTO dbo.business_invariants
        (id, code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active, created_at)
    VALUES (
        NEWID(),
        'INV-COMP-ATTACH-FILE-EXT-VALID',
        'Extensión archivo coherente con tipo adjunto',
        N'La extensión file_ext debe ser coherente con attachment_type: '
        + N'drawing → (pdf, dwg, dxf) | visi → (wkf) | step → (step, stp). '
        + N'Previene confusión documental y garantiza que el visor de frontend '
        + N'recibe el tipo correcto. '
        + N'Enforcement primario: CHECK constraint CK_dca_ext_type en BD. '
        + N'Este invariante detecta bypass (inserts directos sin constraint). '
        + N'Compliance: IATF §8.3.2 registros de diseño identificables.',
        'integrity',
        'BD',
        N'V607 Director 2026-05-31 adjuntos componentes troquel',
        N'CHECK constraint CK_dca_ext_type + verificación nightly.',
        N'SELECT COUNT(*) AS violations '
        + N'FROM engineering.die_component_attachments '
        + N'WHERE is_active = 1 '
        + N'  AND NOT ('
        + N'    (attachment_type = ''drawing'' AND file_ext IN (''pdf'', ''dwg'', ''dxf'')) '
        + N'    OR (attachment_type = ''visi''    AND file_ext IN (''wkf'')) '
        + N'    OR (attachment_type = ''step''    AND file_ext IN (''step'', ''stp''))'
        + N'  )',
        'HIGH',
        1,
        SYSUTCDATETIME()
    );
    PRINT '  [F6] INV-COMP-ATTACH-FILE-EXT-VALID registrado';
END
ELSE PRINT '  [F6] INV-COMP-ATTACH-FILE-EXT-VALID ya existía';
GO

-- =============================================================================
-- F7. migration_history
-- =============================================================================
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '607')
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success,
         created_at, created_by, modified_at, modified_by)
    VALUES (
        '607',
        'V607_die_component_attachments.sql',
        '__V607_AUTO__',
        SUSER_SNAME(),
        SYSUTCDATETIME(),
        1,
        SYSUTCDATETIME(),
        SUSER_SNAME(),
        SYSUTCDATETIME(),
        SUSER_SNAME()
    );
GO

PRINT '════ V607 DONE — engineering.die_component_attachments + RLS + 3 INV ════';
GO
