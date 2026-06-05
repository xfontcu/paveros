/*
================================================================================
  PaverOS — Migración V001 (Sprint 1.1) — Schemas maestros + Tablas maestras
================================================================================
  Número:      V001
  Nombre:      paveros_recambios_fase1_1_master_schemas
  Fecha:       2026-05-16
  Autores:     Opus (análisis + diseño arquitectónico) +
               Sonnet (implementación SQL + idempotencia)
  ADR:         ADR-004-paveros-recambios-fundacional (proposed 2026-05-16)
  Director:    Xavier Fontcuberta (21 decisiones cerradas 2026-05-16)

  Alcance Sprint 1.1:
    - Schema master (crear si no existe)
    - 6 tablas maestras nuevas:
        master.item_categories
        master.manufacturers
        master.code_position_rules
        master.code_translations
        master.notification_routes
        master.master_data_requests
    - Vista master.v_code_lookup
    - 3 funciones maestras (fn_smart_to_mdct, fn_mdct_to_smart,
                            fn_should_apply_quality_hold)
    - 6 triggers AFTER INSERT/UPDATE → nexus.change_log (ADR-003 lección)

  Normas obligatorias:
    - IDEMPOTENTE: IF NOT EXISTS antes de cada CREATE
    - ADITIVO: nunca DROP ni modificación de tablas PaverBD existentes
    - ATÓMICO: SET XACT_ABORT ON + BEGIN TRY/BEGIN TRANSACTION/COMMIT
    - MENSAJES: RAISERROR en castellano
    - COMENTARIOS: castellano

  Dependencias:
    - nexus.change_log debe existir (PaverBD herencia, ADR-003)
    - nexus.companies debe existir (PaverBD herencia)
    - master.suppliers debe existir (PaverBD herencia)
    → Si alguna no existe, la FK correspondiente se crea comentada (TODO)

  NO EJECUTAR contra PaverBD directamente. Solo archivo fuente.
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

BEGIN TRY
    BEGIN TRANSACTION;

    PRINT '=== PaverOS V001 Sprint 1.1 — Inicio migración schemas maestros ===';
    PRINT CONCAT('Fecha ejecución: ', CONVERT(NVARCHAR, SYSUTCDATETIME(), 126));

    -- =========================================================================
    -- BLOQUE 0: Crear schema master si no existe
    -- (En PaverBD ya puede existir; operación idempotente)
    -- =========================================================================
    IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'master')
    BEGIN
        EXEC('CREATE SCHEMA master AUTHORIZATION dbo');
        PRINT '[V001] Schema master creado.';
    END
    ELSE
    BEGIN
        PRINT '[V001] Schema master ya existía — omitido.';
    END

    -- =========================================================================
    -- BLOQUE 1: master.item_categories
    -- Decisión 2 ADR-004: 4 categorías formales BD
    -- Decisión 3: cada categoría con su propio número de estados
    --   RECAMBIO        → 8 estados (MC-17 completo)
    --   CONSUMIBLE      → 4 estados (recibido/abierto/agotado/caducado)
    --   HERRAMIENTA     → 3 estados (comprado/afilado/desechado)
    --   UTILLAJE_CONTROL → 8 estados (mismo ciclo que pieza estampada, decisión 3)
    -- Decisión 10/11: quality_hold default para RECAMBIO y UTILLAJE_CONTROL
    -- =========================================================================
    IF NOT EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'master' AND t.name = 'item_categories'
    )
    BEGIN
        CREATE TABLE master.item_categories (
            -- Clave primaria GUID secuencial (evita fragmentación de índice)
            item_category_id UNIQUEIDENTIFIER NOT NULL
                CONSTRAINT DF_item_categories_pk DEFAULT NEWSEQUENTIALID()
                CONSTRAINT PK_item_categories PRIMARY KEY CLUSTERED,

            -- Código canónico de negocio (4 valores fijados, zero-typing)
            code NVARCHAR(20) NOT NULL
                CONSTRAINT UQ_item_categories_code UNIQUE
                CONSTRAINT CK_item_categories_code
                    CHECK (code IN ('RECAMBIO', 'CONSUMIBLE', 'HERRAMIENTA', 'UTILLAJE_CONTROL')),

            -- Nombre en castellano (idioma oficial PaverOS)
            name_es NVARCHAR(100) NOT NULL,

            -- Descripción extendida
            description NVARCHAR(500) NULL,

            -- Cuántos estados tiene el ciclo de vida de esta categoría
            -- RECAMBIO: 8 | CONSUMIBLE: 4 | HERRAMIENTA: 3 | UTILLAJE_CONTROL: 8
            lifecycle_states_count INT NOT NULL
                CONSTRAINT CK_item_categories_states
                    CHECK (lifecycle_states_count IN (3, 4, 8)),

            -- TRUE → todo ítem nuevo de esta categoría arranca en Quality_Hold
            -- Decisiones 10 y 11 ADR-004
            requires_quality_hold_default BIT NOT NULL
                CONSTRAINT DF_item_categories_qhold DEFAULT 0,

            -- Auditoría temporal (UTC obligatorio en PaverOS)
            created_at DATETIME2 NOT NULL
                CONSTRAINT DF_item_categories_created_at DEFAULT SYSUTCDATETIME(),
            updated_at DATETIME2 NULL
        );

        PRINT '[V001] Tabla master.item_categories creada.';
    END
    ELSE
        PRINT '[V001] Tabla master.item_categories ya existía — omitida.';

    -- =========================================================================
    -- BLOQUE 2: master.manufacturers
    -- Decisión 13 ADR-004: manufacturer_id NOT NULL desde día 1
    -- Unifica fabricantes internos (talleres propios) y externos (proveedores)
    -- CONSTRAINT chk_manufacturer_type garantiza integridad del tipo
    -- FK a nexus.companies si internal; FK a master.suppliers si external
    -- =========================================================================
    IF NOT EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'master' AND t.name = 'manufacturers'
    )
    BEGIN
        CREATE TABLE master.manufacturers (
            manufacturer_id UNIQUEIDENTIFIER NOT NULL
                CONSTRAINT DF_manufacturers_pk DEFAULT NEWSEQUENTIALID()
                CONSTRAINT PK_manufacturers PRIMARY KEY CLUSTERED,

            -- Código único de negocio (ej: 'PAVER-MECAN-01', 'PROVEEDOR-ABC')
            manufacturer_code NVARCHAR(50) NOT NULL
                CONSTRAINT UQ_manufacturers_code UNIQUE,

            -- 'internal' = taller mecanización propio | 'external' = proveedor externo
            manufacturer_type NVARCHAR(20) NOT NULL
                CONSTRAINT CK_manufacturers_type
                    CHECK (manufacturer_type IN ('internal', 'external')),

            -- FK a empresa interna del grupo (Páver/Relem/Fontime)
            -- Solo aplica si manufacturer_type = 'internal'
            -- TODO: verificar que nexus.companies existe antes de añadir FK
            company_id UNIQUEIDENTIFIER NULL,
            -- CONSTRAINT FK_manufacturers_company
            --     FOREIGN KEY (company_id) REFERENCES nexus.companies(company_id)
            --     (activar cuando se confirme nombre columna PK en nexus.companies)

            -- FK a proveedor externo
            -- Solo aplica si manufacturer_type = 'external'
            -- TODO: verificar columna PK en master.suppliers de PaverBD
            supplier_id UNIQUEIDENTIFIER NULL,
            -- CONSTRAINT FK_manufacturers_supplier
            --     FOREIGN KEY (supplier_id) REFERENCES master.suppliers(supplier_id)
            --     (activar cuando se confirme nombre columna PK en master.suppliers)

            -- Razón social legal completa
            legal_name NVARCHAR(200) NOT NULL,

            -- Certificación de calidad del fabricante (ej: 'IATF 16949', 'ISO 9001')
            quality_certification NVARCHAR(50) NULL,

            -- País según ISO 3166-1 alpha-2 (ej: 'ES', 'DE', 'FR')
            country_code NCHAR(2) NULL,

            -- Estado activo/inactivo (soft delete)
            is_active BIT NOT NULL
                CONSTRAINT DF_manufacturers_active DEFAULT 1,

            -- Auditoría temporal
            created_at DATETIME2 NOT NULL
                CONSTRAINT DF_manufacturers_created_at DEFAULT SYSUTCDATETIME(),
            updated_at DATETIME2 NULL,

            -- Integridad del tipo: interno debe tener company_id y no supplier_id
            --                      externo debe tener supplier_id y no company_id
            CONSTRAINT CK_manufacturers_type_refs CHECK (
                (manufacturer_type = 'internal'
                    AND company_id IS NOT NULL
                    AND supplier_id IS NULL)
                OR
                (manufacturer_type = 'external'
                    AND supplier_id IS NOT NULL
                    AND company_id IS NULL)
            )
        );

        -- Índice para búsquedas por empresa interna
        CREATE INDEX IX_manufacturers_company_id
            ON master.manufacturers (company_id)
            WHERE company_id IS NOT NULL;

        -- Índice para búsquedas por proveedor externo
        CREATE INDEX IX_manufacturers_supplier_id
            ON master.manufacturers (supplier_id)
            WHERE supplier_id IS NOT NULL;

        PRINT '[V001] Tabla master.manufacturers creada.';
    END
    ELSE
        PRINT '[V001] Tabla master.manufacturers ya existía — omitida.';

    -- =========================================================================
    -- BLOQUE 3: master.code_position_rules
    -- Decisión 15 ADR-004: tabla reconciliación Smart-Code interno ↔ MDCT contractual
    -- Mapea el prefijo del Smart-Code (P, M, R...) al rango MDCT de posición
    -- Basado en sección 4.3.1 MDCT v6.3 (spec contractual proveedores)
    -- =========================================================================
    IF NOT EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'master' AND t.name = 'code_position_rules'
    )
    BEGIN
        CREATE TABLE master.code_position_rules (
            rule_id UNIQUEIDENTIFIER NOT NULL
                CONSTRAINT DF_code_position_rules_pk DEFAULT NEWSEQUENTIALID()
                CONSTRAINT PK_code_position_rules PRIMARY KEY CLUSTERED,

            -- Prefijo de una letra del Smart-Code (P=Punzón, M=Matriz, etc.)
            smart_code_prefix NCHAR(1) NOT NULL
                CONSTRAINT UQ_code_position_rules_prefix UNIQUE
                CONSTRAINT CK_code_position_rules_prefix
                    CHECK (smart_code_prefix LIKE '[A-Z]'),

            -- Rango inferior posición MDCT válida para este tipo (1000-3999 según MDCT v6.3)
            mdct_position_min INT NOT NULL
                CONSTRAINT CK_code_position_rules_min
                    CHECK (mdct_position_min BETWEEN 1000 AND 3999),

            -- Rango superior posición MDCT válida para este tipo
            mdct_position_max INT NOT NULL
                CONSTRAINT CK_code_position_rules_max
                    CHECK (mdct_position_max BETWEEN 1000 AND 3999),

            -- Nombre del tipo de componente en castellano
            component_type_es NVARCHAR(50) NOT NULL,

            -- Estado activo/inactivo
            is_active BIT NOT NULL
                CONSTRAINT DF_code_position_rules_active DEFAULT 1,

            -- El mínimo debe ser menor o igual al máximo (validación de rango)
            CONSTRAINT CK_code_position_rules_range
                CHECK (mdct_position_min <= mdct_position_max)
        );

        PRINT '[V001] Tabla master.code_position_rules creada.';
    END
    ELSE
        PRINT '[V001] Tabla master.code_position_rules ya existía — omitida.';

    -- =========================================================================
    -- BLOQUE 4: master.code_translations
    -- Decisión 15 ADR-004: reconciliación auditable Smart-Code ↔ MDCT contractual
    -- NOTA: FK a engineering.component_instances pendiente hasta Sprint 1.2
    --       La columna instance_id existe pero la FK queda comentada (TODO)
    -- Formato Smart-Code: [PREFIX][POS3][REV2] ej 'P01001' → posición P010, rev 01
    -- Formato MDCT: [POS4]-[TROQUEL4]-[REV2]-[LOTE] según Manual MDCT v6.3
    -- =========================================================================
    IF NOT EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'master' AND t.name = 'code_translations'
    )
    BEGIN
        CREATE TABLE master.code_translations (
            translation_id UNIQUEIDENTIFIER NOT NULL
                CONSTRAINT DF_code_translations_pk DEFAULT NEWSEQUENTIALID()
                CONSTRAINT PK_code_translations PRIMARY KEY CLUSTERED,

            -- Referencia a la instancia del componente
            -- TODO Sprint 1.2: activar FK → engineering.component_instances(instance_id)
            instance_id UNIQUEIDENTIFIER NOT NULL,
            -- CONSTRAINT FK_code_translations_instance
            --     FOREIGN KEY (instance_id)
            --     REFERENCES engineering.component_instances(instance_id)

            -- Código completo en sistema Smart-Code interno (ej: 'P01001')
            smart_code NVARCHAR(20) NOT NULL,

            -- Posición en formato Smart-Code: letra + 3 dígitos (ej: 'P010')
            smart_code_position NVARCHAR(4) NOT NULL
                CONSTRAINT CK_code_translations_smart_pos
                    CHECK (smart_code_position LIKE '[A-Z][0-9][0-9][0-9]'),

            -- Revisión en Smart-Code: 2 dígitos (ej: '01', '02')
            smart_code_revision NVARCHAR(2) NOT NULL
                CONSTRAINT CK_code_translations_smart_rev
                    CHECK (smart_code_revision LIKE '[0-9][0-9]'),

            -- Código completo MDCT contractual (ej: '1100-0042-01-LOT001')
            mdct_code NVARCHAR(50) NOT NULL,

            -- Posición numérica MDCT (1000-3999 según MDCT v6.3)
            mdct_position INT NOT NULL
                CONSTRAINT CK_code_translations_mdct_pos
                    CHECK (mdct_position BETWEEN 1000 AND 3999),

            -- Número de troquel MDCT
            mdct_die_number INT NOT NULL,

            -- Revisión MDCT: 2 caracteres (debe coincidir con smart_code_revision)
            mdct_revision NVARCHAR(2) NOT NULL,

            -- Lote MDCT contractual
            mdct_lot NVARCHAR(20) NOT NULL,

            -- Auditoría de creación
            created_at DATETIME2 NOT NULL
                CONSTRAINT DF_code_translations_created_at DEFAULT SYSUTCDATETIME(),
            created_by UNIQUEIDENTIFIER NULL,

            -- Las revisiones deben coincidir entre Smart-Code y MDCT (integridad cross-sistema)
            CONSTRAINT CK_code_translations_rev_match
                CHECK (smart_code_revision = mdct_revision),

            -- Una instancia = una única traducción (1:1)
            -- (activar cuando FK esté conectada en Sprint 1.2)
            CONSTRAINT UQ_code_translations_instance
                UNIQUE (instance_id)
        );

        -- Búsqueda rápida por código Smart-Code
        CREATE INDEX IX_code_translations_smart_code
            ON master.code_translations (smart_code);

        -- Búsqueda rápida por código MDCT (consultas de proveedores)
        CREATE INDEX IX_code_translations_mdct_code
            ON master.code_translations (mdct_code);

        -- Búsqueda combinada troquel + posición (uso frecuente en GMAO)
        CREATE INDEX IX_code_translations_die_position
            ON master.code_translations (mdct_die_number, mdct_position);

        PRINT '[V001] Tabla master.code_translations creada.';
    END
    ELSE
        PRINT '[V001] Tabla master.code_translations ya existía — omitida.';

    -- =========================================================================
    -- BLOQUE 5: master.notification_routes
    -- Decisiones 20+21 ADR-004: Zero-Typing constitucional
    -- Cuando un operario necesita un dato que no existe en maestros,
    -- el sistema bloquea la operación Y notifica al responsable por la ruta
    -- configurada para esa tabla maestra, con SLA definido y escalado.
    -- =========================================================================
    IF NOT EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'master' AND t.name = 'notification_routes'
    )
    BEGIN
        CREATE TABLE master.notification_routes (
            route_id UNIQUEIDENTIFIER NOT NULL
                CONSTRAINT DF_notification_routes_pk DEFAULT NEWSEQUENTIALID()
                CONSTRAINT PK_notification_routes PRIMARY KEY CLUSTERED,

            -- Tabla maestra destino de esta ruta (ej: 'master.item_categories')
            master_table_name NVARCHAR(100) NOT NULL,

            -- Rol responsable de resolver solicitudes en esta tabla maestra
            -- (código de rol del sistema RBAC de PaverOS)
            responsible_role_code NVARCHAR(50) NOT NULL,

            -- Canales de notificación en CSV (ej: 'email,push', 'email,push,slack')
            notification_channels NVARCHAR(200) NULL,

            -- SLA en minutos: tiempo máximo para resolver antes de escalar
            -- (decisión 21: mitigación bloqueos operarios < 15 min)
            sla_minutes INT NOT NULL
                CONSTRAINT CK_notification_routes_sla
                    CHECK (sla_minutes > 0),

            -- Rol al que escalar si el responsable no actúa en el SLA
            escalation_role_code NVARCHAR(50) NULL,

            -- Estado activo/inactivo
            is_active BIT NOT NULL
                CONSTRAINT DF_notification_routes_active DEFAULT 1,

            -- Auditoría temporal
            created_at DATETIME2 NOT NULL
                CONSTRAINT DF_notification_routes_created_at DEFAULT SYSUTCDATETIME(),
            updated_at DATETIME2 NULL
        );

        -- Índice de consulta por tabla maestra (uso más frecuente)
        CREATE INDEX IX_notification_routes_table_name
            ON master.notification_routes (master_table_name)
            WHERE is_active = 1;

        PRINT '[V001] Tabla master.notification_routes creada.';
    END
    ELSE
        PRINT '[V001] Tabla master.notification_routes ya existía — omitida.';

    -- =========================================================================
    -- BLOQUE 6: master.master_data_requests
    -- Decisión 21 ADR-004: bloqueo de operación + escalado al responsable
    -- Cuando Zero-Typing detecta que el dato necesario no existe en maestros,
    -- crea un registro aquí, bloquea la operación y notifica.
    -- El responsable crea el dato maestro → la operación bloqueada se reanuda.
    -- =========================================================================
    IF NOT EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'master' AND t.name = 'master_data_requests'
    )
    BEGIN
        CREATE TABLE master.master_data_requests (
            request_id UNIQUEIDENTIFIER NOT NULL
                CONSTRAINT DF_master_data_requests_pk DEFAULT NEWSEQUENTIALID()
                CONSTRAINT PK_master_data_requests PRIMARY KEY CLUSTERED,

            -- Tabla maestra donde se necesita el dato nuevo
            master_table_name NVARCHAR(100) NOT NULL,

            -- Valor que el operario intentó introducir (texto libre que generó el bloqueo)
            requested_value NVARCHAR(500) NULL,

            -- Contexto completo en JSON (qué operación se bloqueó, qué datos tenía)
            requested_context NVARCHAR(MAX) NULL,

            -- Quién disparó la solicitud (operario o sistema)
            requested_by UNIQUEIDENTIFIER NOT NULL,

            -- Cuándo se creó la solicitud
            requested_at DATETIME2 NOT NULL
                CONSTRAINT DF_master_data_requests_at DEFAULT SYSUTCDATETIME(),

            -- Estado del ciclo de vida de la solicitud
            status NVARCHAR(20) NOT NULL
                CONSTRAINT DF_master_data_requests_status DEFAULT 'pending'
                CONSTRAINT CK_master_data_requests_status
                    CHECK (status IN (
                        'pending',      -- recibida, no asignada aún
                        'in_progress',  -- asignada a responsable, en proceso
                        'resolved',     -- dato creado en maestro
                        'rejected',     -- solicitud rechazada con motivo
                        'escalated'     -- SLA superado, escalada a superior
                    )),

            -- Responsable asignado para resolver esta solicitud
            assigned_to UNIQUEIDENTIFIER NULL,

            -- Cuándo se resolvió (si aplica)
            resolved_at DATETIME2 NULL,

            -- Quién la resolvió
            resolved_by UNIQUEIDENTIFIER NULL,

            -- Referencia al registro maestro creado como resolución
            resolution_master_record_id UNIQUEIDENTIFIER NULL,

            -- ID de la operación bloqueada (para reanudarla al resolver)
            blocked_operation_id UNIQUEIDENTIFIER NULL,

            -- Cuándo se reanudó la operación bloqueada
            blocked_operation_resumed_at DATETIME2 NULL
        );

        -- Índice por estado (consultas frecuentes: ¿qué solicitudes están pendientes?)
        CREATE INDEX IX_master_data_requests_status
            ON master.master_data_requests (status)
            INCLUDE (master_table_name, requested_at);

        -- Índice por responsable asignado (mis solicitudes pendientes)
        CREATE INDEX IX_master_data_requests_assigned_to
            ON master.master_data_requests (assigned_to)
            WHERE assigned_to IS NOT NULL;

        -- Índice por solicitante (historial de solicitudes de un operario)
        CREATE INDEX IX_master_data_requests_requested_by
            ON master.master_data_requests (requested_by, requested_at DESC);

        PRINT '[V001] Tabla master.master_data_requests creada.';
    END
    ELSE
        PRINT '[V001] Tabla master.master_data_requests ya existía — omitida.';

    COMMIT TRANSACTION;
    PRINT '=== PaverOS V001 — Bloque tablas completado y confirmado (COMMIT) ===';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en PaverOS V001 — Se hizo ROLLBACK ===';
    THROW;
END CATCH;
GO

-- =============================================================================
-- BLOQUE 7: Vista master.v_code_lookup
-- Proporciona lookup bidireccional Smart-Code ↔ MDCT
-- Consulta típica: dado smart_code → obtener mdct_full, o viceversa
-- =============================================================================
SET XACT_ABORT ON;
GO

BEGIN TRY
    BEGIN TRANSACTION;

    IF NOT EXISTS (
        SELECT 1 FROM sys.views v
        JOIN sys.schemas s ON v.schema_id = s.schema_id
        WHERE s.name = 'master' AND v.name = 'v_code_lookup'
    )
    BEGIN
        EXEC('
        CREATE VIEW master.v_code_lookup
        AS
        /*
          Vista de consulta bidireccional Smart-Code ↔ MDCT.
          Generada por PaverOS V001 Sprint 1.1 (ADR-004 decisión 15).
          Consulta segura de solo lectura — no modificar datos aquí.
        */
        SELECT
            ct.instance_id,
            ct.smart_code,
            ct.mdct_code,
            -- Código Smart-Code completo: posición + revisión (ej: ''P010-01'')
            CONCAT(ct.smart_code_position, ''-'', ct.smart_code_revision)
                AS smart_full,
            -- Código MDCT completo: posición-troquel-revisión-lote (formato MDCT v6.3)
            CONCAT(
                ct.mdct_position, ''-'',
                ct.mdct_die_number, ''-'',
                ct.mdct_revision, ''-'',
                ct.mdct_lot
            ) AS mdct_full
        FROM master.code_translations ct;
        ');
        PRINT '[V001] Vista master.v_code_lookup creada.';
    END
    ELSE
        PRINT '[V001] Vista master.v_code_lookup ya existía — omitida.';

    COMMIT TRANSACTION;

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO

-- =============================================================================
-- BLOQUE 8: Funciones maestras
-- =============================================================================

-- ----------------------------------------------------------------------------
-- 8a. master.fn_smart_to_mdct
-- Dado un instance_id, devuelve el código MDCT canónico completo.
-- Devuelve NULL si no existe traducción registrada.
-- ----------------------------------------------------------------------------
IF EXISTS (
    SELECT 1 FROM sys.objects o
    JOIN sys.schemas s ON o.schema_id = s.schema_id
    WHERE s.name = 'master' AND o.name = 'fn_smart_to_mdct' AND o.type = 'FN'
)
    DROP FUNCTION master.fn_smart_to_mdct;
GO

CREATE FUNCTION master.fn_smart_to_mdct (
    @instance_id UNIQUEIDENTIFIER
)
RETURNS NVARCHAR(50)
AS
/*
  Convierte un instance_id al código MDCT contractual completo.
  Uso: SELECT master.fn_smart_to_mdct('GUID-instancia')
  Devuelve NULL si la instancia no tiene traducción registrada.
  Parte de reconciliación Smart-Code ↔ MDCT (ADR-004 decisión 15).
*/
BEGIN
    DECLARE @mdct_code NVARCHAR(50);

    SELECT TOP 1 @mdct_code = ct.mdct_code
    FROM master.code_translations ct
    WHERE ct.instance_id = @instance_id;

    RETURN @mdct_code;  -- NULL si no encuentra traducción
END;
GO

PRINT '[V001] Función master.fn_smart_to_mdct creada.';
GO

-- ----------------------------------------------------------------------------
-- 8b. master.fn_mdct_to_smart
-- Dado un código MDCT, devuelve el código Smart-Code interno.
-- Devuelve NULL si no existe traducción registrada.
-- ----------------------------------------------------------------------------
IF EXISTS (
    SELECT 1 FROM sys.objects o
    JOIN sys.schemas s ON o.schema_id = s.schema_id
    WHERE s.name = 'master' AND o.name = 'fn_mdct_to_smart' AND o.type = 'FN'
)
    DROP FUNCTION master.fn_mdct_to_smart;
GO

CREATE FUNCTION master.fn_mdct_to_smart (
    @mdct_code NVARCHAR(50)
)
RETURNS NVARCHAR(20)
AS
/*
  Convierte un código MDCT contractual al Smart-Code interno correspondiente.
  Uso: SELECT master.fn_mdct_to_smart('1100-0042-01-LOT001')
  Devuelve NULL si el código MDCT no tiene traducción registrada.
  Parte de reconciliación Smart-Code ↔ MDCT (ADR-004 decisión 15).
*/
BEGIN
    DECLARE @smart_code NVARCHAR(20);

    SELECT TOP 1 @smart_code = ct.smart_code
    FROM master.code_translations ct
    WHERE ct.mdct_code = @mdct_code;

    RETURN @smart_code;  -- NULL si no encuentra traducción
END;
GO

PRINT '[V001] Función master.fn_mdct_to_smart creada.';
GO

-- ----------------------------------------------------------------------------
-- 8c. master.fn_should_apply_quality_hold
-- Determina si un ítem de la categoría y sub_tipo dados debe entrar en Quality_Hold.
-- Lógica ADR-004 decisiones 10 y 11:
--   TRUE si:
--     - RECAMBIO (siempre)
--     - CONSUMIBLE Y sub_type = 'directo' (lote fabricante)
--     - HERRAMIENTA Y sub_type IN ('calibre', 'medicion')
--     - UTILLAJE_CONTROL (siempre)
-- ----------------------------------------------------------------------------
IF EXISTS (
    SELECT 1 FROM sys.objects o
    JOIN sys.schemas s ON o.schema_id = s.schema_id
    WHERE s.name = 'master' AND o.name = 'fn_should_apply_quality_hold' AND o.type = 'FN'
)
    DROP FUNCTION master.fn_should_apply_quality_hold;
GO

CREATE FUNCTION master.fn_should_apply_quality_hold (
    @category_id UNIQUEIDENTIFIER,
    @sub_type     NVARCHAR(20)
)
RETURNS BIT
AS
/*
  Devuelve 1 (TRUE) si el ítem debe iniciar en estado Quality_Hold.
  Decisiones 10 y 11 del ADR-004 formalizadas en lógica reutilizable.

  Parámetros:
    @category_id — item_category_id de master.item_categories
    @sub_type    — sub-tipo del ítem ('directo','indirecto','calibre','medicion',
                   o NULL para categorías sin sub-tipo)

  Uso en triggers y stored procedures de Sprint 1.2+
*/
BEGIN
    DECLARE @category_code NVARCHAR(20);

    -- Obtener código de categoría a partir del ID
    SELECT @category_code = code
    FROM master.item_categories
    WHERE item_category_id = @category_id;

    -- Si la categoría no existe, devolvemos 0 (no bloquear por error de parámetro)
    IF @category_code IS NULL
        RETURN 0;

    -- Lógica de quality hold por categoría y sub-tipo
    RETURN CASE
        -- RECAMBIO: siempre Quality_Hold (decisión 10)
        WHEN @category_code = 'RECAMBIO'
            THEN 1
        -- CONSUMIBLE DIRECTO: Quality_Hold (decisión 11)
        WHEN @category_code = 'CONSUMIBLE' AND @sub_type = 'directo'
            THEN 1
        -- HERRAMIENTA de medición: Quality_Hold (decisión 11)
        WHEN @category_code = 'HERRAMIENTA'
            AND @sub_type IN ('calibre', 'medicion')
            THEN 1
        -- UTILLAJE_CONTROL: siempre Quality_Hold (decisiones 11 + MSA obligatorio)
        WHEN @category_code = 'UTILLAJE_CONTROL'
            THEN 1
        -- Resto de combinaciones: sin Quality_Hold
        ELSE 0
    END;
END;
GO

PRINT '[V001] Función master.fn_should_apply_quality_hold creada.';
GO

-- =============================================================================
-- BLOQUE 9: Triggers de auditoría → nexus.change_log
-- Patrón heredado de Migración 171 (PaverBD) — escribe a nexus.change_log
-- Columnas disponibles en nexus.change_log:
--   table_schema, table_name, pk_value (NVARCHAR(40)), action_type (INSERT/UPDATE/DELETE),
--   column_name, old_value, new_value, changed_by, company_id
-- NOTA: Si nexus.change_log no existe en el entorno destino, los triggers
--       fallarán al ejecutarse (no al crearlos). Verificar en SMOKE test.
-- =============================================================================

-- ----------------------------------------------------------------------------
-- 9a. Trigger auditoría master.item_categories
-- ----------------------------------------------------------------------------
BEGIN TRY
    BEGIN TRANSACTION;

    IF EXISTS (
        SELECT 1 FROM sys.triggers t
        JOIN sys.tables tbl ON t.parent_id = tbl.object_id
        JOIN sys.schemas s ON tbl.schema_id = s.schema_id
        WHERE s.name = 'master' AND tbl.name = 'item_categories'
          AND t.name = 'TR_item_categories_audit'
    )
        DROP TRIGGER master.TR_item_categories_audit;

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO

CREATE TRIGGER master.TR_item_categories_audit
ON master.item_categories
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    -- Registrar INSERT
    IF EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            'master', 'item_categories',
            CAST(i.item_category_id AS NVARCHAR(40)),
            'INSERT',
            'code',
            NULL,
            i.code,
            NULL,   -- changed_by: disponible cuando se integre autenticación
            NULL    -- company_id: disponible cuando se integre RLS
        FROM inserted i;
    END

    -- Registrar UPDATE
    IF EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            'master', 'item_categories',
            CAST(i.item_category_id AS NVARCHAR(40)),
            'UPDATE',
            'code+name_es',
            CONCAT('code=', d.code, '|name_es=', d.name_es,
                   '|lifecycle_states_count=', d.lifecycle_states_count,
                   '|requires_quality_hold_default=', d.requires_quality_hold_default),
            CONCAT('code=', i.code, '|name_es=', i.name_es,
                   '|lifecycle_states_count=', i.lifecycle_states_count,
                   '|requires_quality_hold_default=', i.requires_quality_hold_default),
            NULL, NULL
        FROM inserted i
        JOIN deleted d ON d.item_category_id = i.item_category_id;
    END

    -- Registrar DELETE (soft deletes emiten UPDATE; este captura hard deletes)
    IF NOT EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            'master', 'item_categories',
            CAST(d.item_category_id AS NVARCHAR(40)),
            'DELETE',
            'code',
            d.code,
            NULL,
            NULL, NULL
        FROM deleted d;
    END
END;
GO

PRINT '[V001] Trigger master.TR_item_categories_audit creado.';
GO

-- ----------------------------------------------------------------------------
-- 9b. Trigger auditoría master.manufacturers
-- ----------------------------------------------------------------------------
IF EXISTS (
    SELECT 1 FROM sys.triggers t
    JOIN sys.tables tbl ON t.parent_id = tbl.object_id
    JOIN sys.schemas s ON tbl.schema_id = s.schema_id
    WHERE s.name = 'master' AND tbl.name = 'manufacturers'
      AND t.name = 'TR_manufacturers_audit'
)
    DROP TRIGGER master.TR_manufacturers_audit;
GO

CREATE TRIGGER master.TR_manufacturers_audit
ON master.manufacturers
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            'master', 'manufacturers',
            CAST(i.manufacturer_id AS NVARCHAR(40)),
            'INSERT',
            'manufacturer_code+type',
            NULL,
            CONCAT('code=', i.manufacturer_code, '|type=', i.manufacturer_type,
                   '|legal_name=', i.legal_name),
            NULL, NULL
        FROM inserted i;
    END

    IF EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            'master', 'manufacturers',
            CAST(i.manufacturer_id AS NVARCHAR(40)),
            'UPDATE',
            'datos_fabricante',
            CONCAT('code=', d.manufacturer_code, '|type=', d.manufacturer_type,
                   '|legal_name=', d.legal_name, '|is_active=', d.is_active),
            CONCAT('code=', i.manufacturer_code, '|type=', i.manufacturer_type,
                   '|legal_name=', i.legal_name, '|is_active=', i.is_active),
            NULL, NULL
        FROM inserted i
        JOIN deleted d ON d.manufacturer_id = i.manufacturer_id;
    END

    IF NOT EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            'master', 'manufacturers',
            CAST(d.manufacturer_id AS NVARCHAR(40)),
            'DELETE',
            'manufacturer_code',
            d.manufacturer_code,
            NULL,
            NULL, NULL
        FROM deleted d;
    END
END;
GO

PRINT '[V001] Trigger master.TR_manufacturers_audit creado.';
GO

-- ----------------------------------------------------------------------------
-- 9c. Trigger auditoría master.code_position_rules
-- ----------------------------------------------------------------------------
IF EXISTS (
    SELECT 1 FROM sys.triggers t
    JOIN sys.tables tbl ON t.parent_id = tbl.object_id
    JOIN sys.schemas s ON tbl.schema_id = s.schema_id
    WHERE s.name = 'master' AND tbl.name = 'code_position_rules'
      AND t.name = 'TR_code_position_rules_audit'
)
    DROP TRIGGER master.TR_code_position_rules_audit;
GO

CREATE TRIGGER master.TR_code_position_rules_audit
ON master.code_position_rules
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            'master', 'code_position_rules',
            CAST(i.rule_id AS NVARCHAR(40)),
            'INSERT',
            'smart_code_prefix',
            NULL,
            CONCAT('prefix=', i.smart_code_prefix, '|rango=',
                   i.mdct_position_min, '-', i.mdct_position_max,
                   '|tipo=', i.component_type_es),
            NULL, NULL
        FROM inserted i;
    END

    IF EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            'master', 'code_position_rules',
            CAST(i.rule_id AS NVARCHAR(40)),
            'UPDATE',
            'regla_posicion',
            CONCAT('prefix=', d.smart_code_prefix, '|rango=',
                   d.mdct_position_min, '-', d.mdct_position_max),
            CONCAT('prefix=', i.smart_code_prefix, '|rango=',
                   i.mdct_position_min, '-', i.mdct_position_max),
            NULL, NULL
        FROM inserted i
        JOIN deleted d ON d.rule_id = i.rule_id;
    END

    IF NOT EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            'master', 'code_position_rules',
            CAST(d.rule_id AS NVARCHAR(40)),
            'DELETE',
            'smart_code_prefix',
            d.smart_code_prefix,
            NULL,
            NULL, NULL
        FROM deleted d;
    END
END;
GO

PRINT '[V001] Trigger master.TR_code_position_rules_audit creado.';
GO

-- ----------------------------------------------------------------------------
-- 9d. Trigger auditoría master.code_translations
-- ----------------------------------------------------------------------------
IF EXISTS (
    SELECT 1 FROM sys.triggers t
    JOIN sys.tables tbl ON t.parent_id = tbl.object_id
    JOIN sys.schemas s ON tbl.schema_id = s.schema_id
    WHERE s.name = 'master' AND tbl.name = 'code_translations'
      AND t.name = 'TR_code_translations_audit'
)
    DROP TRIGGER master.TR_code_translations_audit;
GO

CREATE TRIGGER master.TR_code_translations_audit
ON master.code_translations
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            'master', 'code_translations',
            CAST(i.translation_id AS NVARCHAR(40)),
            'INSERT',
            'smart_code+mdct_code',
            NULL,
            CONCAT('smart=', i.smart_code, '|mdct=', i.mdct_code),
            i.created_by, NULL
        FROM inserted i;
    END

    IF EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            'master', 'code_translations',
            CAST(i.translation_id AS NVARCHAR(40)),
            'UPDATE',
            'traduccion_codigo',
            CONCAT('smart=', d.smart_code, '|mdct=', d.mdct_code),
            CONCAT('smart=', i.smart_code, '|mdct=', i.mdct_code),
            i.created_by, NULL
        FROM inserted i
        JOIN deleted d ON d.translation_id = i.translation_id;
    END

    IF NOT EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            'master', 'code_translations',
            CAST(d.translation_id AS NVARCHAR(40)),
            'DELETE',
            'smart_code',
            d.smart_code,
            NULL,
            NULL, NULL
        FROM deleted d;
    END
END;
GO

PRINT '[V001] Trigger master.TR_code_translations_audit creado.';
GO

-- ----------------------------------------------------------------------------
-- 9e. Trigger auditoría master.notification_routes
-- ----------------------------------------------------------------------------
IF EXISTS (
    SELECT 1 FROM sys.triggers t
    JOIN sys.tables tbl ON t.parent_id = tbl.object_id
    JOIN sys.schemas s ON tbl.schema_id = s.schema_id
    WHERE s.name = 'master' AND tbl.name = 'notification_routes'
      AND t.name = 'TR_notification_routes_audit'
)
    DROP TRIGGER master.TR_notification_routes_audit;
GO

CREATE TRIGGER master.TR_notification_routes_audit
ON master.notification_routes
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            'master', 'notification_routes',
            CAST(i.route_id AS NVARCHAR(40)),
            'INSERT',
            'tabla+rol+sla',
            NULL,
            CONCAT('tabla=', i.master_table_name,
                   '|rol=', i.responsible_role_code,
                   '|sla_min=', i.sla_minutes),
            NULL, NULL
        FROM inserted i;
    END

    IF EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            'master', 'notification_routes',
            CAST(i.route_id AS NVARCHAR(40)),
            'UPDATE',
            'ruta_notificacion',
            CONCAT('tabla=', d.master_table_name,
                   '|rol=', d.responsible_role_code,
                   '|sla_min=', d.sla_minutes,
                   '|escalacion=', ISNULL(d.escalation_role_code, 'ninguna')),
            CONCAT('tabla=', i.master_table_name,
                   '|rol=', i.responsible_role_code,
                   '|sla_min=', i.sla_minutes,
                   '|escalacion=', ISNULL(i.escalation_role_code, 'ninguna')),
            NULL, NULL
        FROM inserted i
        JOIN deleted d ON d.route_id = i.route_id;
    END

    IF NOT EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            'master', 'notification_routes',
            CAST(d.route_id AS NVARCHAR(40)),
            'DELETE',
            'tabla+rol',
            CONCAT(d.master_table_name, '|', d.responsible_role_code),
            NULL,
            NULL, NULL
        FROM deleted d;
    END
END;
GO

PRINT '[V001] Trigger master.TR_notification_routes_audit creado.';
GO

-- ----------------------------------------------------------------------------
-- 9f. Trigger auditoría master.master_data_requests
-- ----------------------------------------------------------------------------
IF EXISTS (
    SELECT 1 FROM sys.triggers t
    JOIN sys.tables tbl ON t.parent_id = tbl.object_id
    JOIN sys.schemas s ON tbl.schema_id = s.schema_id
    WHERE s.name = 'master' AND tbl.name = 'master_data_requests'
      AND t.name = 'TR_master_data_requests_audit'
)
    DROP TRIGGER master.TR_master_data_requests_audit;
GO

CREATE TRIGGER master.TR_master_data_requests_audit
ON master.master_data_requests
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            'master', 'master_data_requests',
            CAST(i.request_id AS NVARCHAR(40)),
            'INSERT',
            'tabla+status',
            NULL,
            CONCAT('tabla=', i.master_table_name,
                   '|valor=', ISNULL(i.requested_value, '(sin valor)'),
                   '|status=', i.status),
            i.requested_by, NULL
        FROM inserted i;
    END

    IF EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            'master', 'master_data_requests',
            CAST(i.request_id AS NVARCHAR(40)),
            'UPDATE',
            'status',
            CONCAT('status=', d.status,
                   '|assigned_to=', CAST(ISNULL(d.assigned_to, CAST('' AS UNIQUEIDENTIFIER)) AS NVARCHAR(40))),
            CONCAT('status=', i.status,
                   '|assigned_to=', CAST(ISNULL(i.assigned_to, CAST('' AS UNIQUEIDENTIFIER)) AS NVARCHAR(40))),
            i.requested_by, NULL
        FROM inserted i
        JOIN deleted d ON d.request_id = i.request_id;
    END

    IF NOT EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            'master', 'master_data_requests',
            CAST(d.request_id AS NVARCHAR(40)),
            'DELETE',
            'tabla+status',
            CONCAT(d.master_table_name, '|', d.status),
            NULL,
            NULL, NULL
        FROM deleted d;
    END
END;
GO

PRINT '[V001] Trigger master.TR_master_data_requests_audit creado.';
GO

-- =============================================================================
-- BLOQUE 10: Verificación final del UP
-- Debe devolver exactamente 6 filas. Si devuelve menos, algo falló.
-- =============================================================================
PRINT '=== Verificación final: tablas en schema master ===';

SELECT
    s.name AS schema_name,
    t.name AS table_name,
    t.create_date
FROM sys.tables t
JOIN sys.schemas s ON t.schema_id = s.schema_id
WHERE s.name = 'master'
  AND t.name IN (
    'item_categories',
    'manufacturers',
    'code_translations',
    'notification_routes',
    'master_data_requests',
    'code_position_rules'
  )
ORDER BY t.name;
-- ↑ Debe devolver 6 filas para confirmar éxito

PRINT '=== PaverOS V001 Sprint 1.1 completado. Ejecutar SEED a continuación. ===';
GO
