-- ============================================================================
-- MIGRATION V236: DEPARTAMENTOS — Nivel 1 de la Arquitectura Fractal
-- Date: 2026-05-09
-- Purpose: Crear la entidad DEPARTAMENTO que falta en el sistema y que es la
--          base del primer nivel fractal (Maquina/Operario -> DEPARTAMENTO ->
--          Empresa -> Hub Central).
--          Sin departamentos, no existe la "muneca rusa" que define la Biblia.
-- ============================================================================
-- HECHOS VERIFICADOS:
--   - box00_adn.companies.id es UNIQUEIDENTIFIER
--   - box00_adn.staff.department_id existe como UUID (sin FK aun)
--   - master.machines.department_id existe como UUID (sin FK aun)
--   - production.production_orders, maintenance.manufacturing_orders,
--     production.operator_machine_sessions estan PROTEGIDAS por DDL trigger
--     (ALTER TABLE bloqueado): los ALTER ADD se documentan como pre-requisito.
-- ============================================================================

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '============================================================================';
PRINT 'MIGRATION V236: DEPARTAMENTOS (Nivel 1 fractal)';
PRINT '============================================================================';
GO

-- ============================================================================
-- BLOQUE 1: CREATE TABLE master.departments
-- ============================================================================

BEGIN TRY
    IF OBJECT_ID('master.departments', 'U') IS NULL
    BEGIN
        CREATE TABLE master.departments (
            id                       UNIQUEIDENTIFIER NOT NULL CONSTRAINT DF_dept_id DEFAULT NEWSEQUENTIALID(),
            company_id               UNIQUEIDENTIFIER NOT NULL,
            department_code          NVARCHAR(20)     NOT NULL,
            department_name          NVARCHAR(200)    NOT NULL,
            department_type          NVARCHAR(50)     NOT NULL,
            parent_department_id     UNIQUEIDENTIFIER NULL,
            cost_center              NVARCHAR(50)     NULL,
            head_staff_id            UNIQUEIDENTIFIER NULL,
            description              NVARCHAR(1000)   NULL,
            is_active                BIT              NOT NULL CONSTRAINT DF_dept_active DEFAULT 1,
            created_at               DATETIME2        NOT NULL CONSTRAINT DF_dept_created DEFAULT SYSUTCDATETIME(),
            created_by               UNIQUEIDENTIFIER NULL,
            modified_at              DATETIME2        NOT NULL CONSTRAINT DF_dept_modified DEFAULT SYSUTCDATETIME(),
            modified_by              UNIQUEIDENTIFIER NULL,
            CONSTRAINT PK_departments PRIMARY KEY (id),
            CONSTRAINT FK_departments_company  FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id),
            CONSTRAINT FK_departments_parent   FOREIGN KEY (parent_department_id) REFERENCES master.departments(id),
            CONSTRAINT FK_departments_head     FOREIGN KEY (head_staff_id) REFERENCES box00_adn.staff(id),
            CONSTRAINT CK_departments_type CHECK (department_type IN (
                'produccion','calidad','compras','mantenimiento','rrhh','it',
                'logistica','ingenieria','comercial','finanzas','direccion',
                'soporte_tecnico','matriceria','gesim','ofertas'
            )),
            CONSTRAINT UQ_departments_company_code UNIQUE (company_id, department_code)
        );

        CREATE INDEX IX_departments_company ON master.departments(company_id) WHERE is_active = 1;
        CREATE INDEX IX_departments_type    ON master.departments(department_type) WHERE is_active = 1;

        PRINT '  [OK] Tabla master.departments creada con FKs e indices.';
    END
    ELSE
        PRINT '  [SKIP] master.departments ya existe.';
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Bloque 1: ' + ERROR_MESSAGE();
    THROW;
END CATCH
GO

-- ============================================================================
-- BLOQUE 2: SEED — Departamentos basicos por cada empresa existente
-- 14 departamentos por empresa (cubre arquitectura completa Paver/Fontime/Relem)
-- ============================================================================

BEGIN TRY
    DECLARE @cnt_inserted INT = 0;

    ;WITH base_departments AS (
        SELECT * FROM (VALUES
            ('PROD',    N'Produccion',                'produccion'),
            ('CAL',     N'Calidad',                   'calidad'),
            ('COMP',    N'Compras',                   'compras'),
            ('MNT',     N'Mantenimiento',             'mantenimiento'),
            ('RRHH',    N'Recursos Humanos',          'rrhh'),
            ('IT',      N'Tecnologia de Informacion', 'it'),
            ('LOG',     N'Logistica',                 'logistica'),
            ('ING',     N'Ingenieria',                'ingenieria'),
            ('COM',     N'Comercial',                 'comercial'),
            ('FIN',     N'Finanzas',                  'finanzas'),
            ('DIR',     N'Direccion',                 'direccion'),
            ('MTR',     N'Matriceria',                'matriceria'),
            ('GES',     N'GeSim',                     'gesim'),
            ('OFE',     N'Ofertas',                   'ofertas')
        ) AS t(department_code, department_name, department_type)
    )
    INSERT INTO master.departments (id, company_id, department_code, department_name, department_type)
    SELECT NEWID(), c.id, b.department_code, b.department_name, b.department_type
    FROM box00_adn.companies AS c
    CROSS JOIN base_departments AS b
    WHERE c.is_active = 1
      AND NOT EXISTS (
          SELECT 1 FROM master.departments d
          WHERE d.company_id = c.id AND d.department_code = b.department_code
      );

    SET @cnt_inserted = @@ROWCOUNT;
    PRINT '  [OK] Departamentos sembrados: ' + CAST(@cnt_inserted AS NVARCHAR(10));
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Bloque 2 SEED: ' + ERROR_MESSAGE();
    THROW;
END CATCH
GO

-- ============================================================================
-- BLOQUE 3: FKs en staff y machines (las columnas department_id ya existen)
-- ============================================================================

BEGIN TRY
    -- box00_adn.staff.department_id ya existe como UUID, anadir FK si falta
    IF NOT EXISTS (
        SELECT 1 FROM sys.foreign_keys
        WHERE name = 'FK_staff_department'
          AND parent_object_id = OBJECT_ID('box00_adn.staff')
    )
    BEGIN
        -- Si la tabla staff esta protegida por DDL trigger, esto puede fallar.
        -- Capturamos el error pero no relanzamos: la FK se puede crear despues
        -- ejecutando manualmente DISABLE/ENABLE TRIGGER.
        BEGIN TRY
            ALTER TABLE box00_adn.staff
                ADD CONSTRAINT FK_staff_department
                FOREIGN KEY (department_id) REFERENCES master.departments(id);
            PRINT '  [OK] FK box00_adn.staff -> departments creada.';
        END TRY
        BEGIN CATCH
            PRINT '  [WARN] FK staff.department_id no creada (DDL trigger?): ' + ERROR_MESSAGE();
            PRINT '         Ejecutar manualmente con DISABLE/ENABLE TRIGGER si necesario.';
        END CATCH
    END
    ELSE
        PRINT '  [SKIP] FK staff.department_id ya existe.';

    -- master.machines.department_id ya existe como UUID, anadir FK si falta
    IF NOT EXISTS (
        SELECT 1 FROM sys.foreign_keys
        WHERE name = 'FK_machines_department'
          AND parent_object_id = OBJECT_ID('master.machines')
    )
    BEGIN
        BEGIN TRY
            ALTER TABLE master.machines
                ADD CONSTRAINT FK_machines_department
                FOREIGN KEY (department_id) REFERENCES master.departments(id);
            PRINT '  [OK] FK master.machines -> departments creada.';
        END TRY
        BEGIN CATCH
            PRINT '  [WARN] FK machines.department_id no creada (DDL trigger?): ' + ERROR_MESSAGE();
            PRINT '         Ejecutar manualmente con DISABLE/ENABLE TRIGGER si necesario.';
        END CATCH
    END
    ELSE
        PRINT '  [SKIP] FK machines.department_id ya existe.';
END TRY
BEGIN CATCH
    PRINT '  [ERROR] Bloque 3: ' + ERROR_MESSAGE();
    THROW;
END CATCH
GO

-- ============================================================================
-- BLOQUE 4: Vista master.v_departments_by_company
-- ============================================================================

CREATE OR ALTER VIEW master.v_departments_by_company
AS
SELECT
    c.id                        AS company_id,
    c.name                      AS company_name,
    d.id                        AS department_id,
    d.department_code,
    d.department_name,
    d.department_type,
    d.parent_department_id,
    p.department_name           AS parent_department_name,
    s.first_name + N' ' + s.last_name AS head_name,
    d.cost_center,
    d.is_active
FROM master.departments AS d
INNER JOIN box00_adn.companies AS c ON c.id = d.company_id
LEFT JOIN master.departments AS p ON p.id = d.parent_department_id
LEFT JOIN box00_adn.staff AS s ON s.id = d.head_staff_id
WHERE d.is_active = 1;
GO

PRINT '  [OK] Vista master.v_departments_by_company creada.';
GO

-- ============================================================================
-- BLOQUE 5: Vista master.v_department_coverage
-- Cobertura: cuantas maquinas y operarios tiene cada departamento
-- ============================================================================

CREATE OR ALTER VIEW master.v_department_coverage
AS
SELECT
    c.id                                AS company_id,
    c.name                              AS company_name,
    d.id                                AS department_id,
    d.department_code,
    d.department_name,
    d.department_type,
    (SELECT COUNT(*) FROM master.machines m
        WHERE m.department_id = d.id AND m.is_active = 1)  AS machines_count,
    (SELECT COUNT(*) FROM box00_adn.staff s
        WHERE s.department_id = d.id AND s.is_active = 1)  AS staff_count
FROM master.departments AS d
INNER JOIN box00_adn.companies AS c ON c.id = d.company_id
WHERE d.is_active = 1;
GO

PRINT '  [OK] Vista master.v_department_coverage creada.';
GO

-- ============================================================================
-- BLOQUE 6: Auditoria del despliegue en maintenance.audit_ledger
-- ============================================================================

INSERT INTO maintenance.audit_ledger
    (table_name, record_id, action, new_values, performed_by, performed_at,
     company_id, is_active, created_at, modified_at)
SELECT
    'master.departments',
    d.id,
    'DEPARTMENT_INITIAL_SEED',
    CONCAT(N'{"company_id":"', CAST(d.company_id AS NVARCHAR(36)),
           N'","code":"', d.department_code,
           N'","type":"', d.department_type, N'"}'),
    CAST('00000000-0000-0000-0000-000000000000' AS UNIQUEIDENTIFIER),
    SYSUTCDATETIME(),
    d.company_id,
    1,
    SYSUTCDATETIME(),
    SYSUTCDATETIME()
FROM master.departments AS d
WHERE d.created_at >= DATEADD(MINUTE, -5, SYSUTCDATETIME());
GO

PRINT '  [OK] Auditoria del seed registrada en maintenance.audit_ledger.';
GO

-- ============================================================================
-- PRE-REQUISITO MANUAL — ALTERs sobre tablas protegidas por DDL trigger
-- Ejecutar despues de aplicar V236, con prefijo ! desde la sesion del usuario:
--
-- DISABLE TRIGGER trg_protect_critical_tables ON DATABASE;
--
-- ALTER TABLE production.production_orders ADD department_id UNIQUEIDENTIFIER NULL
--     CONSTRAINT FK_po_department FOREIGN KEY REFERENCES master.departments(id);
--
-- ALTER TABLE maintenance.manufacturing_orders ADD department_id UNIQUEIDENTIFIER NULL
--     CONSTRAINT FK_mo_department FOREIGN KEY REFERENCES master.departments(id);
--
-- ALTER TABLE production.operator_machine_sessions ADD department_id UNIQUEIDENTIFIER NULL
--     CONSTRAINT FK_oms_department FOREIGN KEY REFERENCES master.departments(id);
--
-- ENABLE TRIGGER trg_protect_critical_tables ON DATABASE;
-- ============================================================================

PRINT '============================================================================';
PRINT 'V236 COMPLETADA — DEPARTAMENTOS (Nivel 1 fractal) operativos';
PRINT '  Tabla:   master.departments (15 tipos × N empresas)';
PRINT '  Vistas:  v_departments_by_company, v_department_coverage';
PRINT '  FKs:     staff/machines -> departments (intentadas)';
PRINT '  Pre-req: ALTER production_orders/manufacturing_orders/OMS bloqueado';
PRINT '           por DDL trigger — ejecutar manual para completar';
PRINT '============================================================================';
GO
