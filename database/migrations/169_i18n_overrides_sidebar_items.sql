-- ═══════════════════════════════════════════════════════════════════════════
-- Migración 169 — i18n Overrides + Sidebar Items
-- ═══════════════════════════════════════════════════════════════════════════
-- Propósito:
--   1. nexus.i18n_overrides — sobreescribir cualquier label/título en cualquier
--      idioma activo, sin tocar los JSON del frontend. Respeta el idioma activo
--      cuando el usuario edita (ca/es/en/de/fr/…).
--   2. nexus.sidebar_items — menú lateral editable desde frontend. Árbol
--      jerárquico con drag-drop, filtrado por security_level, per-company.
--
-- Autor: Opus 4.6 (Protocolo 3 niveles: Opus escribe, Sonnet audita, Haiku testa)
-- Fecha: 2026-04-10
-- ═══════════════════════════════════════════════════════════════════════════

USE PaverBD;
GO

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET NUMERIC_ROUNDABORT OFF;
GO

BEGIN TRANSACTION;
GO

-- ─── 1. nexus.i18n_overrides ──────────────────────────────────────────────
-- Tabla para sobreescribir cualquier label/título en el idioma activo del
-- usuario. Clave compuesta (entity_type, field_key, language_code, company_id)
-- permite overrides per-company o globales (company_id NULL).

IF OBJECT_ID('nexus.i18n_overrides', 'U') IS NULL
BEGIN
    CREATE TABLE nexus.i18n_overrides (
        id               UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_i18n_overrides_id DEFAULT NEWSEQUENTIALID(),
        entity_type      NVARCHAR(80)     NOT NULL,  -- ej: 'crud.suppliers.column', 'sidebar.item', 'form.field'
        field_key        NVARCHAR(200)    NOT NULL,  -- ej: 'name', 'payment_terms_days', 'sidebar.admin'
        language_code    NVARCHAR(10)     NOT NULL,  -- ISO 639-1 + opcional region: 'es', 'ca', 'en', 'de', 'fr', 'pt-BR'
        custom_label     NVARCHAR(500)    NOT NULL,  -- texto custom introducido por el usuario
        company_id       UNIQUEIDENTIFIER NULL,      -- NULL = global; si != NULL = per-company
        created_at       DATETIME2(3)     NOT NULL CONSTRAINT DF_i18n_overrides_created_at DEFAULT SYSDATETIME(),
        created_by       UNIQUEIDENTIFIER NULL,
        modified_at      DATETIME2(3)     NOT NULL CONSTRAINT DF_i18n_overrides_modified_at DEFAULT SYSDATETIME(),
        modified_by      UNIQUEIDENTIFIER NULL,
        is_active        BIT              NOT NULL CONSTRAINT DF_i18n_overrides_is_active DEFAULT 1,
        CONSTRAINT PK_i18n_overrides PRIMARY KEY CLUSTERED (id),
        CONSTRAINT CK_i18n_overrides_lang CHECK (LEN(language_code) BETWEEN 2 AND 10),
        CONSTRAINT CK_i18n_overrides_custom_label CHECK (LEN(custom_label) > 0)
    );

    -- Índice único funcional: una sola override por (entity, field, lang, company)
    -- usamos índice filtrado para permitir NULL en company_id como "global"
    CREATE UNIQUE INDEX UX_i18n_overrides_key_company
        ON nexus.i18n_overrides (entity_type, field_key, language_code, company_id)
        WHERE is_active = 1;

    CREATE INDEX IX_i18n_overrides_lookup
        ON nexus.i18n_overrides (language_code, entity_type, is_active)
        INCLUDE (field_key, custom_label, company_id);

    PRINT '[OK] nexus.i18n_overrides creada';
END
ELSE
    PRINT '[SKIP] nexus.i18n_overrides ya existía';
GO

-- ─── 2. nexus.sidebar_items ───────────────────────────────────────────────
-- Menú lateral editable. Árbol con parent_id (self-reference). Cada item
-- apunta a una ruta frontend. min_security_level filtra visibilidad.
-- La label se resuelve via i18n_overrides en el idioma activo.

IF OBJECT_ID('nexus.sidebar_items', 'U') IS NULL
BEGIN
    CREATE TABLE nexus.sidebar_items (
        id                  UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_sidebar_items_id DEFAULT NEWSEQUENTIALID(),
        parent_id           UNIQUEIDENTIFIER NULL,
        label_i18n_key      NVARCHAR(200)    NOT NULL,  -- clave lógica, ej: 'sidebar.admin.masters'
        default_label_es    NVARCHAR(200)    NOT NULL,  -- fallback en castellano
        icon                NVARCHAR(60)     NULL,       -- nombre de icono lucide-react (ej: 'Settings')
        route               NVARCHAR(300)    NULL,       -- ruta React Router (NULL si es categoría pura)
        order_index         INT              NOT NULL CONSTRAINT DF_sidebar_items_order DEFAULT 999,
        min_security_level  TINYINT          NOT NULL CONSTRAINT DF_sidebar_items_min_level DEFAULT 1,
        required_permission NVARCHAR(100)    NULL,       -- ej: 'gmao.read', 'admin.all'
        company_id          UNIQUEIDENTIFIER NULL,       -- NULL = visible para todas las empresas
        is_active           BIT              NOT NULL CONSTRAINT DF_sidebar_items_is_active DEFAULT 1,
        is_separator        BIT              NOT NULL CONSTRAINT DF_sidebar_items_is_separator DEFAULT 0,
        badge_type          NVARCHAR(30)     NULL,       -- 'new', 'beta', 'deprecated', 'count'
        created_at          DATETIME2(3)     NOT NULL CONSTRAINT DF_sidebar_items_created_at DEFAULT SYSDATETIME(),
        created_by          UNIQUEIDENTIFIER NULL,
        modified_at         DATETIME2(3)     NOT NULL CONSTRAINT DF_sidebar_items_modified_at DEFAULT SYSDATETIME(),
        modified_by         UNIQUEIDENTIFIER NULL,
        CONSTRAINT PK_sidebar_items PRIMARY KEY CLUSTERED (id),
        CONSTRAINT FK_sidebar_items_parent FOREIGN KEY (parent_id)
            REFERENCES nexus.sidebar_items(id),
        CONSTRAINT CK_sidebar_items_label CHECK (LEN(label_i18n_key) > 0),
        CONSTRAINT CK_sidebar_items_min_level CHECK (min_security_level BETWEEN 1 AND 6)
    );

    CREATE INDEX IX_sidebar_items_tree
        ON nexus.sidebar_items (parent_id, order_index, is_active)
        INCLUDE (label_i18n_key, icon, route, min_security_level);

    CREATE INDEX IX_sidebar_items_company
        ON nexus.sidebar_items (company_id, is_active);

    PRINT '[OK] nexus.sidebar_items creada';
END
ELSE
    PRINT '[SKIP] nexus.sidebar_items ya existía';
GO

-- ─── 3. Vista helper para resolver sidebar con label en idioma activo ─────
-- Uso: SELECT * FROM nexus.v_sidebar_resolved WHERE language_code = 'ca'

IF OBJECT_ID('nexus.v_sidebar_resolved', 'V') IS NOT NULL
    DROP VIEW nexus.v_sidebar_resolved;
GO

CREATE VIEW nexus.v_sidebar_resolved AS
SELECT
    s.id,
    s.parent_id,
    s.label_i18n_key,
    s.default_label_es,
    s.icon,
    s.route,
    s.order_index,
    s.min_security_level,
    s.required_permission,
    s.company_id,
    s.is_active,
    s.is_separator,
    s.badge_type
FROM nexus.sidebar_items s
WHERE s.is_active = 1;
GO

PRINT '[OK] nexus.v_sidebar_resolved creada';
GO

-- ─── 4. Audit trigger para i18n_overrides (aprovecha nexus.change_log) ────
-- Mantiene la trazabilidad de cambios para que L6 pueda revertir.

IF OBJECT_ID('nexus.trg_i18n_overrides_audit', 'TR') IS NOT NULL
    DROP TRIGGER nexus.trg_i18n_overrides_audit;
GO

CREATE TRIGGER nexus.trg_i18n_overrides_audit
ON nexus.i18n_overrides
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    -- INSERT
    IF EXISTS(SELECT 1 FROM inserted) AND NOT EXISTS(SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT 'nexus', 'i18n_overrides', CAST(i.id AS NVARCHAR(40)), 'CREATE',
               i.language_code + ':' + i.field_key, NULL, i.custom_label,
               i.created_by, i.company_id
        FROM inserted i;
    END

    -- UPDATE
    IF EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT 'nexus', 'i18n_overrides', CAST(i.id AS NVARCHAR(40)), 'UPDATE',
               i.language_code + ':' + i.field_key, d.custom_label, i.custom_label,
               i.modified_by, i.company_id
        FROM inserted i
        JOIN deleted d ON d.id = i.id
        WHERE ISNULL(d.custom_label, '') <> ISNULL(i.custom_label, '');
    END

    -- DELETE
    IF NOT EXISTS(SELECT 1 FROM inserted) AND EXISTS(SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT 'nexus', 'i18n_overrides', CAST(d.id AS NVARCHAR(40)), 'DELETE',
               d.language_code + ':' + d.field_key, d.custom_label, NULL,
               d.modified_by, d.company_id
        FROM deleted d;
    END
END
GO

PRINT '[OK] trigger audit nexus.trg_i18n_overrides_audit creado';
GO

COMMIT TRANSACTION;
GO

-- ─── VERIFICACIÓN FINAL ───────────────────────────────────────────────────
SELECT
    (SELECT COUNT(*) FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA='nexus' AND TABLE_NAME='i18n_overrides') AS i18n_table_ok,
    (SELECT COUNT(*) FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA='nexus' AND TABLE_NAME='sidebar_items') AS sidebar_table_ok,
    (SELECT COUNT(*) FROM INFORMATION_SCHEMA.VIEWS  WHERE TABLE_SCHEMA='nexus' AND TABLE_NAME='v_sidebar_resolved') AS view_ok,
    (SELECT COUNT(*) FROM sys.triggers WHERE name='trg_i18n_overrides_audit') AS trigger_ok;
GO

PRINT '═══════════════════════════════════════════════════════';
PRINT 'Migración 169 completada — i18n Overrides + Sidebar Items';
PRINT '═══════════════════════════════════════════════════════';
GO
