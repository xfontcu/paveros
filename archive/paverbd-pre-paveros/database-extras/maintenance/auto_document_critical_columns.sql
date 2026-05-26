-- Auto-documentar columnas críticas con descripciones por convención
-- Cierra obsesiones #1 Arquitecto BD + #14 Documentación Técnica
-- Estrategia: aplicar descripciones a columnas con nombres reconocibles que aún no
-- tienen MS_Description, basándose en patrones de nomenclatura.

SET NOCOUNT ON;
USE PaverBD;
GO

PRINT '=== Auto-documentación columnas críticas ===';
GO

-- Catálogo de descripciones por nombre de columna (genérico)
DECLARE @descriptions TABLE (col_name SYSNAME, description NVARCHAR(2000));
INSERT INTO @descriptions VALUES
    -- IDs estructurales
    ('id',                      N'Identificador único de la fila (UUID UNIQUEIDENTIFIER o INT IDENTITY según tabla)'),
    ('company_id',              N'FK a box00_adn.companies. Clave de aislamiento RLS multi-empresa (V263c-V263d: UUID en toda la BD)'),
    ('staff_id',                N'FK a box00_adn.staff. Identifica al empleado responsable o creador'),
    ('department_id',           N'FK a box00_adn.departments. Departamento al que pertenece la entidad'),
    ('user_id',                 N'FK al usuario autenticable (dome_iam.users / auth.users)'),
    ('operator_id',             N'FK a box00_adn.staff. Operario de planta vinculado'),
    ('supervisor_id',           N'FK a box00_adn.staff con rol supervisor (security_level >= 3)'),
    ('machine_id',              N'FK a master.machines. Activo industrial productivo'),
    ('die_id',                  N'FK a engineering.dies. Troquel de estampación'),
    ('component_def_id',        N'FK a engineering.die_components. Definición catálogo (NO instancia física)'),
    ('component_id',            N'FK a engineering.component_instances o die_components según contexto'),
    ('material_id',             N'FK a master.materials. Material catalogado (acero D2, carburo, etc.)'),
    ('material_lot_id',         N'FK a materials.material_lots. Lote concreto trazable (V228)'),
    ('coating_id',              N'FK a master.coatings. Recubrimiento (TiN, AlCrN, DLC...)'),
    ('supplier_id',             N'FK a master.suppliers. Proveedor homologado'),
    ('customer_id',             N'FK a commercial.customers. Cliente final'),
    ('location_id',             N'FK a master.locations o logistics.warehouse_locations'),
    ('work_order_id',           N'FK a maintenance.work_orders. OT de mantenimiento'),
    ('manufacturing_order_id', N'FK a maintenance.manufacturing_orders. OF de producción (OF-YYYY-NNNNN)'),
    ('session_id',              N'FK a production.operator_machine_sessions o ID sesión genérica (login)'),
    ('phase_id',                N'FK a manufacturing_phase_types o of_component_phases según contexto'),
    ('role_id',                 N'FK a dome_iam.roles'),
    ('permission_id',           N'FK a dome_iam.permissions'),

    -- Timestamps estándar (sin trigger temporal SQL)
    ('created_at',              N'Timestamp UTC de creación de la fila (DEFAULT SYSUTCDATETIME())'),
    ('modified_at',             N'Timestamp UTC de última modificación. Actualizado por trigger trg_*_modified_at'),
    ('updated_at',              N'Timestamp UTC última actualización (variante histórica de modified_at)'),
    ('deleted_at',              N'Timestamp UTC de soft-delete. NULL = activo, no NULL = eliminado lógico'),
    ('started_at',              N'Timestamp UTC de inicio del proceso/sesión'),
    ('ended_at',                N'Timestamp UTC de fin del proceso/sesión. NULL = en curso'),
    ('completed_at',            N'Timestamp UTC de completion final'),
    ('approved_at',             N'Timestamp UTC de aprobación L4+'),
    ('rejected_at',             N'Timestamp UTC de rechazo'),
    ('valid_from',              N'Inicio del periodo de validez (DATE)'),
    ('valid_to',                N'Fin del periodo de validez (DATE). NULL = sin caducidad'),
    ('next_due_at',             N'Próxima fecha de ejecución/revisión'),
    ('last_executed_at',        N'Última ejecución/check'),

    -- Audit
    ('created_by',              N'FK al user que creó la fila (auth.users.id)'),
    ('modified_by',             N'FK al user de última modificación'),
    ('approved_by',             N'FK al user que aprobó'),
    ('rejected_by',             N'FK al user que rechazó'),
    ('deleted_by',              N'FK al user que hizo soft-delete'),

    -- Estado y banderas
    ('is_active',               N'Soft-delete flag. 1 = activo, 0 = inactivo (NO se elimina físicamente)'),
    ('is_primary',              N'Flag de elemento principal en una colección (1 = primary, 0 = secondary)'),
    ('is_headquarters',         N'Solo en box00_adn.companies: 1 = grupo holding, 0 = empresa operativa'),
    ('status',                  N'Estado workflow textual. Valores válidos definidos en CHECK constraint por tabla'),
    ('severity',                N'Severidad: critical | high | medium | low (definido en CHECK)'),
    ('priority',                N'Prioridad numérica: 1=highest, 10=lowest'),

    -- Codes
    ('code',                    N'Código corto único e inmutable. Formato según tabla'),
    ('tax_id',                  N'NIF/CIF/VAT number. Solo en companies/suppliers. Encriptado AES-256 si PII'),
    ('serial_number',           N'Número de serie del fabricante (máquinas, instrumentos)'),
    ('asset_code',              N'Código activo industrial. Único por empresa'),
    ('die_number',              N'Identificador troquel inmutable. Formato M-NNNN. Origin: engineering.dies'),

    -- Métricas estándar
    ('quantity',                N'Cantidad numérica. Unidad definida en columna unit_of_measure si existe'),
    ('amount_eur',              N'Monto en euros. Precisión decimal según tabla'),
    ('amount',                  N'Monto/cantidad genérica. Ver columna currency_code si presente'),
    ('cost_eur',                N'Coste en euros'),
    ('price_eur',               N'Precio en euros'),

    -- Hash / criptografía
    ('hash',                    N'Hash SHA-256 hex (64 chars). Append-only / tamper-evident'),
    ('current_hash',            N'Hash actual del registro (parte de la cadena tamper-evident)'),
    ('prev_hash',               N'Hash del registro anterior en la cadena. Verifica integridad'),
    ('checksum',                N'Checksum SHA-256 del payload completo'),
    ('signature',               N'Firma digital del registro (HMAC o RSA)'),

    -- IP/Network
    ('ip_address',              N'Dirección IPv4/IPv6 de origen (45 chars max)'),
    ('user_agent',              N'User-Agent HTTP del cliente'),

    -- RLS
    ('cupula_scope_id',         N'FK a dome_core.cupula_scopes. Ámbito de gobernanza (empresa/departamento)');

DECLARE @docs_added INT = 0;
DECLARE @col_name SYSNAME, @desc NVARCHAR(2000);

DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
    SELECT col_name, description FROM @descriptions;

OPEN cur;
FETCH NEXT FROM cur INTO @col_name, @desc;

WHILE @@FETCH_STATUS = 0
BEGIN
    -- Aplicar a todas las columnas con ese nombre que NO tengan MS_Description aún
    DECLARE @sch SYSNAME, @tbl SYSNAME;
    DECLARE sub CURSOR LOCAL FAST_FORWARD FOR
        SELECT s.name, t.name
        FROM sys.columns c
        JOIN sys.tables t ON c.object_id = t.object_id
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE c.name = @col_name
          AND s.name NOT IN ('sys','INFORMATION_SCHEMA')
          AND NOT EXISTS (
              SELECT 1 FROM sys.extended_properties ep
              WHERE ep.major_id = c.object_id
                AND ep.minor_id = c.column_id
                AND ep.name = 'MS_Description'
          );

    OPEN sub;
    FETCH NEXT FROM sub INTO @sch, @tbl;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        BEGIN TRY
            EXEC dbo.sp_document_column @schema=@sch, @table=@tbl, @column=@col_name, @description=@desc;
            SET @docs_added = @docs_added + 1;
        END TRY BEGIN CATCH
            -- Silenciar errores: algunas tablas pueden tener restricciones especiales
            PRINT 'SKIP ' + @sch + '.' + @tbl + '.' + @col_name + ': ' + LEFT(ERROR_MESSAGE(), 80);
        END CATCH
        FETCH NEXT FROM sub INTO @sch, @tbl;
    END
    CLOSE sub;
    DEALLOCATE sub;

    FETCH NEXT FROM cur INTO @col_name, @desc;
END
CLOSE cur;
DEALLOCATE cur;

PRINT '';
PRINT 'Columnas documentadas en esta pasada: ' + CAST(@docs_added AS VARCHAR);
GO

-- Cobertura final por schema
PRINT '';
PRINT '=== Cobertura tras auto-documentación ===';
EXEC dbo.sp_data_dictionary_coverage;
GO
