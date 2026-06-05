---
type: decision_rationale
category: recambios
subcategory: minmax_stock
date: 2026-05-16
director_response: "no, lo coloca el responsable de mantenimiento de troqueles"
question: "¿El Min-Max de stock debe calcularse DINÁMICAMENTE (forecast + estacionalidad)?"
decision: MINMAX_MANUAL_RESPONSABLE_TROQUELES
related: [[../knowledge_base/recambios/04_grietas_y_mejoras_paveros]]
---

# Decisión: Min-Max manual por Responsable Mantenimiento Troqueles

## Pregunta
"¿El Min-Max de stock de recambios debe calcularse DINÁMICAMENTE (forecast golpes + estacionalidad + material chapa) en lugar de valor estático manual?"

## Respuesta Director
**"no, lo coloca el responsable de mantenimiento de troqueles"**

## Decisión vinculante

PaverOS: Min-Max stock es **MANUAL** decidido por el **Responsable de Mantenimiento de Troqueles** de cada empresa.

NO se automatiza con Motor 13 / forecast / IA. La IA puede SUGERIR (propuesta) pero el responsable decide y firma.

### Razón implícita
- Decisión que afecta inventario + capital inmovilizado = decisión humana auditada
- Responsable conoce contexto operativo que IA no puede capturar (proyectos cliente próximos, vacaciones, eventos especiales)
- Coherente con norma de oro [[normas-oro-paveros]] "IA propone, humano decide"
- Coherente con [[feedback-paveros-vs-paverbd-constitutional]] (heredar PaverBD + corregir grietas, no sobre-automatizar)

## Implementación BD PaverOS

```sql
CREATE TABLE master.minimum_stock_levels (
    level_id UNIQUEIDENTIFIER PK,
    item_id UNIQUEIDENTIFIER NOT NULL FK → master.items, -- generaliza recambio/consumible/herramienta
    company_id UNIQUEIDENTIFIER NOT NULL FK → nexus.companies, -- Páver/Relem/Fontime
    min_qty DECIMAL(18,4) NOT NULL,
    max_qty DECIMAL(18,4) NOT NULL,
    reorder_qty DECIMAL(18,4),  -- cuánto pedir cuando se alcanza min
    
    -- Trazabilidad obligatoria
    set_by_user_id UNIQUEIDENTIFIER NOT NULL FK → master.users,
    set_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    rationale NVARCHAR(500), -- por qué este valor (opcional pero recomendado)
    
    -- Versionado histórico (append-only)
    valid_from DATETIME2 NOT NULL,
    valid_to DATETIME2 NULL, -- NULL = vigente
    superseded_by UNIQUEIDENTIFIER NULL FK → master.minimum_stock_levels,
    
    CONSTRAINT chk_min_max CHECK (max_qty >= min_qty),
    CONSTRAINT chk_min_positive CHECK (min_qty >= 0)
);

-- Trigger: solo Responsable Mantenimiento Troqueles puede insertar/cambiar
CREATE TRIGGER tr_minmax_requires_role
ON master.minimum_stock_levels
AFTER INSERT
AS BEGIN
    IF EXISTS (
        SELECT 1 FROM inserted i
        WHERE NOT EXISTS (
            SELECT 1 FROM master.users u
            JOIN master.user_roles ur ON u.user_id = ur.user_id
            WHERE u.user_id = i.set_by_user_id
            AND ur.role_code = 'MANTENIMIENTO_TROQUELES_RESPONSABLE'
        )
    ) BEGIN
        RAISERROR('Solo el Responsable de Mantenimiento de Troqueles puede establecer Min-Max stock.', 16, 1);
        ROLLBACK;
    END
END;

-- Vista: nivel vigente actual
CREATE VIEW master.v_current_min_stock AS
SELECT * FROM master.minimum_stock_levels
WHERE valid_to IS NULL;

-- Histórico cambios append-only
CREATE TRIGGER tr_minmax_append_only
ON master.minimum_stock_levels
INSTEAD OF UPDATE
AS BEGIN
    -- Si quiere cambiar valor → cerrar el vigente + insertar nuevo
    UPDATE l SET valid_to = SYSUTCDATETIME(), superseded_by = i.level_id
    FROM master.minimum_stock_levels l
    JOIN deleted d ON l.level_id = d.level_id
    JOIN inserted i ON i.item_id = d.item_id AND i.company_id = d.company_id;
    -- (NO se permite UPDATE puro)
END;
```

## Rol de la IA local

La IA local (cuando paverbd-experts esté operativo) puede:

1. **Analizar consumo histórico** y detectar:
   - Componentes con frecuencia alta de stock-out
   - Componentes con sobre-stock crónico
   - Patrones estacionales (winter spike, etc.)

2. **Sugerir ajustes** al Responsable de Mantenimiento de Troqueles:
   - Bandeja "propuestas Min-Max" semanales
   - Cada propuesta: item + valor actual + valor sugerido + razón + ahorro esperado
   - HITL obligatorio: Responsable acepta/rechaza/modifica

3. **NUNCA cambiar Min-Max automáticamente** sin firma del Responsable

Tabla `ai.action_proposals` ya existe (descubierto sesión hoy) → tipo `minmax_adjustment_suggestion`.

## Diferencia con propuesta Rol 9 (Análisis Destructivo Feb 2026)

| Aspecto | Propuesta Rol 9 (rechazada) | Decisión Director |
|---|---|---|
| Cálculo Min-Max | Automático con Motor 13 | Manual |
| Decisor | Algoritmo + estacionalidad | Responsable Mantenimiento Troqueles |
| IA | Calcula y aplica | Calcula y SUGIERE; humano decide |
| Trazabilidad | Algoritmo | Persona responsable nombrada |

## Lecciones

- Director no quiere automatizar TODO. Algunas decisiones operativas críticas son humanas por definición.
- IA = asistente, NO sustituto del responsable
- Responsabilidad clara > optimización opaca
- Coherente con `feedback_normas_oro_paveros.md` (HITL siempre)

## Decisión derivada PENDIENTE
- ¿Hay un único "Responsable Mantenimiento Troqueles" por empresa o varios?
- ¿Cuál es la frecuencia recomendada de revisión Min-Max? (mensual? trimestral?)
- (Para próxima sesión Mantenimiento en profundidad)

Ver también [[../knowledge_base/recambios/04_grietas_y_mejoras_paveros]] (grieta B Rol 9), [[../../memory/feedback_normas_oro_paveros]].
