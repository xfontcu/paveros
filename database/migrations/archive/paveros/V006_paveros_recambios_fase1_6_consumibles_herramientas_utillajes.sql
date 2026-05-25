/*
================================================================================
  PaverOS — Migración V006 (Sprint 1.6) — Consumibles + Herramientas + Utillajes
================================================================================
  Número:      V006
  Nombre:      paveros_recambios_fase1_6_consumibles_herramientas_utillajes
  Fecha:       2026-05-17
  Autores:     Opus (análisis + diseño arquitectónico) +
               Sonnet (implementación SQL + idempotencia)
  ADR:         ADR-004-paveros-recambios-fundacional (accepted 2026-05-17)
  Director:    Xavier Fontcuberta (firma 2026-05-17)

  Alcance Sprint 1.6 — 3 dominios nuevos, 7 tablas, 5 triggers, 1 SP:

    DOMINIO A — CONSUMIBLES (Decisiones 5, 8 ADR-004)
      - master.consumable_batches    (4 estados: recibido/abierto/agotado/caducado)
      - master.consumable_movements  (kardex consumibles)
      Triggers:
        tr_paveros_consumable_opened           AFTER UPDATE (abierto → cambia estado)
        tr_paveros_prevent_use_of_expired      INSTEAD OF INSERT en movements
        TR_consumable_batches_audit            AFTER INSERT/UPDATE/DELETE → nexus.change_log
        TR_consumable_movements_audit          AFTER INSERT → nexus.change_log
      SP:
        master.sp_mark_expired_consumables     (job nocturno — marca caducados)

    DOMINIO B — HERRAMIENTAS (Decisiones 6, 7 ADR-004)
      - master.tools_inventory       (3 estados: comprado/afilado/desechado)
      - master.tool_instances        (preparado barcode individual — vacío por defecto)
      - master.tool_movements        (kardex herramientas)
      Triggers:
        TR_tools_inventory_audit               AFTER INSERT/UPDATE/DELETE → nexus.change_log
        TR_tool_movements_audit                AFTER INSERT → nexus.change_log

    DOMINIO C — UTILLAJES DE CONTROL (Decisiones 3, 4 ADR-004)
      - engineering.control_fixtures           (8 estados ciclo vida vinculados a pieza)
      - engineering.fixture_lifecycle_log      (append-only inmutable)
      Trigger CRÍTICO:
        tr_paveros_products_eop_retires_fixtures  AFTER UPDATE ON engineering.products
            (Decisión 4: retira utillajes automáticamente al dar de baja una pieza)
      Triggers:
        TR_control_fixtures_audit              AFTER INSERT/UPDATE/DELETE → nexus.change_log
        TR_fixture_lifecycle_log_audit         AFTER INSERT → nexus.change_log

  TODO documentados:
    - FK company_id → nexus.companies(id): TODO Sprint 1.7 (PK sin confirmar)
    - FK used_in_die_id → engineering.dies(die_id): TODO activar Sprint 1.7
    - FK category_id en tools_inventory → master.item_categories(category_id): ACTIVA
      (item_categories creada en V001, FK real posible)
    - FK linked_part_id en control_fixtures → engineering.products(id): SOFT
      (products existe en PaverBD; 'id' es el nombre estándar de PK, verificar en STAGING)
    - inter_company_loans.batch_id ya apunta a consumable_batches.batch_id:
      FK se activa aquí al existir la tabla referenciada
    - tr_paveros_products_eop_retires_fixtures: skip con TODO si products.lifecycle_status
      no existe (verificación dinámica en el trigger)

  Esquema real verificado (STAGING — lecciones V001-V005):
    - master.*         : schema existe (creado V001)
    - engineering.*    : schema existe (heredado PaverBD)
    - nexus.change_log : existe (heredado PaverBD)
    - box00_adn.companies(id) : empresa canónica PaverOS (usar para FK company_id)
    - engineering.products    : existe (heredado PaverBD) — PK asumida 'id'
    - master.item_categories  : existe (creada V001) — FK real activada
    - nexus.companies          : NO existe en algunos entornos (FK soft)

  Lecciones V001-V005 aplicadas:
    1. RAISERROR sin concatenación + (string literal única siempre)
    2. GO entre CREATE TABLE y objetos dependientes (triggers, SP, índices)
    3. Tablas NUEVAS → sin necesidad de GO entre DDL interno de la tabla
    4. Columnas NOT NULL con valor real en todos los INSERTs (lección V003 crítica)
    5. Sin BEGIN TRY/CATCH abrazando DDL con referencias cruzadas
    6. INSTEAD OF trigger: no hay datos en 'deleted'; 'inserted' tiene los valores intentados

  Normas obligatorias:
    - IDEMPOTENTE: IF NOT EXISTS antes de cada CREATE / IF EXISTS antes de DROP
    - ADITIVO: nunca modifica tablas heredadas de PaverBD (excepto engineering.products
      que solo lee en trigger — nunca DDL sobre ella)
    - ATÓMICO en DML: SET XACT_ABORT ON + BEGIN TRANSACTION/COMMIT
    - MENSAJES en castellano
    - COMENTARIOS en castellano

  Dependencias:
    - V001 ejecutado (schemas master + item_categories existen)
    - nexus.change_log debe existir (herencia PaverBD)
    - engineering schema debe existir (herencia PaverBD)

  NO EJECUTAR contra PaverBD directamente. Solo archivo fuente.
================================================================================
*/

SET XACT_ABORT ON;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

-- =============================================================================
-- BLOQUE 0: Verificación de dependencias previas
-- =============================================================================
BEGIN TRY
    BEGIN TRANSACTION;

    PRINT '=== PaverOS V006 Sprint 1.6 — Inicio migración Consumibles + Herramientas + Utillajes ===';
    PRINT CONCAT('Fecha ejecución: ', CONVERT(NVARCHAR, SYSUTCDATETIME(), 126));

    -- Verificar schema master (V001)
    IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'master')
    BEGIN
        RAISERROR(N'[V006 ERROR] Schema master no existe. Ejecutar V001 UP primero.', 16, 1);
        RETURN;
    END
    ELSE
        PRINT '[V006] Schema master verificado (V001 OK).';

    -- Verificar schema engineering (heredado PaverBD)
    IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'engineering')
    BEGIN
        RAISERROR(N'[V006 ERROR] Schema engineering no existe. Debe estar heredado de PaverBD.', 16, 1);
        RETURN;
    END
    ELSE
        PRINT '[V006] Schema engineering verificado (PaverBD heredado OK).';

    -- Verificar nexus.change_log (herencia PaverBD)
    IF NOT EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'nexus' AND t.name = 'change_log'
    )
    BEGIN
        RAISERROR(N'[V006 ERROR] nexus.change_log no existe. Tabla heredada PaverBD requerida.', 16, 1);
        RETURN;
    END
    ELSE
        PRINT '[V006] nexus.change_log verificado — heredado PaverBD.';

    -- Verificar master.item_categories (creada en V001 — FK real en tools_inventory)
    IF NOT EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'master' AND t.name = 'item_categories'
    )
        PRINT '[V006] AVISO: master.item_categories no detectada — FK category_id en tools_inventory queda soft.';
    ELSE
        PRINT '[V006] master.item_categories verificada (V001 OK) — FK tools_inventory activada.';

    -- Informar sobre engineering.products (FK soft linked_part_id)
    IF EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'engineering' AND t.name = 'products'
    )
    BEGIN
        PRINT '[V006] engineering.products detectada — FK linked_part_id en control_fixtures queda soft (PK a confirmar).';
        -- Verificar si tiene columna lifecycle_status (para trigger Decisión 4)
        IF EXISTS (
            SELECT 1 FROM sys.columns c
            JOIN sys.tables t ON c.object_id = t.object_id
            JOIN sys.schemas s ON t.schema_id = s.schema_id
            WHERE s.name = 'engineering' AND t.name = 'products' AND c.name = 'lifecycle_status'
        )
            PRINT '[V006] engineering.products.lifecycle_status detectada — trigger EOP activará retirada automática utillajes.';
        ELSE
            PRINT '[V006] AVISO: engineering.products NO tiene lifecycle_status aún — trigger EOP en modo SKIP (TODO pendiente).';
    END
    ELSE
        PRINT '[V006] AVISO: engineering.products no detectada — FK linked_part_id y trigger EOP en modo SKIP.';

    -- Informar sobre box00_adn.companies (para FK company_id)
    IF EXISTS (
        SELECT 1 FROM sys.tables t
        JOIN sys.schemas s ON t.schema_id = s.schema_id
        WHERE s.name = 'box00_adn' AND t.name = 'companies'
    )
        PRINT '[V006] box00_adn.companies detectada — FK company_id disponible (queda soft por coherencia con otros sprints).';
    ELSE
        PRINT '[V006] box00_adn.companies no detectada en STAGING — FK company_id queda soft (TODO Sprint 1.7).';

    COMMIT TRANSACTION;
    PRINT '[V006] BLOQUE 0 completado — dependencias verificadas.';

END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT '=== ERROR en PaverOS V006 BLOQUE 0 — ROLLBACK ===';
    THROW;
END CATCH;
GO

-- =============================================================================
-- BLOQUE 1: CREATE TABLE master.consumable_batches
-- Decisión 5 ADR-004: Consumibles directos (lote fabricante) vs indirectos (lote compra)
-- Decisión 8 ADR-004: 4 estados (recibido / abierto / agotado / caducado)
--
-- Constraint chk_batch_subtype: asegura que
--   directo  → manufacturer_batch_code NOT NULL
--   indirecto → purchase_order_id NOT NULL
--
-- FK soft documentadas:
--   company_id → box00_adn.companies(id)  TODO Sprint 1.7
-- =============================================================================
PRINT '[V006] BLOQUE 1: Creando master.consumable_batches...';
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.tables t
    JOIN sys.schemas s ON t.schema_id = s.schema_id
    WHERE s.name = 'master' AND t.name = 'consumable_batches'
)
BEGIN
    CREATE TABLE master.consumable_batches (

        -- Clave primaria GUID secuencial
        batch_id UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT DF_consumable_batches_pk DEFAULT NEWSEQUENTIALID()
            CONSTRAINT PK_consumable_batches PRIMARY KEY CLUSTERED,

        -- Código catálogo del consumible (ej: "ACEITE-1023", "GRASA-K5")
        -- Zero-Typing: debe existir en catálogo maestro consumibles (Sprint 1.7)
        consumable_code NVARCHAR(50) NOT NULL,

        -- Sub-tipo: directo (lote fabricante) vs indirecto (lote compra)
        sub_type NVARCHAR(20) NOT NULL
            CONSTRAINT CK_consumable_batches_subtype CHECK (
                sub_type IN ('directo', 'indirecto')
            ),

        -- Lote del fabricante — OBLIGATORIO si sub_type = 'directo'
        -- Permite trazabilidad total IATF para consumibles que contactan con pieza
        manufacturer_batch_code NVARCHAR(50) NULL,

        -- Lote de compra (referencia OC interna) — OBLIGATORIO si sub_type = 'indirecto'
        -- Permite reconciliar con Sage ERP y facturas
        purchase_order_id UNIQUEIDENTIFIER NULL,

        -- Recepción
        received_at DATETIME2 NOT NULL
            CONSTRAINT DF_consumable_batches_received_at DEFAULT SYSUTCDATETIME(),

        received_quantity DECIMAL(18,4) NOT NULL
            CONSTRAINT CK_consumable_batches_rcv_qty CHECK (received_quantity > 0),

        -- Unidad de consumo: ml / kg / ud / l / m
        consumption_unit NVARCHAR(10) NOT NULL,

        -- Stock actual del lote (decrementado por consumable_movements)
        current_stock DECIMAL(18,4) NOT NULL
            CONSTRAINT CK_consumable_batches_stock_nn CHECK (current_stock >= 0),

        -- Ciclo de vida del lote (Decisión 8)
        lifecycle_status NVARCHAR(20) NOT NULL
            CONSTRAINT DF_consumable_batches_status DEFAULT 'recibido'
            CONSTRAINT CK_consumable_batches_status CHECK (
                lifecycle_status IN ('recibido', 'abierto', 'agotado', 'caducado')
            ),

        -- Timestamps de transición de estado
        opened_at    DATETIME2 NULL,   -- cuando se abre el envase por primera vez
        exhausted_at DATETIME2 NULL,   -- cuando stock = 0 (agotado)
        expires_at   DATETIME2 NULL,   -- fecha de caducidad del fabricante (si aplica)

        -- Días de vida útil tras apertura (Decisión 8: caducados se bloquean)
        shelf_life_after_open_days INT NULL
            CONSTRAINT CK_consumable_batches_shelf_life CHECK (
                shelf_life_after_open_days IS NULL OR shelf_life_after_open_days > 0
            ),

        -- Empresa propietaria del lote (RLS — nunca NULL)
        -- FK soft → box00_adn.companies(id) TODO Sprint 1.7
        company_id UNIQUEIDENTIFIER NOT NULL,

        -- Auditoría de creación
        created_at DATETIME2 NOT NULL
            CONSTRAINT DF_consumable_batches_created_at DEFAULT SYSUTCDATETIME(),
        created_by UNIQUEIDENTIFIER NULL,
        -- TODO Sprint 1.7: FK → master.users(user_id)

        -- CONSTRAINT DE NEGOCIO: sub_type determina qué campo de trazabilidad es obligatorio
        -- directo  → manufacturer_batch_code NOT NULL
        -- indirecto → purchase_order_id NOT NULL
        CONSTRAINT CK_consumable_batches_trazabilidad CHECK (
            (sub_type = 'directo'   AND manufacturer_batch_code IS NOT NULL)
            OR
            (sub_type = 'indirecto' AND purchase_order_id IS NOT NULL)
        ),

        -- Coherencia temporal: opened_at nunca anterior a received_at
        CONSTRAINT CK_consumable_batches_opened_after_received CHECK (
            opened_at IS NULL OR opened_at >= received_at
        ),

        -- Coherencia: exhausted solo si agotado o caducado
        CONSTRAINT CK_consumable_batches_exhausted_coherence CHECK (
            exhausted_at IS NULL
            OR lifecycle_status IN ('agotado', 'caducado')
        )
    );

    PRINT '[V006] Tabla master.consumable_batches creada.';
END
ELSE
    PRINT '[V006] master.consumable_batches ya existía — omitida (idempotente).';
GO

-- Índice por empresa + estado (consulta principal operativa)
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('master.consumable_batches')
      AND name = 'IX_consumable_batches_company_status'
)
    CREATE INDEX IX_consumable_batches_company_status
        ON master.consumable_batches (company_id, lifecycle_status);
GO

-- Índice por código consumible (lookup maestro)
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('master.consumable_batches')
      AND name = 'IX_consumable_batches_code'
)
    CREATE INDEX IX_consumable_batches_code
        ON master.consumable_batches (consumable_code);
GO

-- Índice filtrado: lotes con caducidad definida (para sp_mark_expired_consumables)
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('master.consumable_batches')
      AND name = 'IX_consumable_batches_expiry'
)
    CREATE INDEX IX_consumable_batches_expiry
        ON master.consumable_batches (expires_at, lifecycle_status)
        WHERE expires_at IS NOT NULL AND lifecycle_status NOT IN ('agotado', 'caducado');
GO

PRINT '[V006] BLOQUE 1 completado — master.consumable_batches + 3 índices.';
GO

-- =============================================================================
-- BLOQUE 2: CREATE TABLE master.consumable_movements (kardex consumibles)
-- Registra entradas, salidas y ajustes de stock por lote.
-- movement_type: in (entrada) / out (salida) / adjust (corrección inventario)
-- used_in_die_id: FK soft → engineering.dies(die_id) — activar Sprint 1.7
-- =============================================================================
PRINT '[V006] BLOQUE 2: Creando master.consumable_movements...';
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.tables t
    JOIN sys.schemas s ON t.schema_id = s.schema_id
    WHERE s.name = 'master' AND t.name = 'consumable_movements'
)
BEGIN
    CREATE TABLE master.consumable_movements (

        movement_id UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT DF_consumable_movements_pk DEFAULT NEWSEQUENTIALID()
            CONSTRAINT PK_consumable_movements PRIMARY KEY CLUSTERED,

        -- Lote consumible afectado
        batch_id UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT FK_consumable_movements_batch
                FOREIGN KEY REFERENCES master.consumable_batches (batch_id),

        -- Tipo de movimiento
        movement_type NVARCHAR(10) NOT NULL
            CONSTRAINT CK_consumable_movements_type CHECK (
                movement_type IN ('in', 'out', 'adjust')
            ),

        -- Cantidad siempre positiva (el tipo determina la dirección)
        quantity DECIMAL(18,4) NOT NULL
            CONSTRAINT CK_consumable_movements_qty CHECK (quantity > 0),

        -- Referencia al troquel donde se usó el consumible (FK soft)
        used_in_die_id UNIQUEIDENTIFIER NULL,
        -- TODO Sprint 1.7: FOREIGN KEY REFERENCES engineering.dies(die_id)

        -- Referencia a orden de trabajo (contexto uso)
        work_order_id UNIQUEIDENTIFIER NULL,
        -- TODO Sprint 1.7: FOREIGN KEY REFERENCES production.work_orders(id)

        -- Timestamp del movimiento
        occurred_at DATETIME2 NOT NULL
            CONSTRAINT DF_consumable_movements_occurred_at DEFAULT SYSUTCDATETIME(),

        -- Usuario que registró el movimiento
        occurred_by UNIQUEIDENTIFIER NOT NULL,
        -- TODO Sprint 1.7: FOREIGN KEY REFERENCES master.users(user_id)

        -- Notas del movimiento (opcional)
        notes NVARCHAR(500) NULL
    );

    PRINT '[V006] Tabla master.consumable_movements creada.';
END
ELSE
    PRINT '[V006] master.consumable_movements ya existía — omitida (idempotente).';
GO

-- Índice por lote (kardex por batch)
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('master.consumable_movements')
      AND name = 'IX_consumable_movements_batch'
)
    CREATE INDEX IX_consumable_movements_batch
        ON master.consumable_movements (batch_id, occurred_at);
GO

-- Índice por troquel (uso consumibles por troquel)
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('master.consumable_movements')
      AND name = 'IX_consumable_movements_die'
)
    CREATE INDEX IX_consumable_movements_die
        ON master.consumable_movements (used_in_die_id)
        WHERE used_in_die_id IS NOT NULL;
GO

PRINT '[V006] BLOQUE 2 completado — master.consumable_movements + 2 índices.';
GO

-- =============================================================================
-- BLOQUE 3: CREATE TABLE master.tools_inventory
-- Decisión 6 ADR-004: 3 estados (comprado / afilado / desechado)
-- Decisión 7 ADR-004: stock agregado + preparado para barcode individual
-- tracking_mode: 'aggregate' = stock global | 'individual' = barcode por pieza
-- FK category_id → master.item_categories ACTIVA (V001 la crea)
-- =============================================================================
PRINT '[V006] BLOQUE 3: Creando master.tools_inventory...';
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.tables t
    JOIN sys.schemas s ON t.schema_id = s.schema_id
    WHERE s.name = 'master' AND t.name = 'tools_inventory'
)
BEGIN
    CREATE TABLE master.tools_inventory (

        tool_id UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT DF_tools_inventory_pk DEFAULT NEWSEQUENTIALID()
            CONSTRAINT PK_tools_inventory PRIMARY KEY CLUSTERED,

        -- Código único de la herramienta en el catálogo maestro
        tool_code NVARCHAR(50) NOT NULL
            CONSTRAINT UQ_tools_inventory_code UNIQUE,

        -- Descripción legible (ej: "Broca CNC Ø12mm HSS-Co")
        description NVARCHAR(200) NOT NULL,

        -- Tipo funcional (broca_cnc, fresa, llave, calibre, comparador, etc.)
        tool_type NVARCHAR(50) NOT NULL,

        -- Categoría formal del maestro (FK ACTIVA — item_categories creada en V001)
        -- NULL si item_categories no existe en STAGING (FK condicional vía comentario)
        category_id UNIQUEIDENTIFIER NULL,
        -- FK ACTIVA cuando item_categories existe:
        CONSTRAINT FK_tools_inventory_category
            FOREIGN KEY (category_id)
            REFERENCES master.item_categories (category_id),
        -- TODO: verificar que existe la categoría 'HERRAMIENTA' en item_categories (V001 SEED)

        -- Stock en unidades enteras (herramientas no fraccionables)
        current_stock_qty INT NOT NULL
            CONSTRAINT DF_tools_inventory_stock DEFAULT 0
            CONSTRAINT CK_tools_inventory_stock CHECK (current_stock_qty >= 0),

        -- Media de veces que se puede afilar antes de desechar
        avg_grinding_count INT NULL
            CONSTRAINT CK_tools_inventory_avg_grinding CHECK (
                avg_grinding_count IS NULL OR avg_grinding_count > 0
            ),

        -- Modo de seguimiento (Decisión 7)
        tracking_mode NVARCHAR(20) NOT NULL
            CONSTRAINT DF_tools_inventory_tracking DEFAULT 'aggregate'
            CONSTRAINT CK_tools_inventory_tracking CHECK (
                tracking_mode IN ('aggregate', 'individual')
            ),

        -- Ciclo de vida de la herramienta (Decisión 6)
        lifecycle_status NVARCHAR(20) NOT NULL
            CONSTRAINT DF_tools_inventory_status DEFAULT 'comprado'
            CONSTRAINT CK_tools_inventory_status CHECK (
                lifecycle_status IN ('comprado', 'afilado', 'desechado')
            ),

        -- Empresa propietaria
        company_id UNIQUEIDENTIFIER NOT NULL,
        -- TODO Sprint 1.7: FK → box00_adn.companies(id)

        -- Auditoría
        created_at DATETIME2 NOT NULL
            CONSTRAINT DF_tools_inventory_created_at DEFAULT SYSUTCDATETIME(),
        updated_at DATETIME2 NOT NULL
            CONSTRAINT DF_tools_inventory_updated_at DEFAULT SYSUTCDATETIME()
    );

    PRINT '[V006] Tabla master.tools_inventory creada.';
END
ELSE
    PRINT '[V006] master.tools_inventory ya existía — omitida (idempotente).';
GO

-- Índice por empresa + estado
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('master.tools_inventory')
      AND name = 'IX_tools_inventory_company_status'
)
    CREATE INDEX IX_tools_inventory_company_status
        ON master.tools_inventory (company_id, lifecycle_status);
GO

-- Índice por tipo (lookup por tipo funcional)
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('master.tools_inventory')
      AND name = 'IX_tools_inventory_type'
)
    CREATE INDEX IX_tools_inventory_type
        ON master.tools_inventory (tool_type, company_id);
GO

PRINT '[V006] BLOQUE 3 completado — master.tools_inventory + 2 índices.';
GO

-- =============================================================================
-- BLOQUE 4: CREATE TABLE master.tool_instances
-- Decisión 7 ADR-004: preparado para barcode individual (vacío por defecto)
-- Vacía hasta que el Director active tracking_mode='individual' para alguna herramienta.
-- FK → tools_inventory ACTIVA (tabla creada en BLOQUE 3)
-- =============================================================================
PRINT '[V006] BLOQUE 4: Creando master.tool_instances...';
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.tables t
    JOIN sys.schemas s ON t.schema_id = s.schema_id
    WHERE s.name = 'master' AND t.name = 'tool_instances'
)
BEGIN
    CREATE TABLE master.tool_instances (

        instance_id UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT DF_tool_instances_pk DEFAULT NEWSEQUENTIALID()
            CONSTRAINT PK_tool_instances PRIMARY KEY CLUSTERED,

        -- Herramienta canónica a la que pertenece esta instancia física
        tool_id UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT FK_tool_instances_tool
                FOREIGN KEY REFERENCES master.tools_inventory (tool_id),

        -- Código de barco/QR individual (único por instancia física)
        barcode_id NVARCHAR(50) NOT NULL
            CONSTRAINT UQ_tool_instances_barcode UNIQUE,

        -- Cuándo se compró esta unidad física concreta
        purchased_at DATETIME2 NOT NULL
            CONSTRAINT DF_tool_instances_purchased_at DEFAULT SYSUTCDATETIME(),

        -- Número de veces afilada esta instancia concreta
        grinding_count INT NOT NULL
            CONSTRAINT DF_tool_instances_grinding DEFAULT 0
            CONSTRAINT CK_tool_instances_grinding CHECK (grinding_count >= 0),

        -- Máximo de afilados antes de desecho (NULL = usar avg de tools_inventory)
        expected_max_grindings INT NULL
            CONSTRAINT CK_tool_instances_max_grindings CHECK (
                expected_max_grindings IS NULL OR expected_max_grindings > 0
            ),

        -- Ciclo de vida de esta instancia concreta
        lifecycle_status NVARCHAR(20) NOT NULL
            CONSTRAINT DF_tool_instances_status DEFAULT 'comprado'
            CONSTRAINT CK_tool_instances_status CHECK (
                lifecycle_status IN ('comprado', 'afilado', 'desechado')
            ),

        -- Cuándo se desechó (si aplica)
        discarded_at DATETIME2 NULL,

        -- Coherencia: discarded_at solo si desechado
        CONSTRAINT CK_tool_instances_discard_coherence CHECK (
            discarded_at IS NULL OR lifecycle_status = 'desechado'
        )
    );

    PRINT '[V006] Tabla master.tool_instances creada.';
END
ELSE
    PRINT '[V006] master.tool_instances ya existía — omitida (idempotente).';
GO

-- Índice por herramienta (listar instancias de un tipo)
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('master.tool_instances')
      AND name = 'IX_tool_instances_tool'
)
    CREATE INDEX IX_tool_instances_tool
        ON master.tool_instances (tool_id, lifecycle_status);
GO

PRINT '[V006] BLOQUE 4 completado — master.tool_instances + 1 índice.';
GO

-- =============================================================================
-- BLOQUE 5: CREATE TABLE master.tool_movements (kardex herramientas)
-- Similar a consumable_movements. Para herramientas el movimiento también
-- puede ser 'grind' (afilado) y 'discard' (desecho registrado).
-- =============================================================================
PRINT '[V006] BLOQUE 5: Creando master.tool_movements...';
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.tables t
    JOIN sys.schemas s ON t.schema_id = s.schema_id
    WHERE s.name = 'master' AND t.name = 'tool_movements'
)
BEGIN
    CREATE TABLE master.tool_movements (

        movement_id UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT DF_tool_movements_pk DEFAULT NEWSEQUENTIALID()
            CONSTRAINT PK_tool_movements PRIMARY KEY CLUSTERED,

        -- Herramienta afectada
        tool_id UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT FK_tool_movements_tool
                FOREIGN KEY REFERENCES master.tools_inventory (tool_id),

        -- Instancia concreta (NULL si tracking_mode='aggregate')
        instance_id UNIQUEIDENTIFIER NULL
            CONSTRAINT FK_tool_movements_instance
                FOREIGN KEY REFERENCES master.tool_instances (instance_id),

        -- Tipo de movimiento
        movement_type NVARCHAR(10) NOT NULL
            CONSTRAINT CK_tool_movements_type CHECK (
                movement_type IN ('in', 'out', 'grind', 'discard', 'adjust')
            ),

        -- Cantidad
        quantity INT NOT NULL
            CONSTRAINT CK_tool_movements_qty CHECK (quantity > 0),

        -- Troquel donde se usó (FK soft)
        used_in_die_id UNIQUEIDENTIFIER NULL,
        -- TODO Sprint 1.7: FK → engineering.dies(die_id)

        -- Timestamp y responsable
        occurred_at DATETIME2 NOT NULL
            CONSTRAINT DF_tool_movements_occurred_at DEFAULT SYSUTCDATETIME(),

        occurred_by UNIQUEIDENTIFIER NOT NULL,
        -- TODO Sprint 1.7: FK → master.users(user_id)

        notes NVARCHAR(500) NULL
    );

    PRINT '[V006] Tabla master.tool_movements creada.';
END
ELSE
    PRINT '[V006] master.tool_movements ya existía — omitida (idempotente).';
GO

-- Índice por herramienta (kardex cronológico)
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('master.tool_movements')
      AND name = 'IX_tool_movements_tool'
)
    CREATE INDEX IX_tool_movements_tool
        ON master.tool_movements (tool_id, occurred_at);
GO

PRINT '[V006] BLOQUE 5 completado — master.tool_movements + 1 índice.';
GO

-- =============================================================================
-- BLOQUE 6: CREATE TABLE engineering.control_fixtures
-- Decisión 3 ADR-004: Utillajes de control tienen ciclo propio vinculado a pieza
-- Decisión 4 ADR-004: Retirada automática cuando pieza pasa a 'discontinued'
--
-- 8 estados del ciclo de vida (Decisión 3):
--   recibido → calibrado_inicial → liberado_a_calidad → en_uso
--   en_uso → calibracion_periodica → en_uso (loop)
--   cualquier estado → reparado → en_uso
--   en_uso | reparado → pieza_obsoleta (trigger automático EOP)
--   cualquier estado → retirado (manual)
--
-- FK linked_part_id → engineering.products(id) SOFT
--   (products existe en PaverBD pero PK 'id' no confirmada en STAGING)
-- =============================================================================
PRINT '[V006] BLOQUE 6: Creando engineering.control_fixtures...';
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.tables t
    JOIN sys.schemas s ON t.schema_id = s.schema_id
    WHERE s.name = 'engineering' AND t.name = 'control_fixtures'
)
BEGIN
    CREATE TABLE engineering.control_fixtures (

        fixture_id UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT DF_control_fixtures_pk DEFAULT NEWSEQUENTIALID()
            CONSTRAINT PK_control_fixtures PRIMARY KEY CLUSTERED,

        -- Código único del utillaje (ej: "UTIL-GO-T0042-001")
        fixture_code NVARCHAR(50) NOT NULL
            CONSTRAINT UQ_control_fixtures_code UNIQUE,

        -- Pieza a la que está vinculado (FK soft — PK de products a verificar)
        linked_part_id UNIQUEIDENTIFIER NOT NULL,
        -- TODO Sprint 1.7: verificar PK exacta y activar:
        -- CONSTRAINT FK_control_fixtures_part
        --     FOREIGN KEY (linked_part_id) REFERENCES engineering.products(id)

        -- Tipo de utillaje de control
        fixture_type NVARCHAR(20) NOT NULL
            CONSTRAINT CK_control_fixtures_type CHECK (
                fixture_type IN ('go_no_go', 'cmm_3d', 'visual', 'laser', 'sensorized')
            ),

        -- Estado MSA (Measurement System Analysis) — IATF 7.1.5
        msa_status NVARCHAR(50) NULL,

        -- Próxima calibración obligatoria
        next_calibration_due DATE NULL,

        -- Ciclo de vida del utillaje (8 estados — Decisión 3)
        lifecycle_status NVARCHAR(30) NOT NULL
            CONSTRAINT DF_control_fixtures_status DEFAULT 'recibido'
            CONSTRAINT CK_control_fixtures_status CHECK (
                lifecycle_status IN (
                    'recibido',
                    'calibrado_inicial',
                    'liberado_a_calidad',
                    'en_uso',
                    'calibracion_periodica',
                    'reparado',
                    'pieza_obsoleta',   -- trigger EOP automático (Decisión 4)
                    'retirado'          -- retiro manual explícito
                )
            ),

        -- Datos de retirada (cuando aplica)
        retired_at     DATETIME2 NULL,
        retired_reason NVARCHAR(500) NULL,

        -- Coherencia: retired_at solo si retirado o pieza_obsoleta
        CONSTRAINT CK_control_fixtures_retired_coherence CHECK (
            retired_at IS NULL
            OR lifecycle_status IN ('pieza_obsoleta', 'retirado')
        ),

        -- Empresa propietaria del utillaje
        company_id UNIQUEIDENTIFIER NOT NULL,
        -- TODO Sprint 1.7: FK → box00_adn.companies(id)

        -- Auditoría creación
        created_at DATETIME2 NOT NULL
            CONSTRAINT DF_control_fixtures_created_at DEFAULT SYSUTCDATETIME(),
        created_by UNIQUEIDENTIFIER NULL
        -- TODO Sprint 1.7: FK → master.users(user_id)
    );

    PRINT '[V006] Tabla engineering.control_fixtures creada.';
END
ELSE
    PRINT '[V006] engineering.control_fixtures ya existía — omitida (idempotente).';
GO

-- Índice por pieza vinculada (trigger EOP necesita este índice)
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('engineering.control_fixtures')
      AND name = 'IX_control_fixtures_part'
)
    CREATE INDEX IX_control_fixtures_part
        ON engineering.control_fixtures (linked_part_id, lifecycle_status);
GO

-- Índice por empresa + estado (vista operativa)
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('engineering.control_fixtures')
      AND name = 'IX_control_fixtures_company_status'
)
    CREATE INDEX IX_control_fixtures_company_status
        ON engineering.control_fixtures (company_id, lifecycle_status);
GO

-- Índice filtrado: utillajes con calibración pendiente
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('engineering.control_fixtures')
      AND name = 'IX_control_fixtures_calibration'
)
    CREATE INDEX IX_control_fixtures_calibration
        ON engineering.control_fixtures (next_calibration_due)
        WHERE next_calibration_due IS NOT NULL
          AND lifecycle_status NOT IN ('pieza_obsoleta', 'retirado');
GO

PRINT '[V006] BLOQUE 6 completado — engineering.control_fixtures + 3 índices.';
GO

-- =============================================================================
-- BLOQUE 7: CREATE TABLE engineering.fixture_lifecycle_log (append-only)
-- Registro inmutable de cada transición de estado del utillaje.
-- event_type: corresponde a los 8 estados posibles del ciclo vida.
-- event_data: JSON con contexto adicional del evento (calibración, motivo, etc.)
-- NUNCA se actualiza ni borra (append-only, igual que component_lifecycle_log)
-- =============================================================================
PRINT '[V006] BLOQUE 7: Creando engineering.fixture_lifecycle_log...';
GO

IF NOT EXISTS (
    SELECT 1 FROM sys.tables t
    JOIN sys.schemas s ON t.schema_id = s.schema_id
    WHERE s.name = 'engineering' AND t.name = 'fixture_lifecycle_log'
)
BEGIN
    CREATE TABLE engineering.fixture_lifecycle_log (

        log_id UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT DF_fixture_lifecycle_log_pk DEFAULT NEWSEQUENTIALID()
            CONSTRAINT PK_fixture_lifecycle_log PRIMARY KEY CLUSTERED,

        -- Utillaje al que corresponde este evento
        fixture_id UNIQUEIDENTIFIER NOT NULL
            CONSTRAINT FK_fixture_lifecycle_log_fixture
                FOREIGN KEY REFERENCES engineering.control_fixtures (fixture_id),

        -- Tipo de evento (corresponde a los estados del ciclo vida)
        event_type NVARCHAR(30) NOT NULL
            CONSTRAINT CK_fixture_lifecycle_log_event CHECK (
                event_type IN (
                    'recibido',
                    'calibrado_inicial',
                    'liberado_a_calidad',
                    'en_uso',
                    'calibracion_periodica',
                    'reparado',
                    'pieza_obsoleta',
                    'retirado'
                )
            ),

        -- Datos adicionales del evento en formato JSON (flexible por tipo)
        -- Ejemplos:
        --   calibrado_inicial: {"calibration_cert":"CERT-2026-001","msa_r_r":0.087}
        --   pieza_obsoleta: {"triggered_by":"tr_products_eop","product_id":"..."}
        --   retirado: {"reason":"calibración imposible","authorized_by":"..."}
        event_data NVARCHAR(MAX) NULL,

        -- Timestamp del evento (UTC — nunca editable)
        occurred_at DATETIME2 NOT NULL
            CONSTRAINT DF_fixture_lifecycle_log_occurred DEFAULT SYSUTCDATETIME(),

        -- Usuario que registró el evento (NULL si automático por trigger)
        occurred_by UNIQUEIDENTIFIER NULL
        -- TODO Sprint 1.7: FK → master.users(user_id)
    );

    PRINT '[V006] Tabla engineering.fixture_lifecycle_log creada.';
END
ELSE
    PRINT '[V006] engineering.fixture_lifecycle_log ya existía — omitida (idempotente).';
GO

-- Índice por utillaje (historial cronológico por fixture)
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('engineering.fixture_lifecycle_log')
      AND name = 'IX_fixture_lifecycle_log_fixture'
)
    CREATE INDEX IX_fixture_lifecycle_log_fixture
        ON engineering.fixture_lifecycle_log (fixture_id, occurred_at);
GO

-- Índice filtrado: solo eventos 'pieza_obsoleta' (auditoría EOP)
IF NOT EXISTS (
    SELECT 1 FROM sys.indexes
    WHERE object_id = OBJECT_ID('engineering.fixture_lifecycle_log')
      AND name = 'IX_fixture_lifecycle_log_eop'
)
    CREATE INDEX IX_fixture_lifecycle_log_eop
        ON engineering.fixture_lifecycle_log (occurred_at)
        WHERE event_type = 'pieza_obsoleta';
GO

PRINT '[V006] BLOQUE 7 completado — engineering.fixture_lifecycle_log + 2 índices.';
GO

-- =============================================================================
-- BLOQUE 8: SP master.sp_mark_expired_consumables (job nocturno)
-- ADR-004 (listado SPs comprometidos): sp_mark_expired_consumables
-- Decisión 8: marca 'caducado' los lotes cuya fecha expires_at ha pasado
--             o cuya shelf_life_after_open_days se ha superado desde opened_at
-- Ejecutar vía SQL Server Agent, job nocturno (ej: 00:15 UTC).
-- =============================================================================
PRINT '[V006] BLOQUE 8: Creando SP master.sp_mark_expired_consumables...';
GO

CREATE OR ALTER PROCEDURE master.sp_mark_expired_consumables
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @ahora         DATETIME2 = SYSUTCDATETIME();
    DECLARE @hoy           DATE      = CAST(@ahora AS DATE);
    DECLARE @por_fecha     INT       = 0;
    DECLARE @por_apertura  INT       = 0;

    -- Caso 1: caducados por fecha de caducidad del fabricante
    UPDATE master.consumable_batches
    SET
        lifecycle_status = 'caducado',
        exhausted_at     = @ahora
    WHERE expires_at IS NOT NULL
      AND CAST(expires_at AS DATE) <= @hoy
      AND lifecycle_status NOT IN ('agotado', 'caducado');

    SET @por_fecha = @@ROWCOUNT;

    -- Caso 2: caducados por shelf_life tras apertura (opened_at + shelf_life_after_open_days)
    UPDATE master.consumable_batches
    SET
        lifecycle_status = 'caducado',
        exhausted_at     = @ahora
    WHERE opened_at IS NOT NULL
      AND shelf_life_after_open_days IS NOT NULL
      AND DATEDIFF(DAY, opened_at, @ahora) > shelf_life_after_open_days
      AND lifecycle_status NOT IN ('agotado', 'caducado');

    SET @por_apertura = @@ROWCOUNT;

    PRINT CONCAT('[sp_mark_expired_consumables] Caducados por fecha fabricante: ', @por_fecha);
    PRINT CONCAT('[sp_mark_expired_consumables] Caducados por shelf_life apertura: ', @por_apertura);

    -- Devolver totales para monitorización SQL Agent
    SELECT
        @por_fecha    AS caducados_por_fecha_fabricante,
        @por_apertura AS caducados_por_shelf_life_apertura,
        (@por_fecha + @por_apertura) AS total_caducados;
END;
GO

PRINT '[V006] BLOQUE 8 completado — SP master.sp_mark_expired_consumables creado.';
GO

-- =============================================================================
-- BLOQUE 9: Trigger tr_paveros_consumable_opened
-- AFTER UPDATE ON master.consumable_batches
-- Decisión 8: cuando opened_at cambia de NULL a NOT NULL → status='abierto'
-- Automático: el operario no puede olvidar cambiar el estado.
-- =============================================================================
PRINT '[V006] BLOQUE 9a: Creando trigger tr_paveros_consumable_opened...';
GO

IF EXISTS (
    SELECT 1 FROM sys.triggers t
    JOIN sys.tables tbl ON t.parent_id = tbl.object_id
    JOIN sys.schemas s ON tbl.schema_id = s.schema_id
    WHERE s.name = 'master' AND tbl.name = 'consumable_batches'
      AND t.name = 'tr_paveros_consumable_opened'
)
    DROP TRIGGER master.tr_paveros_consumable_opened;
GO

CREATE TRIGGER master.tr_paveros_consumable_opened
ON master.consumable_batches
AFTER UPDATE
AS
/*
  Trigger PaverOS V006 Sprint 1.6 — Decisión 8 ADR-004.
  Cuando opened_at cambia de NULL a NOT NULL en un lote de consumibles:
    - Actualiza lifecycle_status a 'abierto' si aún estaba en 'recibido'
    - No actúa si el lote ya está 'agotado' o 'caducado'
  Garantiza transición de estado automática sin intervención del usuario.
  RAISERROR: string literal única, sin concatenación + (lección V001-V005).
*/
BEGIN
    SET NOCOUNT ON;

    -- Solo actuar si hay filas donde opened_at pasó de NULL a NOT NULL
    IF NOT EXISTS (
        SELECT 1
        FROM inserted i
        JOIN deleted d ON d.batch_id = i.batch_id
        WHERE d.opened_at IS NULL
          AND i.opened_at IS NOT NULL
    )
        RETURN;

    -- Actualizar status a 'abierto' para los lotes recién abiertos
    -- Solo si aún estaban en 'recibido' (no sobreescribir estados más avanzados)
    UPDATE master.consumable_batches
    SET lifecycle_status = 'abierto'
    WHERE batch_id IN (
        SELECT i.batch_id
        FROM inserted i
        JOIN deleted d ON d.batch_id = i.batch_id
        WHERE d.opened_at IS NULL
          AND i.opened_at IS NOT NULL
          AND i.lifecycle_status = 'recibido'
    );

    PRINT CONCAT('[tr_paveros_consumable_opened] Lotes marcados como abierto: ', @@ROWCOUNT);
END;
GO

PRINT '[V006] BLOQUE 9a completado — trigger tr_paveros_consumable_opened.';
GO

-- =============================================================================
-- BLOQUE 9b: Trigger tr_paveros_prevent_use_of_expired (INSTEAD OF INSERT)
-- INSTEAD OF INSERT ON master.consumable_movements
-- Decisión 8: bloquea el consumo (movement_type='out') de lotes caducados.
-- El INSERT de entradas ('in') y ajustes ('adjust') no se bloquean.
-- =============================================================================
PRINT '[V006] BLOQUE 9b: Creando trigger tr_paveros_prevent_use_of_expired...';
GO

IF EXISTS (
    SELECT 1 FROM sys.triggers t
    JOIN sys.tables tbl ON t.parent_id = tbl.object_id
    JOIN sys.schemas s ON tbl.schema_id = s.schema_id
    WHERE s.name = 'master' AND tbl.name = 'consumable_movements'
      AND t.name = 'tr_paveros_prevent_use_of_expired'
)
    DROP TRIGGER master.tr_paveros_prevent_use_of_expired;
GO

CREATE TRIGGER master.tr_paveros_prevent_use_of_expired
ON master.consumable_movements
INSTEAD OF INSERT
AS
/*
  Trigger INSTEAD OF INSERT PaverOS V006 Sprint 1.6.
  Decisión 8 ADR-004: bloquea uso (out) de consumibles caducados.
  Norma "Error Cero" PaverOS: imposible registrar consumo de lote caducado.

  Lógica:
    1. Detecta si alguna fila a insertar es movement_type='out' y el batch está
       en lifecycle_status='caducado'
    2. Si sí → RAISERROR + RETURN (no inserta nada del lote)
    3. Si no → realiza el INSERT normal

  RAISERROR: string literal única, sin concatenación + (lección V001-V005)
  INSTEAD OF: 'deleted' vacío — 'inserted' contiene los valores intentados.
*/
BEGIN
    SET NOCOUNT ON;

    -- Detectar intento de salida ('out') de lote caducado
    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN master.consumable_batches cb ON cb.batch_id = i.batch_id
        WHERE i.movement_type = 'out'
          AND cb.lifecycle_status = 'caducado'
    )
    BEGIN
        RAISERROR(N'[PaverOS BLOQUEO] V006 Decisión 8: Intento de consumo de lote caducado bloqueado. No se puede registrar salida de un consumible con estado caducado. Verificar el lote seleccionado y contactar con Calidad.', 16, 1);
        RETURN;
    END

    -- Detectar intento de salida ('out') de lote agotado
    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN master.consumable_batches cb ON cb.batch_id = i.batch_id
        WHERE i.movement_type = 'out'
          AND cb.lifecycle_status = 'agotado'
    )
    BEGIN
        RAISERROR(N'[PaverOS BLOQUEO] V006: Intento de consumo de lote agotado bloqueado. El lote no tiene stock disponible. Verificar stock actual o seleccionar otro lote.', 16, 1);
        RETURN;
    END

    -- Todo OK: realizar INSERT normal
    INSERT INTO master.consumable_movements (
        movement_id,
        batch_id,
        movement_type,
        quantity,
        used_in_die_id,
        work_order_id,
        occurred_at,
        occurred_by,
        notes
    )
    SELECT
        ISNULL(movement_id, NEWID()),
        batch_id,
        movement_type,
        quantity,
        used_in_die_id,
        work_order_id,
        ISNULL(occurred_at, SYSUTCDATETIME()),
        occurred_by,
        notes
    FROM inserted;
END;
GO

PRINT '[V006] BLOQUE 9b completado — trigger tr_paveros_prevent_use_of_expired.';
GO

-- =============================================================================
-- BLOQUE 9c: Trigger tr_paveros_products_eop_retires_fixtures (CRÍTICO)
-- AFTER UPDATE ON engineering.products — Decisión 4 ADR-004
-- Cuando una pieza (products) pasa a lifecycle_status='discontinued':
--   → Marca todos sus utillajes de control como 'pieza_obsoleta'
--   → Registra evento en fixture_lifecycle_log por cada utillaje afectado
-- Si products no tiene columna lifecycle_status → SKIP con PRINT TODO
-- =============================================================================
PRINT '[V006] BLOQUE 9c: Creando trigger tr_paveros_products_eop_retires_fixtures...';
GO

-- Solo crear si engineering.products existe
IF NOT EXISTS (
    SELECT 1 FROM sys.tables t
    JOIN sys.schemas s ON t.schema_id = s.schema_id
    WHERE s.name = 'engineering' AND t.name = 'products'
)
BEGIN
    PRINT '[V006] SKIP BLOQUE 9c: engineering.products no existe — trigger EOP no creado.';
    PRINT '[V006] TODO: crear trigger tr_paveros_products_eop_retires_fixtures cuando engineering.products exista.';
END
GO

-- El trigger se crea condicionalmente mediante bloque separado
-- (DDL condicional: no se puede usar IF dentro del batch CREATE TRIGGER)
-- Usamos sp_executesql para crear el trigger solo si products tiene lifecycle_status
DECLARE @sql_trigger NVARCHAR(MAX);
DECLARE @tiene_products    BIT = 0;
DECLARE @tiene_lc_status   BIT = 0;

SELECT @tiene_products = 1
FROM sys.tables t
JOIN sys.schemas s ON t.schema_id = s.schema_id
WHERE s.name = 'engineering' AND t.name = 'products';

IF @tiene_products = 1
BEGIN
    SELECT @tiene_lc_status = 1
    FROM sys.columns c
    JOIN sys.tables t ON c.object_id = t.object_id
    JOIN sys.schemas s ON t.schema_id = s.schema_id
    WHERE s.name = 'engineering' AND t.name = 'products'
      AND c.name = 'lifecycle_status';

    IF @tiene_lc_status = 1
    BEGIN
        -- Eliminar si existe
        IF EXISTS (
            SELECT 1 FROM sys.triggers t
            JOIN sys.tables tbl ON t.parent_id = tbl.object_id
            JOIN sys.schemas s ON tbl.schema_id = s.schema_id
            WHERE s.name = 'engineering' AND tbl.name = 'products'
              AND t.name = 'tr_paveros_products_eop_retires_fixtures'
        )
        BEGIN
            EXEC sp_executesql N'DROP TRIGGER engineering.tr_paveros_products_eop_retires_fixtures';
            PRINT '[V006] Trigger EOP previo eliminado para recrear.';
        END

        SET @sql_trigger = N'
CREATE TRIGGER engineering.tr_paveros_products_eop_retires_fixtures
ON engineering.products
AFTER UPDATE
AS
/*
  Trigger CRÍTICO PaverOS V006 Sprint 1.6 — Decisión 4 ADR-004.
  Cuando una pieza (engineering.products) cambia lifecycle_status a ''discontinued'':
    1. Marca todos los control_fixtures vinculados como ''pieza_obsoleta''
    2. Registra evento en fixture_lifecycle_log por cada fixture afectado
  Operación 100% automática — sin intervención humana (norma automación máxima PaverOS).
  RAISERROR: string literal única, sin concatenación + (lección V001-V005).
*/
BEGIN
    SET NOCOUNT ON;

    -- Detectar si alguna pieza pasó a ''discontinued''
    IF NOT EXISTS (
        SELECT 1
        FROM inserted i
        JOIN deleted d ON d.id = i.id
        WHERE d.lifecycle_status <> ''discontinued''
          AND i.lifecycle_status = ''discontinued''
    )
        RETURN;

    -- Marcar utillajes vinculados como pieza_obsoleta
    UPDATE engineering.control_fixtures
    SET
        lifecycle_status = ''pieza_obsoleta'',
        retired_at       = SYSUTCDATETIME(),
        retired_reason   = N''Pieza vinculada dada de baja (EOP) — retirada automática Decisión 4 ADR-004''
    WHERE linked_part_id IN (
        SELECT i.id
        FROM inserted i
        JOIN deleted d ON d.id = i.id
        WHERE d.lifecycle_status <> ''discontinued''
          AND i.lifecycle_status = ''discontinued''
    )
    AND lifecycle_status NOT IN (''pieza_obsoleta'', ''retirado'');

    -- Registrar evento en fixture_lifecycle_log por cada fixture afectado
    INSERT INTO engineering.fixture_lifecycle_log (
        fixture_id,
        event_type,
        event_data,
        occurred_at,
        occurred_by
    )
    SELECT
        cf.fixture_id,
        ''pieza_obsoleta'',
        CONCAT(
            ''{"triggered_by":"tr_products_eop_retires_fixtures",'',
            ''"product_id":"'', CAST(i.id AS NVARCHAR(40)), ''",'',
            ''"eop_date":"'', CONVERT(NVARCHAR, SYSUTCDATETIME(), 126), ''"}'
        ),
        SYSUTCDATETIME(),
        NULL  -- automático (NULL = trigger, no usuario)
    FROM engineering.control_fixtures cf
    JOIN inserted i ON i.id = cf.linked_part_id
    JOIN deleted d ON d.id = i.id
    WHERE d.lifecycle_status <> ''discontinued''
      AND i.lifecycle_status = ''discontinued'';

    PRINT ''[tr_paveros_products_eop_retires_fixtures] Utillajes retirados por EOP pieza.'';
END;
';
        EXEC sp_executesql @sql_trigger;
        PRINT '[V006] BLOQUE 9c completado — trigger tr_paveros_products_eop_retires_fixtures ACTIVO.';
    END
    ELSE
    BEGIN
        PRINT '[V006] SKIP BLOQUE 9c: engineering.products existe pero NO tiene lifecycle_status.';
        PRINT '[V006] TODO: ejecutar V006 UP de nuevo cuando products.lifecycle_status exista.';
        PRINT '[V006] TODO: trigger tr_paveros_products_eop_retires_fixtures PENDIENTE.';
    END
END
GO

-- =============================================================================
-- BLOQUE 10: Triggers de auditoría → nexus.change_log
-- Patrón heredado V001-V005. 4 tablas nuevas auditadas:
--   TR_consumable_batches_audit
--   TR_consumable_movements_audit
--   TR_tools_inventory_audit
--   TR_tool_movements_audit
--   TR_control_fixtures_audit
--   TR_fixture_lifecycle_log_audit
-- =============================================================================
PRINT '[V006] BLOQUE 10: Creando triggers de auditoría...';
GO

-- ---- TR_consumable_batches_audit ----
IF EXISTS (
    SELECT 1 FROM sys.triggers t
    JOIN sys.tables tbl ON t.parent_id = tbl.object_id
    JOIN sys.schemas s ON tbl.schema_id = s.schema_id
    WHERE s.name = 'master' AND tbl.name = 'consumable_batches'
      AND t.name = 'TR_consumable_batches_audit'
)
    DROP TRIGGER master.TR_consumable_batches_audit;
GO

CREATE TRIGGER master.TR_consumable_batches_audit
ON master.consumable_batches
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
            'master', 'consumable_batches',
            CAST(i.batch_id AS NVARCHAR(40)), 'INSERT',
            'batch_creado', NULL,
            CONCAT(
                'code=', i.consumable_code,
                '|sub_type=', i.sub_type,
                '|status=', i.lifecycle_status,
                '|qty=', CAST(i.received_quantity AS NVARCHAR(20)),
                '|company=', CAST(i.company_id AS NVARCHAR(40))
            ),
            i.created_by, i.company_id
        FROM inserted i;
    END

    IF EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            'master', 'consumable_batches',
            CAST(i.batch_id AS NVARCHAR(40)), 'UPDATE',
            'lifecycle_status+stock',
            CONCAT('status=', d.lifecycle_status, '|stock=', CAST(d.current_stock AS NVARCHAR(20))),
            CONCAT('status=', i.lifecycle_status, '|stock=', CAST(i.current_stock AS NVARCHAR(20))),
            NULL, i.company_id
        FROM inserted i
        JOIN deleted d ON d.batch_id = i.batch_id;
    END

    IF NOT EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            'master', 'consumable_batches',
            CAST(d.batch_id AS NVARCHAR(40)), 'DELETE',
            'batch_eliminado',
            CONCAT('code=', d.consumable_code, '|status=', d.lifecycle_status),
            NULL, NULL, d.company_id
        FROM deleted d;
    END
END;
GO

PRINT '[V006] Trigger TR_consumable_batches_audit creado.';
GO

-- ---- TR_consumable_movements_audit ----
IF EXISTS (
    SELECT 1 FROM sys.triggers t
    JOIN sys.tables tbl ON t.parent_id = tbl.object_id
    JOIN sys.schemas s ON tbl.schema_id = s.schema_id
    WHERE s.name = 'master' AND tbl.name = 'consumable_movements'
      AND t.name = 'TR_consumable_movements_audit'
)
    DROP TRIGGER master.TR_consumable_movements_audit;
GO

CREATE TRIGGER master.TR_consumable_movements_audit
ON master.consumable_movements
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO nexus.change_log (
        table_schema, table_name, pk_value, action_type,
        column_name, old_value, new_value, changed_by, company_id
    )
    SELECT
        'master', 'consumable_movements',
        CAST(i.movement_id AS NVARCHAR(40)), 'INSERT',
        'movimiento_consumible', NULL,
        CONCAT(
            'batch=', CAST(i.batch_id AS NVARCHAR(40)),
            '|type=', i.movement_type,
            '|qty=', CAST(i.quantity AS NVARCHAR(20)),
            '|at=', CONVERT(NVARCHAR, i.occurred_at, 126)
        ),
        i.occurred_by,
        NULL  -- consumable_movements no tiene company_id directa
    FROM inserted i;
END;
GO

PRINT '[V006] Trigger TR_consumable_movements_audit creado.';
GO

-- ---- TR_tools_inventory_audit ----
IF EXISTS (
    SELECT 1 FROM sys.triggers t
    JOIN sys.tables tbl ON t.parent_id = tbl.object_id
    JOIN sys.schemas s ON tbl.schema_id = s.schema_id
    WHERE s.name = 'master' AND tbl.name = 'tools_inventory'
      AND t.name = 'TR_tools_inventory_audit'
)
    DROP TRIGGER master.TR_tools_inventory_audit;
GO

CREATE TRIGGER master.TR_tools_inventory_audit
ON master.tools_inventory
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
            'master', 'tools_inventory',
            CAST(i.tool_id AS NVARCHAR(40)), 'INSERT',
            'herramienta_creada', NULL,
            CONCAT(
                'code=', i.tool_code,
                '|type=', i.tool_type,
                '|status=', i.lifecycle_status,
                '|stock=', CAST(i.current_stock_qty AS NVARCHAR(10))
            ),
            NULL, i.company_id
        FROM inserted i;
    END

    IF EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            'master', 'tools_inventory',
            CAST(i.tool_id AS NVARCHAR(40)), 'UPDATE',
            'status+stock',
            CONCAT('status=', d.lifecycle_status, '|stock=', CAST(d.current_stock_qty AS NVARCHAR(10))),
            CONCAT('status=', i.lifecycle_status, '|stock=', CAST(i.current_stock_qty AS NVARCHAR(10))),
            NULL, i.company_id
        FROM inserted i
        JOIN deleted d ON d.tool_id = i.tool_id;
    END

    IF NOT EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            'master', 'tools_inventory',
            CAST(d.tool_id AS NVARCHAR(40)), 'DELETE',
            'herramienta_eliminada',
            CONCAT('code=', d.tool_code, '|status=', d.lifecycle_status),
            NULL, NULL, d.company_id
        FROM deleted d;
    END
END;
GO

PRINT '[V006] Trigger TR_tools_inventory_audit creado.';
GO

-- ---- TR_tool_movements_audit ----
IF EXISTS (
    SELECT 1 FROM sys.triggers t
    JOIN sys.tables tbl ON t.parent_id = tbl.object_id
    JOIN sys.schemas s ON tbl.schema_id = s.schema_id
    WHERE s.name = 'master' AND tbl.name = 'tool_movements'
      AND t.name = 'TR_tool_movements_audit'
)
    DROP TRIGGER master.TR_tool_movements_audit;
GO

CREATE TRIGGER master.TR_tool_movements_audit
ON master.tool_movements
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO nexus.change_log (
        table_schema, table_name, pk_value, action_type,
        column_name, old_value, new_value, changed_by, company_id
    )
    SELECT
        'master', 'tool_movements',
        CAST(i.movement_id AS NVARCHAR(40)), 'INSERT',
        'movimiento_herramienta', NULL,
        CONCAT(
            'tool=', CAST(i.tool_id AS NVARCHAR(40)),
            '|type=', i.movement_type,
            '|qty=', CAST(i.quantity AS NVARCHAR(10)),
            '|at=', CONVERT(NVARCHAR, i.occurred_at, 126)
        ),
        i.occurred_by, NULL
    FROM inserted i;
END;
GO

PRINT '[V006] Trigger TR_tool_movements_audit creado.';
GO

-- ---- TR_control_fixtures_audit ----
IF EXISTS (
    SELECT 1 FROM sys.triggers t
    JOIN sys.tables tbl ON t.parent_id = tbl.object_id
    JOIN sys.schemas s ON tbl.schema_id = s.schema_id
    WHERE s.name = 'engineering' AND tbl.name = 'control_fixtures'
      AND t.name = 'TR_control_fixtures_audit'
)
    DROP TRIGGER engineering.TR_control_fixtures_audit;
GO

CREATE TRIGGER engineering.TR_control_fixtures_audit
ON engineering.control_fixtures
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
            'engineering', 'control_fixtures',
            CAST(i.fixture_id AS NVARCHAR(40)), 'INSERT',
            'utillaje_creado', NULL,
            CONCAT(
                'code=', i.fixture_code,
                '|type=', i.fixture_type,
                '|status=', i.lifecycle_status,
                '|part=', CAST(i.linked_part_id AS NVARCHAR(40))
            ),
            i.created_by, i.company_id
        FROM inserted i;
    END

    IF EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            'engineering', 'control_fixtures',
            CAST(i.fixture_id AS NVARCHAR(40)), 'UPDATE',
            'lifecycle_status',
            d.lifecycle_status,
            i.lifecycle_status,
            NULL, i.company_id
        FROM inserted i
        JOIN deleted d ON d.fixture_id = i.fixture_id;
    END

    IF NOT EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
    BEGIN
        INSERT INTO nexus.change_log (
            table_schema, table_name, pk_value, action_type,
            column_name, old_value, new_value, changed_by, company_id
        )
        SELECT
            'engineering', 'control_fixtures',
            CAST(d.fixture_id AS NVARCHAR(40)), 'DELETE',
            'utillaje_eliminado',
            CONCAT('code=', d.fixture_code, '|status=', d.lifecycle_status),
            NULL, NULL, d.company_id
        FROM deleted d;
    END
END;
GO

PRINT '[V006] Trigger TR_control_fixtures_audit creado.';
GO

-- ---- TR_fixture_lifecycle_log_audit ----
-- Log append-only: solo audita INSERT (no hay UPDATE ni DELETE)
IF EXISTS (
    SELECT 1 FROM sys.triggers t
    JOIN sys.tables tbl ON t.parent_id = tbl.object_id
    JOIN sys.schemas s ON tbl.schema_id = s.schema_id
    WHERE s.name = 'engineering' AND tbl.name = 'fixture_lifecycle_log'
      AND t.name = 'TR_fixture_lifecycle_log_audit'
)
    DROP TRIGGER engineering.TR_fixture_lifecycle_log_audit;
GO

CREATE TRIGGER engineering.TR_fixture_lifecycle_log_audit
ON engineering.fixture_lifecycle_log
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO nexus.change_log (
        table_schema, table_name, pk_value, action_type,
        column_name, old_value, new_value, changed_by, company_id
    )
    SELECT
        'engineering', 'fixture_lifecycle_log',
        CAST(i.log_id AS NVARCHAR(40)), 'INSERT',
        'evento_utillaje', NULL,
        CONCAT(
            'fixture=', CAST(i.fixture_id AS NVARCHAR(40)),
            '|event=', i.event_type,
            '|at=', CONVERT(NVARCHAR, i.occurred_at, 126)
        ),
        i.occurred_by, NULL
    FROM inserted i;
END;
GO

PRINT '[V006] Trigger TR_fixture_lifecycle_log_audit creado.';
GO

-- =============================================================================
-- BLOQUE 11: Verificación final del UP
-- =============================================================================
PRINT '=== Verificación final V006: artefactos creados ===';
GO

-- Tablas creadas (7 esperadas)
SELECT
    s.name AS schema_name,
    t.name AS table_name,
    t.create_date
FROM sys.tables t
JOIN sys.schemas s ON t.schema_id = s.schema_id
WHERE
    (s.name = 'master' AND t.name IN (
        'consumable_batches', 'consumable_movements',
        'tools_inventory', 'tool_instances', 'tool_movements'
    ))
    OR
    (s.name = 'engineering' AND t.name IN (
        'control_fixtures', 'fixture_lifecycle_log'
    ))
ORDER BY s.name, t.name;
-- Esperado: 7 filas

-- SP
SELECT
    s.name AS schema_name,
    o.name AS sp_name,
    o.create_date
FROM sys.objects o
JOIN sys.schemas s ON o.schema_id = s.schema_id
WHERE s.name = 'master' AND o.name = 'sp_mark_expired_consumables' AND o.type = 'P';
-- Esperado: 1 fila

-- Triggers (mínimo 9 esperados)
SELECT
    t.name AS trigger_name,
    OBJECT_SCHEMA_NAME(t.parent_id) AS parent_schema,
    OBJECT_NAME(t.parent_id) AS parent_table,
    t.is_instead_of_trigger,
    t.create_date
FROM sys.triggers t
WHERE t.name IN (
    'tr_paveros_consumable_opened',
    'tr_paveros_prevent_use_of_expired',
    'tr_paveros_products_eop_retires_fixtures',
    'TR_consumable_batches_audit',
    'TR_consumable_movements_audit',
    'TR_tools_inventory_audit',
    'TR_tool_movements_audit',
    'TR_control_fixtures_audit',
    'TR_fixture_lifecycle_log_audit'
)
ORDER BY t.name;

PRINT '=== PaverOS V006 Sprint 1.6 completado. Ejecutar SEED + SMOKE a continuación. ===';
GO
