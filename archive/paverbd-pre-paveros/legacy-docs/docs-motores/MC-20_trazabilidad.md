# MC-20: Trazabilidad del Troquel

> Motor Molecular de la vista resumen de trazabilidad completa de cada troquel.

---

## 1. IDENTIDAD

| Campo | Valor |
|-------|-------|
| **Nombre** | Trazabilidad del Troquel |
| **Objeto SQL** | `engineering.v_die_traceability_summary` (Vista) |
| **Schema** | `engineering` |
| **Propósito** | Proporcionar un resumen de trazabilidad de cada troquel: empresa, cliente, pieza, número de componentes, instancias activas, órdenes de trabajo totales y en curso, última OT completada. Vista de alto nivel para auditorías IATF 16949 y gestión de activos. |

---

## 2. TABLAS FUENTE

| Schema.Tabla | Columnas utilizadas | Rol |
|---|---|---|
| `engineering.dies` | id, die_number, status, total_strokes_lifetime, company_id, is_active | Troquel |
| `box00_adn.companies` | company_id, name | Empresa propietaria |
| `engineering.die_production_map` | die_id, product_id, is_active | Mapeo troquel → producto |
| `engineering.products` | id, internal_code, customer_id | Producto y cliente |
| `engineering.customers` | id, customer_name | Cliente final |
| `engineering.die_components` | die_id, is_active | Componentes definidos en genoma |
| `engineering.component_instances` | component_def_id, is_active | Instancias físicas activas |
| `maintenance.work_orders` | die_id, status, completed_at, is_active | Órdenes de trabajo |

---

## 3. FÓRMULA MOLECULAR

### Total de componentes del genoma
```
total_componentes = COUNT(*)
    FROM engineering.die_components dc
    WHERE dc.die_id = d.id AND dc.is_active = 1
```

### Instancias activas (componentes físicos en servicio)
```
instancias_activas = COUNT(*)
    FROM engineering.component_instances ci
    JOIN engineering.die_components dc2 ON dc2.id = ci.component_def_id
    WHERE dc2.die_id = d.id AND ci.is_active = 1
```

### Total de órdenes de trabajo
```
total_ots = COUNT(*)
    FROM maintenance.work_orders wo
    WHERE wo.die_id = d.id AND wo.is_active = 1
```

### OTs en curso
```
ots_en_curso = COUNT(*)
    FROM maintenance.work_orders wo2
    WHERE wo2.die_id = d.id AND wo2.status = 'in_progress'
```

### Última OT completada
```
ultima_ot_completada = MAX(wo3.completed_at)
    FROM maintenance.work_orders wo3
    WHERE wo3.die_id = d.id AND wo3.status = 'completed'
```

### Campos enriquecidos
```
cliente = ISNULL(c.customer_name, 'Sin cliente')
pieza   = ISNULL(p.internal_code, 'Sin pieza')
empresa = comp.name
```

---

## 4. CAMPOS CALCULADOS

| Campo | Tipo SQL | Unidad | Rango | Descripción |
|-------|----------|--------|-------|-------------|
| `die_status` | VARCHAR | enum | design, commissioning, production, maintenance, retired | Estado del troquel |
| `total_componentes` | INT | componentes | 0 – ∞ | Componentes en el genoma del troquel |
| `instancias_activas` | INT | instancias | 0 – ∞ | Instancias físicas operativas |
| `total_ots` | INT | OTs | 0 – ∞ | Historial completo de OTs |
| `ots_en_curso` | INT | OTs | 0 – ∞ | OTs actualmente in_progress |
| `ultima_ot_completada` | DATETIME2 | timestamp | — | Fecha de la última OT finalizada |
| `empresa` | NVARCHAR | texto | — | Empresa propietaria |
| `cliente` | NVARCHAR | texto | — | Cliente destinatario (o "Sin cliente") |
| `pieza` | VARCHAR | texto | — | Código de pieza (o "Sin pieza") |

---

## 5. JOINS Y RELACIONES

```
engineering.dies d
    ├── JOIN box00_adn.companies comp
    │       ON comp.company_id = d.company_id
    ├── LEFT JOIN engineering.die_production_map dpm
    │       ON dpm.die_id = d.id AND dpm.is_active = 1
    ├── LEFT JOIN engineering.products p
    │       ON p.id = dpm.product_id
    ├── LEFT JOIN engineering.customers c
    │       ON c.id = p.customer_id
    ├── (Subconsulta) engineering.die_components dc
    │       WHERE dc.die_id = d.id → total_componentes
    ├── (Subconsulta) engineering.component_instances ci + die_components dc2
    │       WHERE dc2.die_id = d.id → instancias_activas
    ├── (Subconsulta) maintenance.work_orders wo
    │       WHERE wo.die_id = d.id → total_ots
    ├── (Subconsulta) maintenance.work_orders wo2
    │       WHERE wo2.die_id = d.id AND status = 'in_progress' → ots_en_curso
    └── (Subconsulta) maintenance.work_orders wo3
            WHERE wo3.die_id = d.id AND status = 'completed' → ultima_ot_completada

Filtro: d.is_active = 1
```

---

## 6. TRIGGERS ASOCIADOS

| Trigger | Tabla | Función |
|---------|-------|---------|
| `TR_dies_immutable_die_number` | `engineering.dies` | Protege inmutabilidad del die_number |
| `TR_dies_object_index` | `engineering.dies` | Registra troquel en Object Index del Nexus |
| `TR_instances_immutable_barcode` | `engineering.component_instances` | Protege barcode de instancias |
| `TR_instances_no_delete` | `engineering.component_instances` | Prohíbe borrado de instancias |
| `TR_die_components_cache_die_number` | `engineering.die_components` | Cache del die_number en componentes |

---

## 7. DEPENDENCIAS

| Dependencia | Dirección | Descripción |
|-------------|-----------|-------------|
| MC-20 ← MC-17 | Consume | Las instancias activas vienen del ciclo de vida |
| MC-20 ← MC-18 | Complementa | Las OTs vienen de la inversión total |
| MC-20 ← MC-16 | Relaciona | El estado del troquel está influido por el MTBF |
| MC-20 → Frontend | Alimenta | Lista de troqueles con resumen de trazabilidad |
| MC-20 → Auditoría IATF | Alimenta | Vista de auditoría rápida "de un clic" |
| MC-20 → MC-09 | Indirecta | Los golpes del troquel se actualizan desde telemetría |

---

## 8. EJEMPLO NUMÉRICO

**Troquel M-2024-045:**
```
die_number              = M-2024-045
die_status              = production
total_strokes_lifetime  = 12,500,000
empresa                 = Paver Troqueles
cliente                 = Volkswagen AG
pieza                   = CLIP-A380-V2
```

**Contadores:**
```
total_componentes       = 32 (punzones, matrices, pilotos, expulsores, etc.)
instancias_activas      = 28 (4 instancias dadas de baja y reemplazadas)
total_ots               = 26
ots_en_curso            = 1 (OT-MTO-0142: mantenimiento preventivo programado)
ultima_ot_completada    = 2026-03-15 14:30:00
```

**Interpretación para auditoría IATF:**
- Troquel en producción activa para Volkswagen
- 87.5% de componentes originales operativos (28/32)
- 26 intervenciones documentadas, 1 en curso
- Última intervención completada hace 10 días
- 12.5M golpes trazados al 100%

---

## 9. ÍNDICES CRÍTICOS

| Índice | Tabla | Columnas | Tipo |
|--------|-------|----------|------|
| `pk_dies` | `engineering.dies` | id | CLUSTERED |
| `uq_dies_die_number` | `engineering.dies` | die_number | UNIQUE NONCLUSTERED |
| `ix_dies_company_id` | `engineering.dies` | company_id | NONCLUSTERED |
| `ix_die_components_die_id` | `engineering.die_components` | die_id | NONCLUSTERED |
| `ix_component_instances_def_id` | `engineering.component_instances` | component_def_id | NONCLUSTERED |
| `ix_work_orders_die_id` | `maintenance.work_orders` | die_id | NONCLUSTERED |
| `ix_work_orders_status` | `maintenance.work_orders` | status | NONCLUSTERED |

---

## 10. EXPERTO RESPONSABLE

| # | Experto | Justificación |
|---|---------|---------------|
| **8** | **Consultor de Calidad (IATF 16949)** | Trazabilidad total para auditorías de automoción. Obsesión: evidencia de la verdad. |
| 25 | Experto en Diseño de Troqueles | Conoce la anatomía del troquel y sus componentes |
| 23 | Arquitecto de Continuidad Digital | Garantiza que la trazabilidad sea legible en 50 años |
| 14 | Especialista en Documentación Técnica | Estandariza la presentación para auditorías |
