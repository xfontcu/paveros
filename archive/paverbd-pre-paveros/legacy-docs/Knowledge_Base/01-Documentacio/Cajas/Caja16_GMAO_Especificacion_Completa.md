## 📋 TABLA DE CONTENIDOS

1. [Contexto Estratégico](#contexto)
2. [Filosofía PGO (Generosidad Operativa)](#filosofia)
3. [Arquitectura GMAO en PAVER OMEGA OS](#arquitectura)
4. [Requisitos Funcionales Detallados](#requisitos)
5. [Estructura de Tablas SQL](#tablas)
6. [Triggers y Automatismos](#triggers)
7. [Vistas Analíticas](#vistas)
8. [Integraciones Externas](#integraciones)
9. [Índices y Performance](#indices)
10. [Seguridad y Compliance (TISAX L4)](#seguridad)
11. [Entregables Esperados](#entregables)

---

<a name="contexto"></a>

## 1. CONTEXTO ESTRATÉGICO

### Misión de GMAO en PAVER OMEGA OS

GMAO (Gestión de Mantenimiento Asistido por Ordenador) es **UNA CAJA DEPARTAMENTAL** en el ecosistema PAVER que:

✅ **Garantiza continuidad operativa** de máquinas y troqueles  
✅ **Elimina paradas imprevistas** mediante mantenimiento preventivo/predictivo  
✅ **Rastrea costos reales** con precisión de 6 decimales (CHR - Coste Hora Real)  
✅ **Implementa PGO** (Principio de Generosidad Operativa): el siguiente compañero recibe certeza, no dudas  
✅ **Integra IA Hybrid** (Local + Copilot Microsoft) para optimización inteligente  
✅ **Conecta con SAGE** para imputación económica automática  
✅ **Gestiona recambios** (internos + externos) con trazabilidad completa  

### Alcance de GMAO

**INTERVIENE EN:**

- Mecanizado (máquinas CNC, rectificadoras, EDM)
- Montaje (prensas de montaje, máquinas de precisión)
- Estampación/Producción (prensas, servos, equipos)

**INFORMA A:**

- Diseño: Degradación de troquel → versión nueva recomendada
- Calidad: Defectos vinculados a troquel → OF incidencia
- Comercial: Troquel con paradas frecuentes → impacto en delivery

**SEDES:**

- PAVER (Granollers)
- RELEM (Muntatge)
- FONTIME (Sant Fruitós)
- Proveedores europeos + no-europeos (trackeados vía NEXUS jerárquico)

---

<a name="filosofia"></a>

## 2. FILOSOFÍA PGO (GENEROSIDAD OPERATIVA)

### Principios Rectores

```
PRINCIPIO 1: "Hacerlo bien a la primera es para uno mismo; 
             dejarlo preparado para el siguiente es para el Grupo"

PRINCIPIO 2: Solo Aditivo — Prohibido borrar/eliminar datos. 
             Histórico inmutable de 50 años.

PRINCIPIO 3: Dato como Árbitro Imparcial — 
             Misma cifra en Producción, Calidad, Finanzas, Mantenimiento.

PRINCIPIO 4: Costo Real con 6 decimales — 
             CHR (Coste Hora Real) + CET (Coste Empresarial Total).

PRINCIPIO 5: Identidad Única (DNI Digital) — 
             Cada técnico es auditable e infalsificable (TISAX L4).

PRINCIPIO 6: Moneda PGO (Tokens) — 
             Técnicos con mejor histórico/generosidad ganan tokens (gamificación).

PRINCIPIO 7: Seguridad Primero — 
             Sistema bloquea operaciones si hay riesgo para persona/máquina/calidad.
```

### Cómo GMAO Implementa PGO

1. **Identidad Única**: Cada técnico = DNI Digital + CHR asignado
2. **Trazabilidad Completa**: Cada afilado, cada parada, cada consumo de recambio → auditable
3. **Histórico Inmutable**: Versiones de diseño, versiones de parámetros, versiones de mantenimiento
4. **Dato Árbitro**: Mismo dato de paradas en Producción y Finanzas (no hay discrepancias)
5. **Automatismo Responsable**: IA propone, Responsable aprueba, Sistema ejecuta
6. **Tokens PGO**: Recompensa a técnicos que hacen mantenimiento preventivo (evita paradas)

---

<a name="arquitectura"></a>

## 3. ARQUITECTURA GMAO EN PAVER OMEGA OS

### Estructura Jerárquica de NEXUS

```
                    NEXUS/cupula PRINCIPAL (Paver Central)
                              ↓
                    ┌─────────┼─────────┐
                    ↓         ↓         ↓
          NEXUS/cupula   NEXUS/cupula   NEXUS/cupula
                PAVER      RELEM      FONTIME
                  ↓         ↓           ↓
              ┌───┬───┐  ┌──┴──┐    ┌──┴──┐
              ↓   ↓   ↓  ↓     ↓    ↓     ↓
            MEC MON EST MEC  MON   MEC   MON
           
            
Cada NEXUS de sección enlaza a:
├─ CÚPULA Local (seguridad)
├─ Motores de Cálculo (independientes)
├─ Almacén de Telemetría (IoT - TimescaleDB)
└─ Gestión de Recambios (Warehouse)
```

### Las 4 Cajas de GMAO

```
CAJA 1: MANTENIMIENTO (Planificación)
├─ Planes de mantenimiento por máquina/troquel
├─ Scheduling automático (IA local ordena)
├─ Ratificación por Responsable
└─ OF generadas dinámicamente

CAJA 2: EJECUCIÓN (Operativa)
├─ Técnico abre OF
├─ Sigue checklist (común + específico)
├─ Registra afilados, medidas, consumos
└─ Sistema valida automáticamente

CAJA 3: COSTING (Económico)
├─ CHR de técnico (€/hora con 6 decimales)
├─ Costes de máquina (€/hora)
├─ Costes de recambios (consumo automático)
└─ Imputación a OF y proyecto

CAJA 4: RECAMBIOS (Supply Chain)
├─ Catálogo de componentes (interna/externa)
├─ Stock por almacén descentralizado
├─ Consumo automático desde OF
├─ Reorden automática a SAGE
└─ Integración con proveedores
```

---

<a name="requisitos"></a>

## 4. REQUISITOS FUNCIONALES DETALLADOS

### RF-1: Gestión de Órdenes de Trabajo (OF)

#### RF-1.1: Creación Automática de OF

- Sistema crea OF dinámicamente según demanda (NO plan fijo)
- Codificación: `OF-[empresa][tipo_op][secuencial]`
  - Ejemplo: `OF-1-MECAN-0045` (PAVER, Mecanizado, secuencia 45)
- Campos obligatorios:
  - Tipo operación (MECANIZADO, MONTAJE, AFILADO, MANTENIMIENTO, etc.)
  - Die_id o Asset_id (troquel o máquina)
  - Responsable sección (ratifica)
  - Fecha/hora estimada inicio/fin
  - Pauta vinculada (automática o manual)

#### RF-1.2: Ratificación por Responsable

- Rol: Responsable de Mecanizado, Montaje, Estampación, Mantenimiento
- Puede: Aprobar, Rechazar, Modificar fecha/prioridad
- Sistema: Envía notificación push si > 2h sin ratificar

#### RF-1.3: Asignación Siguiente OF

- IA Local + Responsable ordenan OF
- Criterios de orden:
  - Fecha finalización requerida (cliente)
  - Tiempo estimado de operación
  - Carga trabajo centro (máquinas disponibles)
  - Carga trabajo operarios (CHR disponible)
  - Dependencias (operaciones intermedias)
- Sistema sugiere siguiente OF automáticamente
- Operario ve: "Terminas esta OF → comienza OF-1-STAMP-0048"

#### RF-1.4: Cierre Automático de OF

- Operario marca: "Finalizada"
- Sistema valida:
  - ¿Todos los items críticos del checklist = PASS?
  - SI → Estado: CERRADA, cálculo de costes
  - NO → Alerta: "Revisar items pendientes"
- Pregunta: "¿Operación completada correctamente?"
  - SI → Genera siguiente OF si hay plan
  - NO → Crea OF incidencia (escalada a Engineering)

### RF-2: Checklist de Autocontrol

#### RF-2.1: Estructura de Checklist

```
Cada pauta tiene:
├─ Items COMUNES (todos los troqueles/máquinas)
├─ Items ESPECÍFICOS (por troquel/máquina)
├─ Items CRÍTICOS (bloquean cierre si FAIL)
└─ Items NO-CRÍTICOS (alerta pero continúa)

Tipos de control:
├─ VISUAL: ¿Se ve bien?
├─ DIMENSIONAL: Medir con calibre/micrómetro
├─ MEDIDA: Valor numérico con tolerancia
├─ CONFIRMACIÓN: SI/NO (checklist simple)
```

#### RF-2.2: Validación Automática

- Al registrar medida:
  - SI dentro tolerancia → PASS
  - SI fuera → FAIL + Alerta ROJA (si crítico)
  - SI trend empeorando → Alerta AMARILLA (próximo afilado recomendado)

#### RF-2.3: Mecanizado - Verificación 3D

- De momento: Checklist MANUAL
- Futuro: Visión artificial (máquina con cámara)
  - Compara imagen 3D vs CAD
  - Genera resultados automáticos
  - Si falla → OF incidencia

### RF-3: Gestión de Afilados y Desgaste

#### RF-3.1: Registro de Afilado

```
OF de Afilado registra:
├─ Material removido (mm)
├─ Vida útil restante (calculada)
├─ Técnico responsable (DNI Digital)
├─ Checklist completado
└─ Costes (LABOR + SPARE_PARTS)
```

#### RF-3.2: Cálculo de Vida Útil

```
die_lifecycle_metrics actualiza:
├─ remaining_life_mm = remaining - material_removed
├─ strokes_since_last_sharpening = 0
├─ total_strokes += golpes desde última medición

SI remaining < 2 afilados:
└─ Alerta CRÍTICA: "Troquel próximo a retiro"
```

#### RF-3.3: Histórico de Afilados

- engineering.die_sharpening_log registra cada afilado
- Permite análisis: "Este troquel se degrada 20% más rápido que el promedio"
- IA puede recomendar: "Próximo afilado en 3 días" (predictiva)

### RF-4: OF de Incidencia (Automatización)

#### RF-4.1: Creación Automática

```
EVENTO: Inspector detecta pieza defectuosa en estampación
├─ Checklist item falla: "Dimensión X = 8.52mm (fuera de 8.40-8.50)"
└─ Sistema automáticamente:
   ├─ Crea: OF-1-INC-0001
   ├─ Status: ABIERTA
   ├─ Prioridad: CRÍTICA (defecto detectado)
   └─ Escalada: A Engineering (siempre)
```

#### RF-4.2: Workflow de Decisión (Engineering)

```
Engineering recibe OF incidencia:
├─ Investiga causa raíz
├─ Analiza: die_sharpening_log (¿cuándo se afiló?)
├─ Revisa: quality.non_conformances (¿hay patrón?)
└─ Decide:
   ├─ "Es troquel" → Crea OF-1-MANT-CURAT (reparación)
   ├─ "Es máquina" → Crea OF-1-MANT-MAQUINA (ajuste)
   ├─ "Es operario" → Escala a HR (reentrenamiento)
   └─ "No sé" → Requiere investigation adicional
```

### RF-5: Gestión de Recambios

#### RF-5.1: Solicitud Manual + Automática

```
MANUAL:
├─ Técnico abre app
├─ Selecciona: "Necesito disco de corte modelo X"
└─ Sistema: Reduce stock, genera costing

AUTOMÁTICA:
├─ Stock de disco_corte_X cae a mínimo
├─ Sistema: Alerta "Stock bajo"
├─ Si proveedor interno: Reorden automática
├─ Si proveedor externo: Crea PO en SAGE
└─ Albarán de entrada → Aumenta stock
```

#### RF-5.2: Consumo desde OF

```
Cuando OF de Afilado registra:
├─ Material removido = 0.8mm
├─ Sistema sugiere: "Disco de corte modelo X (usado 0.8mm hoy)"
├─ Sistema autoconsume:
│  ├─ warehouse.spare_parts.stock -= 1
│  ├─ warehouse.inventory_movements += (CONSUME)
│  └─ costing.cost_entries += (SPARE_PARTS, precio_unitario)
└─ Al cerrar OF: Coste incluye recambio
```

#### RF-5.3: Almacén Descentralizado

```
Estructura:
├─ Almacén Central (PAVER/RELEM/FONTIME)
└─ Almacenes por Sección:
   ├─ Mecanizado (stock mínimo de consumibles)
   ├─ Montaje (tornillos, sellos, etc.)
   ├─ Estampación (lubricantes, cooling)
   └─ Mantenimiento (herramientas, discos)

Reposición:
└─ Cuando sección cae a mínimo:
   ├─ Sistema solicita reponer desde central
   └─ Almacén central prepara movimiento
```

#### RF-5.4: Inventario Periódico

- Sistema propone: Inventario mensual
- Técnico cuenta stock físico
- Reconciliación automática
- SI discrepancia > 5%:
  - Alerta a Responsable
  - Investigación de causa (pérdida, error, robo)

#### RF-5.5: Recambios de Urgencia

```
Escenario: Máquina se daña a las 17:45, almacén cierra a las 18:00

Opciones:
├─ Proveedor de urgencia (coste +30%)
├─ Stock de emergencia (guardado separado)
├─ Contactar sede lejana si tienen
└─ Esperar siguiente día

Sistema registra:
├─ Tipo: URGENCIA
├─ Coste adicional: +30%
├─ Tiempo de espera evitado: X horas
└─ ROI: "Urgencia costó +€50 pero evitó €2.000 de parada"
```

### RF-6: Integración SAGE

#### RF-6.1: Generación de PO (Purchase Order)

```
TRIGGER: Stock externo cae a mínimo

Sistema automáticamente:
├─ Identifica proveedor en BD
├─ Valida: ¿Lead time < urgencia?
├─ Crea PO en SAGE:
│  ├─ Código proveedor
│  ├─ Código componente
│  ├─ Cantidad
│  ├─ Precio unitario
│  └─ Empresa (CIF PAVER/RELEM/FONTIME)
└─ SAGE genera número PO + envía a proveedor
```

#### RF-6.2: Recepción de Albarán

```
Proveedor envía albarán (número referencia):
├─ Sistema busca PO en SAGE
├─ Técnico escanea código de barras en almacén
├─ Sistema valida:
│  ├─ ¿Cantidad coincide con PO?
│  ├─ ¿Precio coincide?
│  └─ ¿Componente es correcto?
├─ Actualiza:
│  ├─ warehouse.spare_parts.stock += qty
│  ├─ costing.cost_entries += (PURCHASE, precio total)
│  └─ SAGE: Recepción mercancía OK
└─ Invoice de proveedor → Pago en SAGE
```

### RF-7: IA Hybrid (Local + Copilot)

#### RF-7.1: IA Local (Paver Mind)

```
Funciones:
├─ Proponer siguiente OF basada en carga
├─ Predecir cuándo próximo afilado (ML histórico)
├─ Detectar anomalías (troquel desgasta 30% más rápido)
├─ Sugerir reasignación si técnico está fatigado
├─ Calcular ROI de afilado vs cambio de troquel

Interacción:
└─ Sistema propone → Responsable valida → Sistema ejecuta
```

#### RF-7.2: Copilot Microsoft 365

```
Integración:
├─ Documentación en Word/SharePoint
├─ Checklists en Excel (vinculados a BD)
├─ Reportes en Power BI (real-time)
└─ Análisis de tendencias (Teams)
```

### RF-8: Tokens PGO (Gamificación)

#### RF-8.1: Generación de Tokens

```
Técnico A hace:
├─ Afilado preventivo a tiempo → +5 tokens
├─ Detecta problema proactivamente → +10 tokens
├─ Cero defectos en histórico → +20 tokens
├─ Ayuda a colega (PGO) → +15 tokens

Técnico B hace:
├─ Mantenimiento correctivo (arregla avería) → +2 tokens
├─ Defecto vinculado a su trabajo → -5 tokens
└─ Retraso > 2h sin justificación → -3 tokens
```

#### RF-8.2: Beneficios de Tokens

```
Tokens pueden canjearse por:
├─ Formación adicional
├─ Ascenso a Mentor (O en escala ILUO)
├─ Reconocimiento público en dashboard
├─ Bonificación al final de año (gestión RRHH)
└─ Prioridad en vacaciones/turnos
```

### RF-9: Versiones y Trazabilidad

#### RF-9.1: Versiones de Troquel

```
Cada troquel tiene:
├─ design_version (1, 2, 3... cambios cliente)
├─ manufacturing_version (cómo se fabrica)
├─ parameter_version (presión, vel, temp evoluciona)
└─ maintenance_version (histórico afilados)

Cada OF vinculada a:
├─ die_id
├─ design_version_id
├─ parameter_version_id
└─ maintenance_baseline (estado al inicio)
```

#### RF-9.2: Comparativa Versiones

```
IA analiza: "Troquel V1 vs Troquel V2"
├─ Paradas: V1 = 12h/mes, V2 = 4h/mes (67% mejora)
├─ Afilados: V1 = cada 80K golpes, V2 = cada 120K (50% mejora)
├─ Coste: V1 = €2.500, V2 = €1.800 (28% reducción)
└─ Conclusión: V2 aprobada para siguiente cliente con ese perfil
```

---

<a name="tablas"></a>

## 5. ESTRUCTURA DE TABLAS SQL

### BLOQUE 1: OPERACIONES Y CODIFICACIÓN

```sql
-- ============================================================
-- 1.1: Tipos de operación (MECANIZADO, MONTAJE, AFILADO, etc.)
-- ============================================================
CREATE TABLE global.operation_types (
    id SERIAL PRIMARY KEY,
    code VARCHAR(30) UNIQUE NOT NULL,
    name VARCHAR(100) NOT NULL,
    description TEXT,
    sequence INT,
    requires_machine BOOLEAN DEFAULT TRUE,
    requires_troquel BOOLEAN DEFAULT FALSE,
    is_gmao_related BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMPTZ DEFAULT NOW()
);
-- Ejemplos: MECAN, MONT, AFILADO, MANTENIMIENTO, MANT_CORRECTIVO, INSPECCION

-- ============================================================
-- 1.2: Configuración de codificación de OF por empresa/operación
-- ============================================================
CREATE TABLE global.of_code_config (
    id SERIAL PRIMARY KEY,
    enterprise_id INT NOT NULL,
    operation_type_id INT NOT NULL REFERENCES global.operation_types(id),
    prefix VARCHAR(20),
    next_sequence BIGINT DEFAULT 1,
    last_generated_code VARCHAR(50),
    last_generated_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    CONSTRAINT uk_enterprise_op UNIQUE (enterprise_id, operation_type_id)
);

-- ============================================================
-- 1.3: Órdenes de Trabajo (MADRE)
-- ============================================================
CREATE TABLE global.work_orders (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    code VARCHAR(50) UNIQUE NOT NULL,
    enterprise_id INT NOT NULL,
    operation_type_id INT NOT NULL REFERENCES global.operation_types(id),
    die_id UUID REFERENCES global.dies(id),
    component_id UUID REFERENCES engineering.die_components(id),
    asset_id UUID REFERENCES global.assets(id),
    parent_of_id UUID REFERENCES global.work_orders(id),
    design_version_id UUID,
    parameter_version_id UUID,
    status VARCHAR(30) CHECK (status IN (
        'PLANIFICADA','RATIFICADA','ABIERTA','EN_PROGRESO',
        'FINALIZADA','CERRADA','INCIDENCIA','CANCELADA'
    )) DEFAULT 'PLANIFICADA',
    assigned_to UUID REFERENCES security.users(id),
    ratified_by UUID REFERENCES security.users(id),
    planned_start TIMESTAMPTZ,
    planned_end TIMESTAMPTZ,
    actual_start TIMESTAMPTZ,
    actual_end TIMESTAMPTZ,
    estimated_duration_minutes INT,
    actual_duration_minutes INT GENERATED ALWAYS AS (
        EXTRACT(EPOCH FROM (actual_end - actual_start))::INT / 60
    ) STORED,
    estimated_cost_eur NUMERIC(15,4),
    actual_cost_eur NUMERIC(15,4) DEFAULT 0,
    is_completed BOOLEAN DEFAULT FALSE,
    completed_by UUID REFERENCES security.users(id),
    completed_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW(),
    CONSTRAINT chk_dates CHECK (planned_start < planned_end OR planned_end IS NULL)
);

CREATE INDEX idx_of_status ON global.work_orders(status);
CREATE INDEX idx_of_asset ON global.work_orders(asset_id, status);
CREATE INDEX idx_of_die ON global.work_orders(die_id, status);
CREATE INDEX idx_of_assigned ON global.work_orders(assigned_to, status);
CREATE INDEX idx_of_enterprise ON global.work_orders(enterprise_id, created_at DESC);
```

### BLOQUE 2: PAUTAS Y CHECKLISTS

```sql
CREATE TABLE global.operation_pauta (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    code VARCHAR(50) NOT NULL,
    operation_type_id INT NOT NULL REFERENCES global.operation_types(id),
    enterprise_id INT,
    version INT NOT NULL DEFAULT 1,
    name VARCHAR(200) NOT NULL,
    description TEXT,
    document_id UUID REFERENCES global.documents(id),
    docuware_url TEXT,
    status VARCHAR(20) CHECK (status IN ('DRAFT','REVIEW','APROBADA','OBSOLETA')) DEFAULT 'DRAFT',
    approved_by UUID REFERENCES security.users(id),
    approved_at TIMESTAMPTZ,
    effective_from DATE,
    effective_until DATE,
    created_by UUID REFERENCES security.users(id),
    created_at TIMESTAMPTZ DEFAULT NOW(),
    CONSTRAINT uk_pauta_version UNIQUE (code, version)
);

CREATE TABLE global.operation_checklist (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    pauta_id UUID NOT NULL REFERENCES global.operation_pauta(id),
    sequence INT NOT NULL,
    item_code VARCHAR(50),
    item_name VARCHAR(200) NOT NULL,
    description TEXT,
    control_type VARCHAR(20) CHECK (control_type IN ('VISUAL','DIMENSIONAL','CONFIRMACION','MEDIDA')),
    expected_value_nominal NUMERIC(12,4),
    expected_value_lower NUMERIC(12,4),
    expected_value_upper NUMERIC(12,4),
    unit VARCHAR(10),
    is_critical BOOLEAN DEFAULT FALSE,
    is_mandatory BOOLEAN DEFAULT TRUE,
    is_applicable_to_all BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    CONSTRAINT uk_pauta_seq UNIQUE (pauta_id, sequence)
);

CREATE TABLE global.work_order_checklist_execution (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    work_order_id UUID NOT NULL REFERENCES global.work_orders(id),
    checklist_item_id UUID NOT NULL REFERENCES global.operation_checklist(id),
    actual_value NUMERIC(12,4),
    is_compliant BOOLEAN,
    result VARCHAR(20) CHECK (result IN ('PASS','FAIL','NA','PENDING')) DEFAULT 'PENDING',
    notes TEXT,
    photo_urls TEXT[],
    measured_at TIMESTAMPTZ,
    measured_by UUID REFERENCES security.users(id),
    CONSTRAINT uk_wo_item UNIQUE (work_order_id, checklist_item_id)
);
```

### BLOQUE 3: AFILADOS Y DESGASTE

```sql
CREATE TABLE engineering.die_sharpening_log (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    die_id UUID NOT NULL REFERENCES global.dies(id),
    work_order_id UUID NOT NULL REFERENCES global.work_orders(id),
    component_id UUID REFERENCES engineering.die_components(id),
    sharpening_date TIMESTAMPTZ DEFAULT NOW(),
    material_removed_mm NUMERIC(8,3) NOT NULL,
    remaining_life_mm NUMERIC(8,3),
    technician_id UUID NOT NULL REFERENCES security.users(id),
    notes TEXT,
    labor_hours NUMERIC(8,2),
    labor_cost_eur NUMERIC(12,4),
    spare_parts_cost_eur NUMERIC(12,4),
    total_cost_eur NUMERIC(15,4),
    created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE engineering.die_lifecycle_metrics (
    die_id UUID PRIMARY KEY REFERENCES global.dies(id),
    total_strokes BIGINT DEFAULT 0,
    strokes_since_last_maintenance BIGINT DEFAULT 0,
    strokes_since_last_sharpening BIGINT DEFAULT 0,
    estimated_end_of_life_strokes BIGINT,
    remaining_estimated_strokes BIGINT GENERATED ALWAYS AS (
        CASE WHEN estimated_end_of_life_strokes IS NULL THEN NULL
             ELSE estimated_end_of_life_strokes - total_strokes END
    ) STORED,
    remaining_life_mm NUMERIC(12,4),
    material_removal_rate_per_100k_strokes NUMERIC(8,4),
    last_stroke_update TIMESTAMPTZ DEFAULT NOW(),
    last_maintenance_date TIMESTAMPTZ,
    last_sharpening_date TIMESTAMPTZ,
    status VARCHAR(20) CHECK (status IN ('ACTIVE','NEAR_EOL','EOL','MAINTENANCE','RETIRED')) DEFAULT 'ACTIVE',
    updated_at TIMESTAMPTZ DEFAULT NOW()
);
```

### BLOQUE 4: OF DE INCIDENCIA

```sql
CREATE TABLE global.work_order_incidents (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    incident_code VARCHAR(50) UNIQUE NOT NULL,
    original_work_order_id UUID REFERENCES global.work_orders(id),
    detected_at TIMESTAMPTZ DEFAULT NOW(),
    detected_by UUID REFERENCES security.users(id),
    defect_type VARCHAR(50),
    severity VARCHAR(20) CHECK (severity IN ('MINOR','MAJOR','CRITICAL')) DEFAULT 'MAJOR',
    escalated_to_engineering BOOLEAN DEFAULT TRUE,
    engineering_assigned_to UUID REFERENCES security.users(id),
    root_cause_analysis TEXT,
    decision VARCHAR(50),
    action_of_id UUID REFERENCES global.work_orders(id),
    resolved_at TIMESTAMPTZ,
    resolved_by UUID REFERENCES security.users(id),
    created_at TIMESTAMPTZ DEFAULT NOW()
);
```

### BLOQUE 5: RECAMBIOS Y WAREHOUSE

```sql
CREATE TABLE global.spare_parts (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    code VARCHAR(50) UNIQUE NOT NULL,
    name VARCHAR(200) NOT NULL,
    category VARCHAR(50),
    is_internal_manufactured BOOLEAN DEFAULT FALSE,
    description TEXT,
    technical_specs TEXT,
    unit VARCHAR(10),
    unit_cost_internal_eur NUMERIC(12,4),
    unit_cost_external_eur NUMERIC(12,4),
    min_stock_qty INT,
    max_stock_qty INT,
    reorder_point INT,
    preferred_supplier_id UUID,
    lead_time_days_internal INT,
    lead_time_days_external INT,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE warehouse.warehouse_locations (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    code VARCHAR(30) UNIQUE NOT NULL,
    name VARCHAR(100) NOT NULL,
    enterprise_id INT NOT NULL,
    section VARCHAR(50),
    location_type VARCHAR(20),
    created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE warehouse.spare_parts_inventory (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    warehouse_location_id UUID NOT NULL REFERENCES warehouse.warehouse_locations(id),
    spare_part_id UUID NOT NULL REFERENCES global.spare_parts(id),
    quantity_on_hand INT DEFAULT 0,
    quantity_reserved INT DEFAULT 0,
    quantity_available INT GENERATED ALWAYS AS (quantity_on_hand - quantity_reserved) STORED,
    last_counted_at TIMESTAMPTZ,
    CONSTRAINT uk_warehouse_part UNIQUE (warehouse_location_id, spare_part_id)
);

CREATE TABLE warehouse.inventory_movements (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    spare_part_id UUID NOT NULL REFERENCES global.spare_parts(id),
    warehouse_location_id UUID NOT NULL REFERENCES warehouse.warehouse_locations(id),
    movement_type VARCHAR(20) CHECK (movement_type IN (
        'ENTRADA_COMPRA','ENTRADA_FABRICACION','SALIDA_CONSUMO',
        'AJUSTE_PERDIDA','AJUSTE_EXCESO','TRANSFERENCIA','DEVOLUCION'
    )),
    quantity INT NOT NULL,
    reference_id UUID,
    reference_type VARCHAR(30),
    recorded_by UUID REFERENCES security.users(id),
    recorded_at TIMESTAMPTZ DEFAULT NOW(),
    notes TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW()
);
```

### BLOQUE 6: CONSUMO Y COSTING

```sql
CREATE TABLE global.work_order_spare_parts_consumed (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    work_order_id UUID NOT NULL REFERENCES global.work_orders(id),
    spare_part_id UUID NOT NULL REFERENCES global.spare_parts(id),
    quantity_consumed NUMERIC(12,3) NOT NULL,
    unit_cost_eur NUMERIC(12,4) NOT NULL,
    total_cost_eur NUMERIC(15,4) GENERATED ALWAYS AS (quantity_consumed * unit_cost_eur) STORED,
    warehouse_location_id UUID REFERENCES warehouse.warehouse_locations(id),
    consumed_at TIMESTAMPTZ DEFAULT NOW(),
    consumed_by UUID REFERENCES security.users(id),
    CONSTRAINT uk_wo_part UNIQUE (work_order_id, spare_part_id)
);

CREATE TABLE costing.cost_entries (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    work_order_id UUID NOT NULL REFERENCES global.work_orders(id),
    cost_type VARCHAR(30) CHECK (cost_type IN (
        'LABOR','MACHINE','SPARE_PARTS','OVERHEAD','ENERGY','OTHER'
    )),
    operator_id UUID REFERENCES security.users(id),
    hours_worked NUMERIC(8,2),
    hourly_rate_eur NUMERIC(10,4),
    asset_id UUID REFERENCES global.assets(id),
    machine_hours NUMERIC(8,2),
    machine_rate_eur NUMERIC(10,4),
    spare_part_id UUID REFERENCES global.spare_parts(id),
    quantity NUMERIC(12,3),
    unit_cost_eur NUMERIC(12,4),
    total_eur NUMERIC(15,4) GENERATED ALWAYS AS (
        CASE
            WHEN cost_type = 'LABOR' THEN hours_worked * hourly_rate_eur
            WHEN cost_type = 'MACHINE' THEN machine_hours * machine_rate_eur
            WHEN cost_type = 'SPARE_PARTS' THEN quantity * unit_cost_eur
            ELSE 0 END
    ) STORED,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    created_by UUID REFERENCES security.users(id)
);
```

### BLOQUE 7: INTEGRACIÓN SAGE

```sql
CREATE TABLE procurement.purchase_orders_to_sage (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    po_code VARCHAR(50) UNIQUE NOT NULL,
    sage_po_number VARCHAR(50),
    sage_sync_status VARCHAR(20) CHECK (sage_sync_status IN (
        'PENDING','SYNCED','ERROR','CANCELLED'
    )) DEFAULT 'PENDING',
    sage_sync_error TEXT,
    supplier_id UUID,
    spare_part_id UUID NOT NULL REFERENCES global.spare_parts(id),
    quantity INT NOT NULL,
    unit_price_eur NUMERIC(12,4),
    total_amount_eur NUMERIC(15,4),
    requested_delivery_date DATE,
    actual_delivery_date DATE,
    albaran_number VARCHAR(50),
    received_quantity INT,
    received_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    created_by UUID REFERENCES security.users(id),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);
```

---

<a name="triggers"></a>

## 6. TRIGGERS Y AUTOMATISMOS

### T-1: Crear OF automáticamente (secuencia + código)

```sql
CREATE OR REPLACE FUNCTION global.fn_create_work_order()
RETURNS TRIGGER AS $$
DECLARE
    v_next_seq BIGINT;
    v_new_code VARCHAR(50);
BEGIN
    SELECT next_sequence INTO v_next_seq
    FROM global.of_code_config
    WHERE enterprise_id = NEW.enterprise_id AND operation_type_id = NEW.operation_type_id
    FOR UPDATE;

    v_new_code := 'OF-' || NEW.enterprise_id || '-' ||
                  (SELECT code FROM global.operation_types WHERE id = NEW.operation_type_id) ||
                  '-' || LPAD(v_next_seq::TEXT, 4, '0');
    NEW.code := v_new_code;

    UPDATE global.of_code_config
    SET next_sequence = v_next_seq + 1, last_generated_code = v_new_code, last_generated_at = NOW()
    WHERE enterprise_id = NEW.enterprise_id AND operation_type_id = NEW.operation_type_id;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_create_of BEFORE INSERT ON global.work_orders
FOR EACH ROW EXECUTE FUNCTION global.fn_create_work_order();
```

### T-2: Validar checklist y crear alertas si FAIL crítico

```sql
CREATE OR REPLACE FUNCTION global.fn_validate_checklist_item()
RETURNS TRIGGER AS $$
DECLARE v_item RECORD; BEGIN
    SELECT * INTO v_item FROM global.operation_checklist WHERE id = NEW.checklist_item_id;
    IF v_item.control_type = 'MEDIDA' THEN
        IF NEW.actual_value BETWEEN v_item.expected_value_lower AND v_item.expected_value_upper THEN
            NEW.is_compliant := TRUE; NEW.result := 'PASS';
        ELSE NEW.is_compliant := FALSE; NEW.result := 'FAIL'; END IF;
    END IF;
    IF NEW.result = 'FAIL' AND v_item.is_critical THEN
        INSERT INTO global.system_alerts (alert_type, severity, source_schema, source_table, source_id, message)
        VALUES ('CHECKLIST_CRITICAL_FAIL','CRITICAL','global','work_order_checklist_execution',
                NEW.id::TEXT, 'CRÍTICO: ' || v_item.item_name || ' FALLÓ. Valor: ' || NEW.actual_value);
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_validate_checklist BEFORE INSERT OR UPDATE ON global.work_order_checklist_execution
FOR EACH ROW EXECUTE FUNCTION global.fn_validate_checklist_item();
```

### T-3: Autoconsume de repuestos al cerrar OF

```sql
-- (función fn_autoconsume_spare_parts): Al pasar OF a CERRADA,
-- reduce stock en warehouse.spare_parts_inventory,
-- inserta en work_order_spare_parts_consumed y crea costing.cost_entries.

CREATE TRIGGER trg_autoconsume_parts AFTER UPDATE ON global.work_orders
FOR EACH ROW EXECUTE FUNCTION global.fn_autoconsume_spare_parts();
```

### T-4: Reorden automática a SAGE cuando stock cae a mínimo

```sql
-- (función fn_auto_reorder_to_sage): Si quantity_on_hand <= min_stock_qty,
-- inserta PO en procurement.purchase_orders_to_sage (PENDING)
-- y emite evento en nexus_master.event_bus.

CREATE TRIGGER trg_auto_reorder AFTER UPDATE ON warehouse.spare_parts_inventory
FOR EACH ROW EXECUTE FUNCTION warehouse.fn_auto_reorder_to_sage();
```

### T-5: Crear OF de Incidencia automáticamente al detectar FAIL crítico

```sql
-- (función fn_create_incident_on_fail): Si checklist item = FAIL + is_critical,
-- inserta en global.work_order_incidents y emite evento CRITICAL en event_bus
-- para escalada inmediata a Engineering.

CREATE TRIGGER trg_incident_on_fail AFTER INSERT OR UPDATE ON global.work_order_checklist_execution
FOR EACH ROW EXECUTE FUNCTION global.fn_create_incident_on_fail();
```

### T-6: Actualizar lifecycle metrics al afilar

```sql
-- (función fn_update_lifecycle_on_sharpening): Al cerrar OF de tipo AFILADO,
-- descuenta material_removed_mm de die_lifecycle_metrics.remaining_life_mm,
-- resetea strokes_since_last_sharpening y lanza alerta si remaining < 2.0mm.

CREATE TRIGGER trg_lifecycle_update AFTER UPDATE ON global.work_orders
FOR EACH ROW EXECUTE FUNCTION engineering.fn_update_lifecycle_on_sharpening();
```

---

<a name="vistas"></a>

## 7. VISTAS ANALÍTICAS

```sql
-- OF pendientes de ratificación (con horas de espera)
CREATE VIEW global.v_of_pending_ratification AS ... ;

-- OF en progreso con % de checklist completado
CREATE VIEW global.v_of_in_progress AS ... ;

-- Incidencias abiertas con horas transcurridas
CREATE VIEW global.v_incidents_open AS ... ;

-- Costing real-time por OF (labor + máquina + recambios)
CREATE VIEW costing.v_of_realtime_costs AS ... ;

-- Stock crítico por almacén (CRÍTICO / BAJO / OK)
CREATE VIEW warehouse.v_critical_stock_levels AS ... ;
```

---

<a name="integraciones"></a>

## 8. INTEGRACIONES EXTERNAS

| Sistema | Flujo | Notas |
|---|---|---|
| **SAGE** | PO automática → sync → albarán → stock | Tabla intermedia `purchase_orders_to_sage` |
| **Docuware** | URL de pauta → iframe en app | Solo metadatos en BD; binarios en Docuware |
| **IA Local (Paver Mind)** | Propuesta → Responsable ratifica → Sistema ejecuta | ML sobre `die_sharpening_log` |
| **Copilot M365** | Power BI dashboards, Teams alertas, Excel checklists | Lectura; no escritura directa a BD |
| **TimescaleDB (IoT)** | Telemetría prensas → cálculo OEE | Entorno separado; consulta desde GMAO |
| **Motor Scheduling** | OF a planificar → orden optimizado | Cálculo externo; GMAO ejecuta decisión aprobada |

---

<a name="indices"></a>

## 9. ÍNDICES Y PERFORMANCE

```sql
CREATE INDEX idx_of_status_date ON global.work_orders(status, created_at DESC);
CREATE INDEX idx_of_assigned_progress ON global.work_orders(assigned_to, status) WHERE status = 'EN_PROGRESO';
CREATE INDEX idx_checklist_wo_result ON global.work_order_checklist_execution(work_order_id, result);
CREATE INDEX idx_checklist_fail ON global.work_order_checklist_execution(result) WHERE result = 'FAIL';
CREATE INDEX idx_sharpening_die_date ON engineering.die_sharpening_log(die_id, sharpening_date DESC);
CREATE INDEX idx_inventory_qty ON warehouse.spare_parts_inventory(quantity_on_hand) WHERE quantity_on_hand < 10;
CREATE INDEX idx_cost_wo_date ON costing.cost_entries(work_order_id, created_at DESC);
CREATE INDEX idx_po_sage_sync ON procurement.purchase_orders_to_sage(sage_sync_status);
```

---

<a name="seguridad"></a>

## 10. SEGURIDAD Y COMPLIANCE (TISAX L4)

| Área | Implementación |
|---|---|
| **Identidad (DNI Digital)** | `security.users` + MFA obligatorio + auditoría inmutable |
| **Cifrado** | AES-256 en reposo (columnas sensibles), TLS en tránsito |
| **Inmutabilidad** | Solo aditivo; sin DELETE en producción |
| **Roles** | Responsable (ratifica/ordena), Técnico (ejecuta), Inspector (valida), Engineering (investiga) |
| **IA** | Solo propone; nunca ejecuta sin aprobación humana |
| **Tokens PGO** | Afilado preventivo a tiempo: +5 pts; Cero defectos: +20 pts; vinculado a RRHH |

---

<a name="entregables"></a>

## 11. ENTREGABLES ESPERADOS

| Archivo | Contenido |
|---|---|
| `01_GMAO_DDL.sql` | Tablas, índices, constraints |
| `02_GMAO_TRIGGERS.sql` | 6+ Triggers y funciones PL/pgSQL |
| `03_GMAO_VIEWS.sql` | 5+ Vistas analíticas |
| `04_GMAO_SEED_DATA.sql` | Datos iniciales (operaciones, pautas, recambios) |
| `05_GMAO_DOCUMENTATION.md` | ER Diagram + Diccionario de Datos + Workflows |
| `06_GMAO_TEST_CASES.md` | Scenarios de testing + expected results |
| `07_GMAO_INTEGRATIONS.md` | API mapping SAGE/Docuware/IA |

---

**ESTA ES LA ESPECIFICACIÓN COMPLETA DE GMAO PARA PAVER OMEGA OS.**

✅ Estructura SQL | ✅ Filosofía PGO | ✅ Gestión de recambios | ✅ Automatismos | ✅ Integraciones | ✅ TISAX L4
