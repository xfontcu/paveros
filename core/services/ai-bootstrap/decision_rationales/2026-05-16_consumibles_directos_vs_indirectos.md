---
type: decision_rationale
category: recambios
subcategory: consumibles
date: 2026-05-16
director_response: "si, los indirectos por lote de compra"
question: "¿PaverOS debe distinguir CONSUMIBLES DIRECTOS (trazabilidad lote obligatoria) de INDIRECTOS (solo stock total)?"
decision: DIRECTOS_LOTE_FABRICANTE + INDIRECTOS_LOTE_COMPRA
related: [[2026-05-16_taxonomia_4_categorias]]
---

# Decisión: 2 sub-tipos consumibles con trazabilidades distintas

## Pregunta
"¿PaverOS debe distinguir formalmente CONSUMIBLES DIRECTOS (trazabilidad lote obligatoria) de INDIRECTOS (solo stock total)?"

## Respuesta Director
**"si, los indirectos por lote de compra"**

## Decisión vinculante

PaverOS tendrá **2 sub-tipos de consumible** con trazabilidades distintas:

### CONSUMIBLE DIRECTO (toca/queda en la pieza estampada)
- **Trazabilidad**: por **lote fabricante** (lote certificado proveedor)
- **Ejemplos**: lubricante estampación, adhesivos, tratamientos superficiales, materiales auxiliares soldadura
- **IATF**: §8.5.2.1 obligatorio
- **Cumple**: PPAP + recall + 8D

### CONSUMIBLE INDIRECTO (no toca la pieza)
- **Trazabilidad**: por **lote de compra** (lote interno Páver, ID de la recepción/PO)
- **Ejemplos**: aceite hidráulico, grasa rodamientos, juntas máquina, tornillería estándar, lubricante CNC
- **IATF**: NO exige lote fabricante, pero Páver SÍ exige lote compra interno
- **Cumple**: auditoría interna + reposición coherente

## Implicaciones BD PaverOS

### Tabla `master.consumables_inventory` (PROPUESTA)
```sql
CREATE TABLE master.consumables_inventory (
    consumable_id UNIQUEIDENTIFIER PK,
    item_code NVARCHAR(50) UNIQUE NOT NULL,
    description NVARCHAR(200) NOT NULL,
    category_id UNIQUEIDENTIFIER FK → master.item_categories (= CONSUMIBLE),
    sub_type NVARCHAR(20) NOT NULL CHECK IN ('directo','indirecto'),
    -- otros campos...
);

CREATE TABLE master.consumable_batches (
    batch_id UNIQUEIDENTIFIER PK,
    consumable_id UNIQUEIDENTIFIER NOT NULL FK,
    batch_type NVARCHAR(20) CHECK IN ('manufacturer','purchase'),
    -- Si DIRECTO: batch_type = 'manufacturer'
    manufacturer_batch_code NVARCHAR(50),    -- NOT NULL si DIRECTO
    manufacturer_certificate_path NVARCHAR(500), -- NOT NULL si DIRECTO
    -- Si INDIRECTO: batch_type = 'purchase'
    purchase_order_id UNIQUEIDENTIFIER FK → commercial.orders, -- NOT NULL si INDIRECTO
    received_at DATETIME2 NOT NULL,
    received_quantity DECIMAL(18,4) NOT NULL,
    consumption_unit NVARCHAR(10), -- ml, kg, ud
    current_stock DECIMAL(18,4),
    -- Constraint check
    CONSTRAINT chk_batch_consistency CHECK (
        (batch_type='manufacturer' AND manufacturer_batch_code IS NOT NULL AND manufacturer_certificate_path IS NOT NULL)
        OR
        (batch_type='purchase' AND purchase_order_id IS NOT NULL)
    )
);

CREATE TABLE master.consumable_movements (
    movement_id UNIQUEIDENTIFIER PK,
    batch_id UNIQUEIDENTIFIER NOT NULL FK,
    movement_type NVARCHAR(20) CHECK IN ('in','out','adjust'),
    quantity DECIMAL(18,4),
    used_in_die_id UNIQUEIDENTIFIER FK → engineering.dies, -- importante si DIRECTO
    used_in_work_order_id UNIQUEIDENTIFIER FK → production.work_orders,
    occurred_at DATETIME2 DEFAULT SYSUTCDATETIME(),
    occurred_by UNIQUEIDENTIFIER FK,
    ...
);
```

### Diferencias clave entre DIRECTO e INDIRECTO

| Aspecto | DIRECTO | INDIRECTO |
|---|---|---|
| Lote tracking | manufacturer_batch_code (proveedor) | purchase_batch_id derivado de PO |
| Certificado | OBLIGATORIO en cada lote | NO requerido |
| Vinculación pieza | FK a die_id o work_order_id | Solo a máquina o agregado |
| IATF | Recall trazable por lote | Stock auditable |
| Workflow recall | Identificar piezas fabricadas con lote X → cuarentena | No aplica |

## Lecciones

- Director sabe diferenciar trazabilidad IATF vs operativa interna
- "Lote de compra" como concepto interno Páver = grouping por PO/recepción
- Decisión balanceada: cumple IATF + no sobrecarga datos para indirectos

## Decisiones derivadas pendientes
- ¿Lista canónica de qué consumibles son DIRECTOS vs INDIRECTOS? (catálogo en BD)
- ¿Estado ciclo vida específico para consumibles? (¿simple: recibido / consumido / agotado?)
- (Para próxima pregunta SÍ/NO)

Ver también [[../knowledge_base/recambios/01_modelo_conceptual]] (taxonomía).
