/*
════════════════════════════════════════════════════════════════════════════
  Migración 171 — Fix trigger audit i18n_overrides
════════════════════════════════════════════════════════════════════════════
  Bug detectado en Mig 169: trg_i18n_overrides_audit usa 'CREATE' como
  action_type, pero el CHECK de nexus.change_log solo acepta INSERT/UPDATE/DELETE.

  Causa: al guardar un override (doble-clic en label del sidebar), la INSERT
  dispara el trigger que intenta registrar 'CREATE' → CHECK CK__change_lo__actio__
  lo rechaza → 500 al usuario.

  Fix: reemplazar 'CREATE' por 'INSERT' en el bloque INSERT del trigger.
  Los bloques UPDATE/DELETE ya usan valores correctos.

  Protocolo 3 niveles: Opus corrige, Sonnet audita, Haiku testa.
════════════════════════════════════════════════════════════════════════════
*/
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

USE PaverBD;
GO

PRINT '[171] Fix trigger trg_i18n_overrides_audit — CREATE → INSERT';
GO

DROP TRIGGER IF EXISTS nexus.trg_i18n_overrides_audit;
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
        SELECT 'nexus', 'i18n_overrides', CAST(i.id AS NVARCHAR(40)), 'INSERT',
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

    -- DELETE (soft delete usa UPDATE, pero mantenemos completitud)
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
END;
GO

PRINT '[171] Trigger corregido ✓';
GO

-- Verificación
SELECT
    CASE WHEN OBJECT_ID('nexus.trg_i18n_overrides_audit') IS NOT NULL
         THEN '✓ Trigger existe'
         ELSE '✗ FALTA'
    END AS trigger_status;
GO
