/*
 * Migración 112 — Recambios V6.4 Smart-Coding
 * =============================================
 * Formato codificación: POS{nn}-00-{TROQUEL}
 *   Ejemplo: POS01-00-M2206 = Posición 01 del troquel M-2206
 *
 * Tablas:
 *   maintenance.spare_part_inventory  — Maestro de recambios por troquel+posición
 *   maintenance.spare_part_movements  — Historial de entradas/salidas con OT obligatoria en salidas
 *
 * Filosofía "Input Zero": las salidas se vincularán a OT de GMAO para cierre automático futuro.
 */

-- =============================================================================
-- 1. TABLA MAESTRO DE RECAMBIOS
-- =============================================================================
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES
               WHERE TABLE_SCHEMA = 'maintenance' AND TABLE_NAME = 'spare_part_inventory')
BEGIN
    CREATE TABLE maintenance.spare_part_inventory (
        id                  UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        -- Smart-Coding V6.4: POS{nn}-00-{troquel}
        spare_code          NVARCHAR(50)     NOT NULL,
        die_id              UNIQUEIDENTIFIER NOT NULL,
        position_number     INT              NOT NULL,  -- 1, 2, 3...
        description         NVARCHAR(200)    NULL,
        current_stock       INT              NOT NULL DEFAULT 0,
        min_stock           INT              NOT NULL DEFAULT 1,
        unit                NVARCHAR(20)     NOT NULL DEFAULT 'ud',
        location            NVARCHAR(100)    NULL,      -- Ubicación física almacén
        is_active           BIT              NOT NULL DEFAULT 1,
        company_id          INT              NOT NULL DEFAULT 1,
        created_at          DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),
        updated_at          DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),

        CONSTRAINT PK_spare_part_inventory PRIMARY KEY (id),
        CONSTRAINT UQ_spare_code UNIQUE (spare_code),
        CONSTRAINT FK_spare_part_die FOREIGN KEY (die_id) REFERENCES engineering.dies(id),
        CONSTRAINT CK_spare_position_number CHECK (position_number > 0),
        CONSTRAINT CK_spare_current_stock CHECK (current_stock >= 0),
        CONSTRAINT CK_spare_min_stock CHECK (min_stock >= 0)
    );

    CREATE INDEX IX_spare_part_die ON maintenance.spare_part_inventory(die_id);
    CREATE INDEX IX_spare_part_code ON maintenance.spare_part_inventory(spare_code);
    CREATE INDEX IX_spare_part_company ON maintenance.spare_part_inventory(company_id);

    PRINT '  [OK] maintenance.spare_part_inventory creada';
END
GO

-- =============================================================================
-- 2. TABLA DE MOVIMIENTOS (ENTRADAS/SALIDAS)
-- =============================================================================
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES
               WHERE TABLE_SCHEMA = 'maintenance' AND TABLE_NAME = 'spare_part_movements')
BEGIN
    CREATE TABLE maintenance.spare_part_movements (
        id                  UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
        spare_part_id       UNIQUEIDENTIFIER NOT NULL,
        movement_type       NVARCHAR(10)     NOT NULL,  -- 'ENTRY' o 'EXIT'
        quantity            INT              NOT NULL,
        wo_reference        NVARCHAR(50)     NULL,       -- Nº OT (OBLIGATORIO para EXIT)
        reason              NVARCHAR(500)    NULL,
        performed_by        NVARCHAR(100)    NULL,
        company_id          INT              NOT NULL DEFAULT 1,
        created_at          DATETIME2        NOT NULL DEFAULT SYSUTCDATETIME(),

        CONSTRAINT PK_spare_part_movements PRIMARY KEY (id),
        CONSTRAINT FK_spare_movement_part FOREIGN KEY (spare_part_id) REFERENCES maintenance.spare_part_inventory(id),
        CONSTRAINT CK_movement_type CHECK (movement_type IN ('ENTRY', 'EXIT')),
        CONSTRAINT CK_movement_quantity CHECK (quantity > 0),
        -- OT obligatoria para salidas (EXIT)
        CONSTRAINT CK_exit_requires_wo CHECK (
            movement_type = 'ENTRY' OR wo_reference IS NOT NULL
        )
    );

    CREATE INDEX IX_spare_movement_part ON maintenance.spare_part_movements(spare_part_id);
    CREATE INDEX IX_spare_movement_type ON maintenance.spare_part_movements(movement_type);
    CREATE INDEX IX_spare_movement_wo ON maintenance.spare_part_movements(wo_reference);
    CREATE INDEX IX_spare_movement_date ON maintenance.spare_part_movements(created_at DESC);

    PRINT '  [OK] maintenance.spare_part_movements creada';
END
GO

-- =============================================================================
-- 3. SP: Generar spare_code V6.4
-- =============================================================================
IF OBJECT_ID('maintenance.sp_generate_spare_code', 'P') IS NOT NULL
    DROP PROCEDURE maintenance.sp_generate_spare_code;
GO

CREATE PROCEDURE maintenance.sp_generate_spare_code
    @die_id        UNIQUEIDENTIFIER,
    @position_num  INT,
    @spare_code    NVARCHAR(50) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @die_number NVARCHAR(50);

    SELECT @die_number = die_number FROM engineering.dies WHERE id = @die_id;

    IF @die_number IS NULL
    BEGIN
        RAISERROR('Troquel no encontrado', 16, 1);
        RETURN;
    END

    -- Quitar guión del die_number para formato compacto: M-2206 → M2206
    SET @die_number = REPLACE(@die_number, '-', '');

    -- Formato: POS01-00-M2206
    SET @spare_code = 'POS' + RIGHT('00' + CAST(@position_num AS VARCHAR(2)), 2)
                      + '-00-' + @die_number;
END
GO

PRINT '  [OK] maintenance.sp_generate_spare_code creado';
GO

-- =============================================================================
-- 4. TRIGGER: Actualizar stock tras movimiento
-- =============================================================================
IF EXISTS (SELECT 1 FROM sys.triggers WHERE name = 'trg_spare_movement_update_stock'
           AND parent_id = OBJECT_ID('maintenance.spare_part_movements'))
    DROP TRIGGER maintenance.trg_spare_movement_update_stock;
GO

CREATE TRIGGER maintenance.trg_spare_movement_update_stock
ON maintenance.spare_part_movements
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    -- Actualizar stock: +quantity para ENTRY, -quantity para EXIT
    UPDATE spi
    SET spi.current_stock = spi.current_stock
        + CASE WHEN i.movement_type = 'ENTRY' THEN i.quantity ELSE -i.quantity END,
        spi.updated_at = SYSUTCDATETIME()
    FROM maintenance.spare_part_inventory spi
    INNER JOIN inserted i ON i.spare_part_id = spi.id;
END
GO

PRINT '  [OK] trg_spare_movement_update_stock creado';
GO

-- =============================================================================
-- 5. VISTA: Resumen recambios con datos de troquel
-- =============================================================================
IF OBJECT_ID('maintenance.v_spare_parts_summary', 'V') IS NOT NULL
    DROP VIEW maintenance.v_spare_parts_summary;
GO

CREATE VIEW maintenance.v_spare_parts_summary
AS
SELECT
    spi.id,
    spi.spare_code,
    spi.die_id,
    d.die_number,
    spi.position_number,
    spi.description,
    spi.current_stock,
    spi.min_stock,
    spi.unit,
    spi.location,
    spi.is_active,
    spi.company_id,
    spi.created_at,
    spi.updated_at,
    CASE
        WHEN spi.current_stock <= 0 THEN 'AGOTADO'
        WHEN spi.current_stock < spi.min_stock THEN 'BAJO'
        ELSE 'OK'
    END AS stock_status,
    (SELECT COUNT(*) FROM maintenance.spare_part_movements m WHERE m.spare_part_id = spi.id) AS total_movements,
    (SELECT MAX(m.created_at) FROM maintenance.spare_part_movements m WHERE m.spare_part_id = spi.id) AS last_movement_at
FROM maintenance.spare_part_inventory spi
JOIN engineering.dies d ON d.id = spi.die_id;
GO

PRINT '  [OK] maintenance.v_spare_parts_summary creada';
GO

-- =============================================================================
-- 6. SEED DATA — Recambios de ejemplo con codificación V6.4
-- =============================================================================
DECLARE @die_m2206 UNIQUEIDENTIFIER, @die_m2303 UNIQUEIDENTIFIER, @die_m2401 UNIQUEIDENTIFIER;

-- Buscar troqueles existentes (tomar los 3 primeros)
SELECT TOP 1 @die_m2206 = id FROM engineering.dies ORDER BY die_number;
SELECT TOP 1 @die_m2303 = id FROM engineering.dies WHERE id != @die_m2206 ORDER BY die_number;
SELECT TOP 1 @die_m2401 = id FROM engineering.dies WHERE id NOT IN (@die_m2206, @die_m2303) ORDER BY die_number;

IF @die_m2206 IS NOT NULL AND NOT EXISTS (SELECT 1 FROM maintenance.spare_part_inventory WHERE spare_code LIKE 'POS%')
BEGIN
    DECLARE @code1 NVARCHAR(50), @code2 NVARCHAR(50), @code3 NVARCHAR(50),
            @code4 NVARCHAR(50), @code5 NVARCHAR(50), @code6 NVARCHAR(50);

    -- Generar códigos V6.4
    EXEC maintenance.sp_generate_spare_code @die_m2206, 1, @code1 OUTPUT;
    EXEC maintenance.sp_generate_spare_code @die_m2206, 2, @code1 OUTPUT;
    EXEC maintenance.sp_generate_spare_code @die_m2206, 3, @code1 OUTPUT;

    -- Obtener die_numbers para construir códigos manualmente (más fiable para seed)
    DECLARE @dn1 NVARCHAR(50), @dn2 NVARCHAR(50), @dn3 NVARCHAR(50);
    SELECT @dn1 = REPLACE(die_number, '-', '') FROM engineering.dies WHERE id = @die_m2206;
    SELECT @dn2 = REPLACE(die_number, '-', '') FROM engineering.dies WHERE id = @die_m2303;
    SELECT @dn3 = REPLACE(die_number, '-', '') FROM engineering.dies WHERE id = @die_m2401;

    -- Troquel 1: 3 posiciones
    INSERT INTO maintenance.spare_part_inventory (die_id, position_number, spare_code, description, current_stock, min_stock, unit, location)
    VALUES
        (@die_m2206, 1, 'POS01-00-' + @dn1, 'Punzón principal', 5, 2, 'ud', 'Almacén A - Estante 1'),
        (@die_m2206, 2, 'POS02-00-' + @dn1, 'Matriz inferior', 3, 1, 'ud', 'Almacén A - Estante 1'),
        (@die_m2206, 3, 'POS03-00-' + @dn1, 'Guía lateral', 8, 3, 'ud', 'Almacén A - Estante 2');

    -- Troquel 2: 2 posiciones (si existe)
    IF @die_m2303 IS NOT NULL
    BEGIN
        INSERT INTO maintenance.spare_part_inventory (die_id, position_number, spare_code, description, current_stock, min_stock, unit, location)
        VALUES
            (@die_m2303, 1, 'POS01-00-' + @dn2, 'Punzón principal', 2, 2, 'ud', 'Almacén A - Estante 3'),
            (@die_m2303, 2, 'POS02-00-' + @dn2, 'Sufridera', 0, 1, 'ud', 'Almacén B - Estante 1');
    END

    -- Troquel 3: 2 posiciones (si existe)
    IF @die_m2401 IS NOT NULL
    BEGIN
        INSERT INTO maintenance.spare_part_inventory (die_id, position_number, spare_code, description, current_stock, min_stock, unit, location)
        VALUES
            (@die_m2401, 1, 'POS01-00-' + @dn3, 'Punzón corte', 10, 3, 'ud', 'Almacén B - Estante 2'),
            (@die_m2401, 2, 'POS02-00-' + @dn3, 'Piloto centrador', 6, 2, 'ud', 'Almacén B - Estante 2');
    END

    PRINT '  [OK] Seed data recambios V6.4 insertado';
END
ELSE
BEGIN
    PRINT '  [SKIP] Seed data ya existe o no hay troqueles';
END
GO

PRINT '=== Migración 112 — Recambios V6.4 Smart-Coding COMPLETADA ===';
GO
