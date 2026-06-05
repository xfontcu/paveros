---
type: decision_rationale
category: recambios
subcategory: herramientas_lifecycle
date: 2026-05-16
director_response: "no, comprado, afilado y desechado"
question: "¿Las HERRAMIENTAS comparten los mismos 8 estados ciclo vida MC-17 que los recambios?"
decision: HERRAMIENTAS_CICLO_SIMPLE_3_ESTADOS
related: [[2026-05-16_taxonomia_4_categorias]], [[2026-05-16_ciclos_vida_por_categoria]]
---

# Decisión: Herramientas tienen ciclo simplificado de 3 estados

## Pregunta
"¿Las HERRAMIENTAS comparten los mismos 8 estados ciclo vida MC-17 que los recambios?"

## Respuesta Director
**"no, comprado, afilado y desechado"**

## Decisión vinculante

Las HERRAMIENTAS en PaverOS tienen **solo 3 estados** de ciclo de vida:

| # | Estado | Significado |
|---|---|---|
| 1 | **comprado** | Herramienta entra al sistema (compra externa o transfer interno) |
| 2 | **afilado** | Mantenimiento periódico que extiende la vida útil |
| 3 | **desechado** | Fin de vida útil (rotura, desgaste irrecuperable, obsolescencia) |

## Implicaciones BD PaverOS

### Tabla `master.tools_inventory` (PROPUESTA — schema separado o sub-tipo)
```sql
CREATE TABLE master.tools_inventory (
    tool_id UNIQUEIDENTIFIER PK,
    tool_code NVARCHAR(50) UNIQUE,
    description NVARCHAR(200),
    tool_type NVARCHAR(50) CHECK IN ('broca_cnc', 'fresa', 'escariador', 'llave', 'calibre', 'pulidora', ...),
    category_id UNIQUEIDENTIFIER FK → master.item_categories (= HERRAMIENTA),
    purchased_at DATETIME2,
    purchase_order_id UNIQUEIDENTIFIER FK → commercial.orders,
    grinding_count INT DEFAULT 0,         -- contador afilados acumulados
    expected_max_grindings INT,            -- estimación vida útil
    lifecycle_status NVARCHAR(20) CHECK IN ('comprado','afilado','desechado'),
    discarded_at DATETIME2,
    discarded_reason NVARCHAR(200),
    ...
);

CREATE TABLE master.tools_lifecycle_log (
    log_id UNIQUEIDENTIFIER PK,
    tool_id UNIQUEIDENTIFIER NOT NULL FK,
    event_type NVARCHAR(20) NOT NULL CHECK IN ('comprado','afilado','desechado'),
    event_data NVARCHAR(MAX), -- JSON
    occurred_at DATETIME2 DEFAULT SYSUTCDATETIME(),
    occurred_by UNIQUEIDENTIFIER FK,
    hash_prev NVARCHAR(64),
    hash_self NVARCHAR(64),  -- chain SHA-256
    -- TRIGGER INSTEAD OF UPDATE/DELETE bloquea → append-only
    ...
);
```

### Diferencias clave con RECAMBIOS

| Aspecto | RECAMBIO (8 estados MC-17) | HERRAMIENTA (3 estados) |
|---|---|---|
| Estados ciclo | 8 (manufactured/installed/removed/regrind/replaced/inspected/repaired/scrapped) | 3 (comprado/afilado/desechado) |
| Vínculo a troquel | OBLIGATORIO (FK die_id) | NO aplica (herramienta de máquina, no troquel) |
| Estado intermedio "instalado" | SÍ | NO (la herramienta está en uso o no, no "instalada") |
| Estado "reparado" | SÍ | NO (si rota → desechada directamente) |
| Estado "inspeccionado" | SÍ (IATF) | NO típicamente (excepto calibres) |
| Estado "sustituido" | SÍ (componente reemplazado) | NO (concepto no aplica) |

## Lecciones

- Modelo simple > modelo sobre-modelado
- Herramientas son **consumibles de larga duración** con afilados intermedios
- Si rota → desecho directo, NO reparación (no merece la pena)
- Trazabilidad simplificada pero auditable (hash chain mantenido)

## Decisión derivada PENDIENTE
- ¿Trazabilidad individual herramienta por herramienta (con barcode) o solo stock agregado?
- (Próxima pregunta SÍ/NO)

## Mapa final ciclos vida por categoría

| Categoría | Estados ciclo vida | Fuente |
|---|---|---|
| **RECAMBIO** | 8 (MC-17) | [[2026-05-16_estados_ciclo_vida_recambio]] |
| **CONSUMIBLE** | PENDIENTE definir | — |
| **HERRAMIENTA** | **3 (comprado/afilado/desechado)** | ESTE doc |
| **UTILLAJE DE CONTROL** | Vinculado a vida pieza (8 estados propuestos) | [[2026-05-16_ciclos_vida_por_categoria]] |

Ver también [[../knowledge_base/recambios/01_modelo_conceptual]].
