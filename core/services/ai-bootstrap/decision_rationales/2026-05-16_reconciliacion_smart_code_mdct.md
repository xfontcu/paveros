---
type: decision_rationale
category: recambios
subcategory: codificacion_reconciliacion
date: 2026-05-16
director_response: "si"
question: "¿PaverOS necesita una tabla de reconciliación Smart-Code interno ↔ codificación MDCT contractual?"
decision: TABLA_RECONCILIACION_CODIGOS
related: [[../knowledge_base/recambios/01_modelo_conceptual]], [[../../../memory/project_paverbd_manual_mdct]]
---

# Decisión: Tabla de reconciliación Smart-Code ↔ MDCT

## Pregunta
"¿PaverOS necesita una tabla de reconciliación que traduzca cada Smart-Code interno a su equivalente codificación MDCT contractual (y viceversa)?"

## Respuesta Director
**"si"**

## Decisión vinculante

PaverOS implementa tabla `master.code_translations` que mapea ambas codificaciones de forma auditable:

| Codificación | Patrón | Audiencia |
|---|---|---|
| **Smart-Code interno** | `[A-Z][0-9]{3}` ej `P101` | Operario taller Páver + BD interna |
| **MDCT contractual** | `POSICIÓN-Nº TROQUEL-REVISIÓN-LOTE` ej `3120-2251-01-A025` | Proveedor externo + grabado físico componente + auditoría cliente OEM |

## Implementación BD PaverOS

```sql
CREATE TABLE master.code_translations (
    translation_id UNIQUEIDENTIFIER PK DEFAULT NEWSEQUENTIALID(),
    
    -- Referencia componente instancia
    instance_id UNIQUEIDENTIFIER NOT NULL FK → engineering.component_instances,
    
    -- Codificación 1: Smart-Code interno (siempre presente)
    smart_code NVARCHAR(20) NOT NULL,  -- ej "P101"
    smart_code_position NVARCHAR(4) NOT NULL,  -- "P101"
    smart_code_revision NVARCHAR(2) NOT NULL, -- "01"
    
    -- Codificación 2: MDCT contractual (siempre presente)
    mdct_code NVARCHAR(50) NOT NULL,  -- ej "3120-2251-01-A025"
    mdct_position INT NOT NULL,        -- 3120 (rango MDCT 4.3.1)
    mdct_die_number INT NOT NULL,      -- 2251
    mdct_revision NVARCHAR(2) NOT NULL,-- "01"
    mdct_lot NVARCHAR(20) NOT NULL,    -- "A025"
    
    -- Metadata
    created_at DATETIME2 DEFAULT SYSUTCDATETIME(),
    created_by UNIQUEIDENTIFIER FK,
    
    -- Constraints
    CONSTRAINT uk_instance UNIQUE (instance_id),  -- 1 instance = 1 translation
    CONSTRAINT chk_smart_position_regex CHECK (smart_code_position LIKE '[A-Z][0-9][0-9][0-9]'),
    CONSTRAINT chk_mdct_position_range CHECK (mdct_position BETWEEN 1000 AND 3999),
    CONSTRAINT chk_smart_rev_matches CHECK (smart_code_revision = mdct_revision)
);

-- Vista bidireccional para consultas rápidas
CREATE VIEW master.v_code_lookup AS
SELECT 
    instance_id,
    smart_code,
    mdct_code,
    -- Función reversa: dado MDCT → encontrar Smart-Code
    -- y viceversa
    CONCAT(smart_code_position, '-', smart_code_revision) AS smart_full,
    CONCAT(mdct_position, '-', mdct_die_number, '-', mdct_revision, '-', mdct_lot) AS mdct_full
FROM master.code_translations;

-- Índices búsqueda rápida
CREATE INDEX ix_smart_code ON master.code_translations(smart_code);
CREATE INDEX ix_mdct_code ON master.code_translations(mdct_code);
CREATE INDEX ix_mdct_die_position ON master.code_translations(mdct_die_number, mdct_position);
```

### Mapeo posiciones (validación cross-codificación)

| Smart-Code prefix | MDCT rango | Tipo |
|---|---|---|
| P (Punzón) | 3200-3299 (superior) o 1100-1199 (inferior) | Punzón corte/doblado |
| M (Matriz) | 1000-1099 | Matriz inferior |
| R (Resorte) | 1500+ / 2500+ / 3500+ | Normalizado (depende nivel) |
| G, H, S, C, D, E (otros normalizados) | 1500+ / 2500+ / 3500+ | Normalizado |
| ... | ... | ... |

Tabla auxiliar `master.smart_code_to_mdct_position_rules` define las reglas de mapeo (mantenible por Ingeniería).

### Función de conversión bidireccional
```sql
CREATE FUNCTION fn_smart_to_mdct(@instance_id UNIQUEIDENTIFIER)
RETURNS NVARCHAR(50) AS BEGIN
    DECLARE @mdct NVARCHAR(50);
    SELECT @mdct = mdct_code FROM master.code_translations WHERE instance_id = @instance_id;
    RETURN @mdct;
END;

CREATE FUNCTION fn_mdct_to_smart(@mdct_code NVARCHAR(50))
RETURNS NVARCHAR(20) AS BEGIN
    DECLARE @smart NVARCHAR(20);
    SELECT TOP 1 @smart = smart_code FROM master.code_translations WHERE mdct_code = @mdct_code;
    RETURN @smart;
END;
```

## Workflow operativo

### Al crear instancia (recambio nuevo)
1. Sistema asigna Smart-Code automáticamente (basado en die_components.position_code)
2. Sistema CALCULA MDCT code automáticamente (basado en die_components.mdct_position + die_number + revision)
3. Inserta translation en `master.code_translations`
4. Grabado físico del componente usa MDCT code (cumple contrato proveedor + cliente OEM)

### Al consultar componente
- **Operario** ve Smart-Code (P101) → BD lo traduce internamente
- **Proveedor** recibe MDCT (3120-2251-01-A025) → BD lo busca por mdct_code
- **Auditor IATF/OEM** ve ambos → reconciliación auditable

## Lecciones

- 2 codificaciones legítimas coexisten con DISEÑO consciente (no deuda)
- Reconciliación EXPLÍCITA en BD > traducción mental humana propensa a error
- Función reversible garantiza consultas en cualquier dirección
- Reglas de mapeo MANTENIBLES (no hardcoded) por Ingeniería

## Decisión derivada
- ¿Quién mantiene las reglas de mapeo Smart-Code prefix → MDCT rango? (Probable: Ingeniería)
- (Para próxima sesión Ingeniería en profundidad)

Ver también [[../knowledge_base/recambios/01_modelo_conceptual]], [[../../../memory/project_paverbd_manual_mdct]] (spec MDCT v6.3).
