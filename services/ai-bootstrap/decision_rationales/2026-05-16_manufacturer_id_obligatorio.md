---
type: decision_rationale
category: recambios
subcategory: origen_proveedor
date: 2026-05-16
director_response: "es obligatorio"
question: "¿manufacturer_id debe ser OBLIGATORIO (NOT NULL) desde día 1, sin NULL transitorio?"
decision: MANUFACTURER_ID_NOT_NULL_DESDE_DIA_1
related: [[2026-05-16_taxonomia_4_categorias]], [[../knowledge_base/recambios/04_grietas_y_mejoras_paveros]]
---

# Decisión: manufacturer_id NOT NULL obligatorio desde el inicio

## Pregunta
"¿manufacturer_id debe ser OBLIGATORIO (NOT NULL) desde el primer día, sin permitir NULL transitorio?"

## Respuesta Director
**"es obligatorio"** (énfasis Director, no permite NULL ni transitorio)

## Decisión vinculante

PaverOS: `manufacturer_id` es **NOT NULL** desde día 1 en todas las tablas relevantes. Sin valor → INSERT rechazado.

### Cierra grieta Rol 29 IATF (Análisis Destructivo Feb 2026)
> *"¿Cómo diferenciamos un recambio fabricado por un proveedor externo de uno interno dentro del Smart-Code?"*

## Implementación BD PaverOS

### Tabla unificada de fabricantes (internos + externos)
```sql
CREATE TABLE master.manufacturers (
    manufacturer_id UNIQUEIDENTIFIER PK DEFAULT NEWSEQUENTIALID(),
    manufacturer_code NVARCHAR(50) UNIQUE NOT NULL,
    manufacturer_type NVARCHAR(20) NOT NULL CHECK IN ('internal','external'),
    company_id UNIQUEIDENTIFIER FK → nexus.companies, -- si interno: cuál empresa Páver/Relem/Fontime
    supplier_id UNIQUEIDENTIFIER FK → master.suppliers, -- si externo: FK a proveedor
    legal_name NVARCHAR(200),
    quality_certification NVARCHAR(50), -- ej: IATF 16949, ISO 9001
    country_code NCHAR(2),
    is_active BIT DEFAULT 1,
    created_at DATETIME2 DEFAULT SYSUTCDATETIME(),
    CONSTRAINT chk_manufacturer_type CHECK (
        (manufacturer_type='internal' AND company_id IS NOT NULL AND supplier_id IS NULL)
        OR
        (manufacturer_type='external' AND supplier_id IS NOT NULL AND company_id IS NULL)
    )
);
```

### NOT NULL en todas las tablas instance/batch
```sql
-- engineering.component_instances
manufacturer_id UNIQUEIDENTIFIER NOT NULL FK → master.manufacturers

-- master.consumable_batches
manufacturer_id UNIQUEIDENTIFIER NOT NULL FK → master.manufacturers

-- master.tools_inventory
manufacturer_id UNIQUEIDENTIFIER NOT NULL FK → master.manufacturers

-- engineering.control_fixtures
manufacturer_id UNIQUEIDENTIFIER NOT NULL FK → master.manufacturers
```

### Sin NULL transitorio
- NO se acepta INSERT con manufacturer_id NULL "para completar luego"
- Cierra circuito de "completaré después" → "nunca se completa"
- Workflow: si se desconoce origen → INVESTIGAR antes de INSERTAR

## Combinación con Categoría (matriz)

| Categoría | Sub-tipo | manufacturer_type permitido |
|---|---|---|
| RECAMBIO | normalizado | both (Dayton, Fibro, Misumi externos / talleres internos) |
| RECAMBIO | fabricado custom | both |
| CONSUMIBLE | directo | both |
| CONSUMIBLE | indirecto | both |
| HERRAMIENTA | (cualquier) | mostly external (rara vez fabricada interna) |
| UTILLAJE DE CONTROL | (todos) | mostly internal (Ingeniería compartida Páver fabrica) |

## Lecciones

- **Norma estricta > flexibilidad permisiva** — Director NO acepta workaround NULL transitorio
- Tabla unificada manufacturers > 2 tablas separadas (suppliers/internal_workshops)
- IATF trazabilidad recall: "¿quién fabricó este recambio?" → SIEMPRE respondible

## Decisión derivada PENDIENTE
- ¿Recambios fabricados EXTERNAMENTE requieren certificado calidad adjunto obligatorio?
- (Próxima pregunta SÍ/NO)

Ver también [[../knowledge_base/recambios/04_grietas_y_mejoras_paveros]] (grieta Rol 29).
