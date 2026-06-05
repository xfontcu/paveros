---
type: decision_rationale
category: recambios
subcategory: ciclo_vida_por_categoria
date: 2026-05-16
director_response: "no, el utillaje de control tiene la misma vida util que la pieza que se estampa"
question: "¿Las 4 categorías (recambio, consumible, herramienta, utillaje de control) comparten los mismos 8 estados ciclo vida MC-17?"
decision: CICLOS_DISTINTOS_POR_CATEGORIA + UTILLAJE_VINCULADO_A_PIEZA
related: [[2026-05-16_estados_ciclo_vida_recambio]], [[2026-05-16_taxonomia_4_categorias]]
---

# Decisión: Cada categoría su propio ciclo de vida + utillaje vinculado a pieza

## Pregunta
"¿Las 4 categorías (recambio, consumible, herramienta, utillaje de control) comparten los mismos 8 estados ciclo vida MC-17?"

## Respuesta Director
**"no, el utillaje de control tiene la misma vida util que la pieza que se estampa"**

## Decisión vinculante

### 1. NO comparten ciclo unificado
Cada una de las 4 categorías tendrá su propio set de estados ciclo vida en PaverOS.

### 2. UTILLAJE DE CONTROL tiene ciclo VINCULADO A PIEZA
- Vida útil utillaje = vida útil de la pieza que controla
- Cuando pieza se discontinúa (cliente OEM la deja de fabricar) → utillaje se retira automáticamente
- NO se desgasta por uso físico (como un punzón) — se desgasta por obsolescencia de la pieza

## Implicaciones técnicas PaverOS

### Tabla `engineering.control_fixtures` (CREAR)
- FK obligatorio `linked_part_id` → `engineering.products`
- Cuando `products.lifecycle_status` cambia a `discontinued`:
  - Trigger automático actualiza `control_fixtures.status = 'retired_by_part_discontinuation'`
  - Notificación a Calidad: "utillaje X retirado por obsolescencia pieza Y"

### Estados ciclo vida del UTILLAJE DE CONTROL (PROPUESTA INICIAL)
1. `recibido` o `fabricado` (creado interno taller Ingeniería)
2. `calibrado_inicial` (MSA inicial OK — Cara 3 Metrología)
3. `liberado_a_calidad` (transferido a Calidad de la empresa que lo usa)
4. `en_uso` (instalado en línea de inspección)
5. `calibracion_periodica` (cada N meses según IATF)
6. `reparado` (tras detección desviación calibración)
7. `pieza_obsoleta` (cliente OEM discontinuó la pieza)
8. `retirado` (fin vida útil — ya no se usa)

→ Modelo PROPUESTO 8 estados. PENDIENTE validar con Director.

### Estados ciclo vida de OTRAS 3 categorías
- **RECAMBIO**: ya validado, 8 estados MC-17 (ver [[2026-05-16_estados_ciclo_vida_recambio]])
- **CONSUMIBLE**: PENDIENTE definir (próximas preguntas)
- **HERRAMIENTA**: PENDIENTE definir (próximas preguntas)

## Tabla BD destino propuesta

```sql
CREATE TABLE engineering.control_fixtures (
    fixture_id UNIQUEIDENTIFIER PK,
    fixture_code NVARCHAR(50) UNIQUE NOT NULL,
    linked_part_id UNIQUEIDENTIFIER NOT NULL FK → engineering.products,  -- vínculo crítico
    fixture_type NVARCHAR(20) CHECK IN ('go_no_go','cmm_3d','visual','laser','sensorized'),
    msa_status NVARCHAR(20),
    next_calibration_due DATE,
    lifecycle_status NVARCHAR(30),  -- 8 estados propuestos arriba
    ...
);

-- Trigger automático
CREATE TRIGGER tr_products_discontinuation_retires_fixtures
ON engineering.products
AFTER UPDATE
AS
BEGIN
    IF UPDATE(lifecycle_status)
    BEGIN
        UPDATE engineering.control_fixtures
        SET lifecycle_status = 'retired_by_part_discontinuation',
            updated_at = SYSUTCDATETIME()
        FROM engineering.control_fixtures cf
        JOIN inserted i ON cf.linked_part_id = i.product_id
        JOIN deleted d ON d.product_id = i.product_id
        WHERE i.lifecycle_status = 'discontinued'
        AND d.lifecycle_status != 'discontinued';
    END
END
```

## Lecciones

- **Utillaje de control NO es recambio operativo** — es metrología vinculada al cliente
- Vida útil definida por **obsolescencia comercial**, no por desgaste físico
- Trigger BD garantiza coherencia automática (humano no puede olvidarse de retirar utillaje)
- Norma de oro: "automatización máxima — humano no puede cometer error" [[normas-oro-paveros]]

Ver también [[../knowledge_base/recambios/01_modelo_conceptual]] (modelo conceptual), [[../knowledge_base/ingenieria/03_metrologia_calibracion]] (Cara 3 Ingeniería metrología).
