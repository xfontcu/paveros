---
type: decision_rationale
category: recambios
subcategory: herramientas_trazabilidad
date: 2026-05-16
director_response: "solo stock, aunque podemos dejarlo preparado para que tenga un codigo único"
question: "¿Cada herramienta individual necesita trazabilidad propia (con código único / barcode)?"
decision: STOCK_AGREGADO_DEFAULT + INFRA_OPCIONAL_INDIVIDUAL
related: [[2026-05-16_herramientas_3_estados]]
---

# Decisión: Stock agregado por defecto + infraestructura preparada para barcode individual

## Pregunta
"¿Cada herramienta individual necesita trazabilidad propia (con código único / barcode) o basta trazabilidad agregada de stock?"

## Respuesta Director
**"solo stock, aunque podemos dejarlo preparado para que tenga un codigo único"**

## Decisión vinculante

PaverOS modela herramientas con **PATTERN ESCALABLE**:
- **Por defecto**: stock agregado (simple, rápido, suficiente para el 95% de casos)
- **Preparado**: tabla `tool_instances` desde día 1 (vacía o casi vacía) para activar trazabilidad individual cuando alguna herramienta concreta lo requiera

## Implementación BD PaverOS

```sql
-- Tabla principal: stock agregado por tool_code
CREATE TABLE master.tools_inventory (
    tool_id UNIQUEIDENTIFIER PK,
    tool_code NVARCHAR(50) UNIQUE,
    description NVARCHAR(200),
    tool_type NVARCHAR(50),
    category_id UNIQUEIDENTIFIER FK,  -- = HERRAMIENTA
    current_stock_qty INT,
    avg_grinding_count INT,           -- promedio afilados acumulados (agregado)
    tracking_mode NVARCHAR(20) DEFAULT 'aggregate' CHECK IN ('aggregate','individual'),
    ...
);

-- Tabla preparada (vacía por defecto): activar cuando se necesite individual
CREATE TABLE master.tool_instances (
    instance_id UNIQUEIDENTIFIER PK,
    tool_id UNIQUEIDENTIFIER NOT NULL FK,
    barcode_id NVARCHAR(50) UNIQUE,
    purchased_at DATETIME2,
    grinding_count INT DEFAULT 0,
    expected_max_grindings INT,
    lifecycle_status NVARCHAR(20),
    discarded_at DATETIME2,
    ...
);

-- Movimientos: pueden referenciar al stock agregado O a instance específica
CREATE TABLE master.tool_movements (
    movement_id UNIQUEIDENTIFIER PK,
    tool_id UNIQUEIDENTIFIER NOT NULL FK,       -- siempre referencia agregada
    instance_id UNIQUEIDENTIFIER NULL FK,       -- opcional, si se trackea individual
    movement_type NVARCHAR(20),
    quantity INT,
    occurred_at DATETIME2,
    ...
);
```

## Workflow operativo

### Caso típico (stock agregado)
1. Compra 10 brocas CNC del mismo tool_code → `tools_inventory.current_stock_qty += 10`
2. Operario consume 1 broca → `tool_movements (movement_type='out', qty=1)`
3. Afilado → `tool_movements (movement_type='grinding', qty=1)`
4. Desecho → `tool_movements (movement_type='discard', qty=1)`

### Caso excepcional (herramienta cara/crítica)
1. Compra calibre dimensional de 5000€ → marca `tools_inventory.tracking_mode = 'individual'`
2. Crea entrada en `tool_instances` con barcode único
3. Cada movimiento de ese calibre → referencia `instance_id` específico
4. Historia individual completa: cuándo se afiló, quién, etc.

## Lecciones

- **Pattern correcto**: no sobre-modelar (95% no necesita individual) PERO no dejar el camino bloqueado para el 5% que sí
- **Migración futura sin dolor**: añadir trazabilidad individual a una herramienta concreta = poblar `tool_instances` + cambiar `tracking_mode`. SIN ALTER TABLE.
- Director balancea pragmatismo + visión largo plazo

## Aplicación a otras categorías
Mismo pattern puede aplicar a CONSUMIBLES INDIRECTOS:
- Stock agregado por defecto
- Tabla `instances` preparada por si en futuro algún consumible indirecto requiere trazabilidad individual

Ver también [[2026-05-16_herramientas_3_estados]], [[2026-05-16_consumibles_directos_vs_indirectos]].
