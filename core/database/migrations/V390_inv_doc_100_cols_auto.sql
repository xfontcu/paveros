/*
================================================================================
  PaverOS - Migracion V390 - INV-DOC-100 sub-batch 2: columnas auto-evidentes
================================================================================
  Numero:      V390
  Nombre:      inv_doc_100_cols_auto
  Fecha:       2026-05-20
  Autores:     Opus (patrones genericos) - hilo #15 autonomo
  ADR:         ADR-008 categoria F (documentacion 100% gate V278)

  Bug que resuelve:
    INV-DOC-100 (post-V389) - 211 columnas sin MS_Description.
    De las 211: 134 son auto-evidentes por patron (id, *_at, *_by, is_*, etc.)
    Las 77 restantes ("otros") quedan para V391 (sub-batch 3) con contexto dominio.

  Patrones cubiertos (cuenta orientativa pre-V390):
    -  2 'id'                  -> Identificador unico (PK)
    - 53 '*_id'                -> FK a tabla relacionada (derivada del nombre)
    - 41 '*_at'                -> Timestamp UTC de la accion derivada
    - 14 '*_by'                -> Staff/usuario que ejecuto la accion
    - 10 '*_code'              -> Codigo identificador (Zero-Typing master)
    -  6 '*_name'              -> Nombre descriptivo
    -  4 'is_*'                -> Flag booleano (1/0)
    -  3 '*_count'             -> Cantidad calculada
    -  1 '*_date'              -> Fecha (sin hora)

  Mecanismo:
    Cursor sobre sys.columns WHERE no tiene MS_Description.
    Para cada columna, deriva descripcion del patron de nombre.
    sp_addextendedproperty (no sp_update: solo si NO existe ya).

  Mini-dictamen Concilio:
    - Arquitecto BD: descripciones genericas validas para auditoria IATF basica
    - DPO: cualquier descripcion > sin descripcion, mejora postura compliance
    - QA: idempotente, solo afecta columnas sin doc (NOT EXISTS guard)
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

BEGIN TRY
    BEGIN TRANSACTION;

    PRINT '==> V390 inicio';

    -- Cursor sobre columnas sin documentacion
    DECLARE @sch SYSNAME, @tbl SYSNAME, @col SYSNAME, @desc NVARCHAR(2000);
    DECLARE @applied INT = 0, @skipped INT = 0;

    DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
    SELECT s.name, t.name, c.name
    FROM sys.columns c
    JOIN sys.tables  t ON c.object_id = t.object_id
    JOIN sys.schemas s ON t.schema_id = s.schema_id
    WHERE t.is_ms_shipped = 0
      AND NOT EXISTS (
            SELECT 1 FROM sys.extended_properties ep
            WHERE ep.major_id = c.object_id
              AND ep.minor_id = c.column_id
              AND ep.name     = 'MS_Description')
    ORDER BY s.name, t.name, c.column_id;

    OPEN cur;
    FETCH NEXT FROM cur INTO @sch, @tbl, @col;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        SET @desc = NULL;

        -- Patrones (orden importante: especifico antes que generico)
        IF @col = 'id'
            SET @desc = N'Identificador unico (PK uniqueidentifier).';

        ELSE IF @col = 'created_at'
            SET @desc = N'Timestamp UTC de creacion del registro.';
        ELSE IF @col IN ('modified_at','updated_at')
            SET @desc = N'Timestamp UTC de ultima modificacion del registro.';
        ELSE IF @col = 'deleted_at'
            SET @desc = N'Timestamp UTC de soft-delete (NULL si registro activo).';

        ELSE IF @col = 'created_by'
            SET @desc = N'Staff que creo el registro (FK box00_adn.staff.id).';
        ELSE IF @col IN ('modified_by','updated_by')
            SET @desc = N'Staff que modifico el registro por ultima vez (FK box00_adn.staff.id).';
        ELSE IF @col = 'deleted_by'
            SET @desc = N'Staff que ejecuto el soft-delete (FK box00_adn.staff.id).';
        ELSE IF @col = 'approved_by'
            SET @desc = N'Staff que aprobo el registro (FK box00_adn.staff.id). HITL: humano decide.';
        ELSE IF @col = 'assigned_by'
            SET @desc = N'Staff que realizo la asignacion (FK box00_adn.staff.id).';
        ELSE IF @col = 'tested_by'
            SET @desc = N'Usuario que ejecuto el test/verificacion.';

        ELSE IF @col = 'is_active'
            SET @desc = N'Flag soft-delete: 1 = registro activo, 0 = desactivado (preservado en historico).';
        ELSE IF @col = 'is_primary'
            SET @desc = N'Flag: 1 = registro principal entre los relacionados, 0 = secundario.';
        ELSE IF @col LIKE 'is_%'
            SET @desc = N'Flag booleano (1/0): ' + REPLACE(SUBSTRING(@col,4,200),'_',' ') + N'.';

        ELSE IF @col = 'company_id'
            SET @desc = N'FK a master.companies (Paver/Relem/Fontime). Base RLS multi-tenant.';
        ELSE IF @col = 'staff_id'
            SET @desc = N'FK a box00_adn.staff (empleado/usuario del sistema).';
        ELSE IF @col = 'role_id'
            SET @desc = N'FK a dome_iam.roles.';
        ELSE IF @col = 'permission_id'
            SET @desc = N'FK a dome_iam.permissions.';
        ELSE IF @col = 'department_id'
            SET @desc = N'FK a master.departments.';

        ELSE IF @col LIKE '%_id' AND @col NOT IN ('id')
        BEGIN
            DECLARE @ref NVARCHAR(200) = SUBSTRING(@col, 1, LEN(@col)-3);
            SET @desc = N'FK a la entidad ' + REPLACE(@ref,'_',' ') + N' relacionada.';
        END

        ELSE IF @col LIKE '%_at'
        BEGIN
            DECLARE @action NVARCHAR(200) = SUBSTRING(@col, 1, LEN(@col)-3);
            SET @desc = N'Timestamp UTC de ' + REPLACE(@action,'_',' ') + N'.';
        END

        ELSE IF @col LIKE '%_by'
        BEGIN
            DECLARE @action_by NVARCHAR(200) = SUBSTRING(@col, 1, LEN(@col)-3);
            SET @desc = N'Staff/usuario que ejecuto ' + REPLACE(@action_by,'_',' ') + N'.';
        END

        ELSE IF @col LIKE '%_code'
            SET @desc = N'Codigo identificador (Zero-Typing: seleccion de tabla maestra, no texto libre).';

        ELSE IF @col LIKE '%_name'
            SET @desc = N'Nombre descriptivo.';

        ELSE IF @col LIKE '%_count'
            SET @desc = N'Cantidad calculada (suma/contador denormalizado).';

        ELSE IF @col LIKE '%_date'
            SET @desc = N'Fecha (sin hora).';

        -- Si tenemos descripcion, aplicar
        IF @desc IS NOT NULL
        BEGIN
            EXEC sys.sp_addextendedproperty
                @name=N'MS_Description', @value=@desc,
                @level0type=N'SCHEMA', @level0name=@sch,
                @level1type=N'TABLE',  @level1name=@tbl,
                @level2type=N'COLUMN', @level2name=@col;
            SET @applied = @applied + 1;
        END
        ELSE
        BEGIN
            SET @skipped = @skipped + 1;
        END

        FETCH NEXT FROM cur INTO @sch, @tbl, @col;
    END
    CLOSE cur; DEALLOCATE cur;

    PRINT '   [OK] Columnas documentadas: ' + CAST(@applied AS VARCHAR(10));
    PRINT '   [INFO] Columnas sin patron (esperan V391 sub-batch 3): ' + CAST(@skipped AS VARCHAR(10));

    -- Recuento post-V390
    DECLARE @restantes INT;
    SELECT @restantes = COUNT(*)
    FROM sys.columns c
    JOIN sys.tables  t ON c.object_id = t.object_id
    JOIN sys.schemas s ON t.schema_id = s.schema_id
    WHERE t.is_ms_shipped = 0
      AND NOT EXISTS (
            SELECT 1 FROM sys.extended_properties ep
            WHERE ep.major_id = c.object_id
              AND ep.minor_id = c.column_id
              AND ep.name     = 'MS_Description');

    PRINT '   [INFO] Columnas sin MS_Description tras V390: ' + CAST(@restantes AS VARCHAR(10));

    -- Registrar V390
    IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE script_name LIKE 'V390%')
    BEGIN
        INSERT INTO dbo.migration_history
            (version, script_name, applied_by, applied_at, success, checksum)
        VALUES
            ('390',
             'V390_inv_doc_100_cols_auto.sql',
             SYSTEM_USER,
             SYSDATETIME(),
             1,
             CONVERT(VARCHAR(64), HASHBYTES('SHA2_256', 'V390_inv_doc_100_cols_auto_2026-05-20'), 2));
        PRINT '   [OK] Registrada en migration_history';
    END
    ELSE PRINT '   [SKIP] V390 ya registrada';

    COMMIT TRANSACTION;
    PRINT '';
    PRINT '==> V390 COMPLETADA';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '';
    PRINT '==> V390 FALLIDA. Error: ' + ERROR_MESSAGE();
    THROW;
END CATCH;
GO
