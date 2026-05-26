# Índice Master: Documentación Arquitectónica para 72B

**Propósito**: Navegación centralizada de todas las decisiones arquitectónicas de PaverBD  
**Última actualización**: 2026-04-15  
**Estado**: 5 documentos completados, ~15,600 líneas totales  
**Para**: Claude 72B (futuro) + IAs locales (7B, 32B, Vision)  

---

## 📊 Resumen de Cobertura

| Documento | Líneas | Tópicos | Para 72B | Status |
|-----------|--------|--------|---------|--------|
| MIGRACION_187 | 2.500 | Componentes genéricos, N:N proveedores, auditoría | ✅ Patrones SQL/Python | ✅ Completo |
| RLS_STRATEGY | 1.800 | Multi-tenant, GDPR, security policy | ✅ 5-step checklist | ✅ Completo |
| SMART_CODING_VS_NORMALIZADOS | 3.800 | Diferenciación, ciclo de vida, cuando usar | ✅ Decision tree | ✅ Completo |
| HEXAGON_MAPPING_STRATEGY | 4.000 | 3.600 builders, 3 fases, ML, BOM auto | ✅ Implementación fases | ✅ Completo |
| AUDIT_TRAIL_ARCHITECTURE | 3.500 | GDPR compliance, change_log, forensics | ✅ Patrones revert | ✅ Completo |
| **TOTAL** | **15,600** | **5 áreas críticas** | **5 guías de implementación** | **READY** |

---

## 🎯 Por Tema: Dónde Encontrar Información

### 🏗️ COMPONENTES Y CATÁLOGOS

**Tema**: Normalización, reutilización, catálogos universales

| Pregunta | Documento | Sección |
|----------|-----------|---------|
| ¿Cuál es la estructura de componentes normalizados? | MIGRACION_187 | #3.1 (Tablas Core) |
| ¿Cuándo crear normalizado vs Smart-Coding? | SMART_CODING_VS_NORMALIZADOS | #8 (Decision Tree) |
| ¿Cómo asignar múltiples proveedores? | MIGRACION_187 | #3.1 (component_supplier_alternatives) |
| ¿Cómo rastrear histórico de precios? | MIGRACION_187 | #5 (Tests) |
| ¿Qué es un builder Hexagon? | HEXAGON_MAPPING_STRATEGY | #1-2 (Discovery) |
| ¿Cómo mapear 3.600 builders a códigos Paver? | HEXAGON_MAPPING_STRATEGY | #3 (3 Fases) |

**Patrones Python**:
- Crear componente: SMART_CODING_VS_NORMALIZADOS #8 Patrón 2
- Asignar proveedores: MIGRACION_187 #3 (N:N queries)
- Sugerir mapeos Hexagon: HEXAGON_MAPPING_STRATEGY #11 Patrón 2

---

### 🔐 SEGURIDAD Y MULTI-TENANT

**Tema**: Aislamiento de datos, compliance GDPR, imposibilidad de bypass

| Pregunta | Documento | Sección |
|----------|-----------|---------|
| ¿Por qué RLS es crítico? | RLS_STRATEGY | #1 (Problema) |
| ¿Cómo se filtra por company_id? | RLS_STRATEGY | #3 (Implementación) |
| ¿Cuál es el 5-step checklist para validar RLS? | RLS_STRATEGY | #8 (Guía 72B) |
| ¿Qué tablas tienen RLS? | RLS_STRATEGY | #5 (RLS vs non-RLS) |
| ¿Cómo funcionan security policies? | RLS_STRATEGY | #3.2 (SQL implementation) |

**Patrones Python**:
- Validar RLS en query: RLS_STRATEGY #8 Patrón 1
- Insertar con RLS: RLS_STRATEGY #8 Patrón 3
- JOINs con RLS: RLS_STRATEGY #8 Patrón 2

---

### 📝 HISTORIAL Y AUDITORÍA

**Tema**: Trazabilidad completa, compliance, debugging, forensics

| Pregunta | Documento | Sección |
|----------|-----------|---------|
| ¿Quién cambió este componente? | AUDIT_TRAIL_ARCHITECTURE | #8 (Patrones) |
| ¿Cuál era el valor anterior? | AUDIT_TRAIL_ARCHITECTURE | #2 (Alternativa B) |
| ¿Cómo revertir un cambio? | AUDIT_TRAIL_ARCHITECTURE | #8 Patrón 3 (Revert) |
| ¿Qué es change_log? | AUDIT_TRAIL_ARCHITECTURE | #3.2 (Tabla schema) |
| ¿Cómo cumplir GDPR Art. 32? | AUDIT_TRAIL_ARCHITECTURE | #1-2 (Requisitos legales) |

**Patrones Python**:
- Crear con auditoría: AUDIT_TRAIL_ARCHITECTURE #8 Patrón 1
- Actualizar con razón: AUDIT_TRAIL_ARCHITECTURE #8 Patrón 2
- Generar reporte auditoría: AUDIT_TRAIL_ARCHITECTURE #8 Patrón 4

---

### 🔄 INTEGRACIÓN CAD/CAM

**Tema**: Hexagon VISI 2025.2, mapping builders, generación BOM automática

| Pregunta | Documento | Sección |
|----------|-----------|---------|
| ¿Cuántos builders Hexagon hay? | HEXAGON_MAPPING_STRATEGY | #1-2 (Discovery) |
| ¿Cuáles son las 8 familias? | HEXAGON_MAPPING_STRATEGY | #8 (Especificaciones) |
| ¿Cuál es la fase de bootstrap? | HEXAGON_MAPPING_STRATEGY | #3.2 FASE 1 (Manual) |
| ¿Cómo funciona ML semi-automated? | HEXAGON_MAPPING_STRATEGY | #3.2 FASE 2 (ML) |
| ¿Cómo generar BOM automático? | HEXAGON_MAPPING_STRATEGY | #9 (Workflow VISI→BD) |

**Patrones Python**:
- Verificar si builder está mapeado: HEXAGON_MAPPING_STRATEGY #11 Patrón 1
- Sugerir mappings: HEXAGON_MAPPING_STRATEGY #11 Patrón 2
- Auto-mapear con confidence: HEXAGON_MAPPING_STRATEGY #11 Patrón 3
- Generar BOM: HEXAGON_MAPPING_STRATEGY #11 Patrón 4

---

### 💾 SMART-CODING V6.4 (LEGADO)

**Tema**: Componentes específicos de troquel, posiciones, afilado, ciclo de vida

| Pregunta | Documento | Sección |
|----------|-----------|---------|
| ¿Cuál es el formato Smart-Coding? | SMART_CODING_VS_NORMALIZADOS | #4.1 (POS-REV-TROQ-LOTE) |
| ¿Cuál es el ciclo de vida de lote? | SMART_CODING_VS_NORMALIZADOS | #4.1 (Ciclo LOTE) |
| ¿Cuándo usar Smart-Coding? | SMART_CODING_VS_NORMALIZADOS | #4.1 (Decision) |
| ¿Diferencia con Normalizados? | SMART_CODING_VS_NORMALIZADOS | #2 (Problema) |

**Patrones SQL**:
- Query Smart-Coding por troquel: SMART_CODING_VS_NORMALIZADOS #4.1 (SQL example)
- Vincular a Normalized: SMART_CODING_VS_NORMALIZADOS #4.3 (FK directo)

---

## 🚀 Por Caso de Uso: Guías Rápidas

### Caso 1: Usuario quiere crear componente nuevo
```
Pregunta: "¿Es específico de un troquel o genérico?"
├─ Específico (posición en troquel) → SMART_CODING_VS_NORMALIZADOS #4.1
└─ Genérico (múltiples troqueles) → MIGRACION_187 #3 + HEXAGON_MAPPING_STRATEGY #3.2
```

**Documentos**: SMART_CODING_VS_NORMALIZADOS #8, MIGRACION_187 #3  
**Código**: Patrón 1-2 en ambos  
**Tiempo**: 5 minutos

---

### Caso 2: Usuario necesita rastrear cambios
```
Pregunta: "¿Quién cambió el proveedor de componente X?"
└─ Solución: Consultar change_log → AUDIT_TRAIL_ARCHITECTURE #8 Patrón 4
```

**Documentos**: AUDIT_TRAIL_ARCHITECTURE #3 + #8  
**Query**: change_log con JOINs a staff  
**Resultado**: Quién, cuándo, por qué, antes/después  
**Tiempo**: 2 minutos

---

### Caso 3: Usuario quiere generar BOM automático
```
Pregunta: "¿Cómo crear BOM desde diseño VISI?"
└─ Solución: Mapear builders Hexagon → Auto-generate BOM → HEXAGON_MAPPING_STRATEGY
```

**Documentos**: HEXAGON_MAPPING_STRATEGY #9-10  
**Pasos**:
1. Verificar si builder está mapeado (Patrón 1)
2. Si no: Sugerir mappings (Patrón 2)
3. Generar BOM (Patrón 4)

**Tiempo**: 10-20 minutos (dependiendo de builders sin mapeo)

---

### Caso 4: Usuario necesita cumplir GDPR
```
Pregunta: "¿Cómo auditar cambios de datos sensibles?"
└─ Solución: Change_log + columnas audit (created_by, modified_by) → AUDIT_TRAIL_ARCHITECTURE #1-3
```

**Documentos**: AUDIT_TRAIL_ARCHITECTURE (completo)  
**Columnas**: created_by, created_at, modified_by, modified_at, approved_by, approved_at  
**Tabla**: nexus.change_log (registro exhaustivo)  
**Compliance**: GDPR Art. 32, ISO 27001, SOX  
**Tiempo**: 30 minutos (auditoría mensual)

---

### Caso 5: Usuario necesita multi-tenant aislamiento
```
Pregunta: "¿Cómo garantizar empresa 1 no ve datos de empresa 2?"
└─ Solución: RLS security policy a nivel BD → RLS_STRATEGY
```

**Documentos**: RLS_STRATEGY (completo)  
**Mecanismo**: Security policy + SESSION_CONTEXT(N'company_id')  
**Garantía**: Imposible bypass (nivel BD, no aplicación)  
**Checklist**: 5 pasos para validar RLS en query  
**Tiempo**: 15 minutos (validación)

---

## 📚 Documentos Completos: Lectura Recomendada

### Para 72B Principal: Leer en Orden
1. **RLS_STRATEGY** (1.800 líneas) — Fundación seguridad
2. **MIGRACION_187** (2.500 líneas) — Primer patrón (componentes)
3. **SMART_CODING_VS_NORMALIZADOS** (3.800 líneas) — Diferenciación
4. **HEXAGON_MAPPING_STRATEGY** (4.000 líneas) — Integración CAD/CAM
5. **AUDIT_TRAIL_ARCHITECTURE** (3.500 líneas) — Compliance + debugging

**Tiempo total**: ~10 horas de lectura atenta + 2-3 horas de ejemplos prácticos

### Para IAs Locales (7B, 32B, Vision): RAG Search
```
7B recibe pregunta: "¿Cómo crear componente normalizado?"
├─ Search RAG: "normalized components", "crear", "componente"
├─ Retorna: MIGRACION_187 #3.1 + SMART_CODING_VS_NORMALIZADOS #4
├─ 7B genera respuesta: SQL + Python + validaciones
└─ Retorna a usuario: Código listo para ejecutar

32B recibe pregunta: "¿Alternativa mejor: mapeo manual o automático?"
├─ Search RAG: "hexagon", "mapeo", "alternativa", "costo"
├─ Retorna: HEXAGON_MAPPING_STRATEGY #2 (alternativas) + #3 (costos)
├─ 32B analiza: Costo (€2K vs €8K), ROI (3 meses), complejidad
└─ Retorna a usuario: Recomendación justificada

Vision recibe imagen (ficha técnica):
├─ Analiza especificaciones
├─ Search RAG: "muelle", "45mm", "Schnorr"
├─ Retorna: MIGRACION_187 #3.1 (specs) + normalized_components.code
└─ Retorna: "Esto es SPRING-GUID-0047" + confianza 0.95
```

---

## 🔗 Relaciones Entre Documentos

```
┌─────────────────────────────────────────────────┐
│  RLS_STRATEGY (seguridad base)                  │
│  - Company_id en CADA tabla                     │
│  - Imposible bypass                             │
└─────────────────────┬───────────────────────────┘
                      │ Aplica a
                      ↓
┌─────────────────────────────────────────────────┐
│  MIGRACION_187 (componentes normalizados)       │
│  - RLS: company_id filtrado en queries          │
│  - 4 tablas con audit columns                   │
└─────────────────────┬───────────────────────────┘
                      │ Diferencia
                      ↓
┌─────────────────────────────────────────────────┐
│  SMART_CODING_VS_NORMALIZADOS                   │
│  - Smart-Coding: específico troquel (legacy)    │
│  - Normalized: genérico reutilizable (nuevo)    │
│  - Ambos tienen RLS + audit columns             │
└─────────────────────┬───────────────────────────┘
                      │ Integra
                      ↓
┌─────────────────────────────────────────────────┐
│  HEXAGON_MAPPING_STRATEGY                       │
│  - Mapea 3.600 builders → códigos Paver         │
│  - Usa normalized_components como destino       │
│  - Genera BOM automático                        │
└─────────────────────┬───────────────────────────┘
                      │ Todo registrado en
                      ↓
┌─────────────────────────────────────────────────┐
│  AUDIT_TRAIL_ARCHITECTURE                       │
│  - change_log: quién cambió qué, cuándo, porqué │
│  - Aplica a TODAS las tablas                    │
│  - GDPR compliant                               │
└─────────────────────────────────────────────────┘
```

---

## 🛠️ Checklist: Antes de Usar 72B

- [ ] **Leer documentos** en orden (RLS → Mig187 → Smart-Coding → Hexagon → Audit)
- [ ] **Memorizar patrones**: 20 patrones Python/SQL distribuidos en 5 documentos
- [ ] **Entender trade-offs**: Cada documento tiene sección de decisión (por qué se eligió)
- [ ] **Validar queries**: Todas las queries tienen constraint checks
- [ ] **Verificar RLS**: Checklist de 5 pasos ANTES de desplegar query
- [ ] **Rastrear cambios**: change_log automático via triggers

---

## 📞 Preguntas Frecuentes Esperadas

| Pregunta | Respuesta Rápida | Documento |
|----------|------------------|-----------|
| "¿Por qué BD-level RLS y no app-level?" | Imposible bypass. GDPR garantizado | RLS_STRATEGY #2 |
| "¿Cuándo usar Normalized vs Smart-Coding?" | Decision tree en sección 8 | SMART_CODING_VS_NORMALIZADOS #8 |
| "¿Cómo generar BOM desde VISI?" | 4 pasos: mapeo → verificación → auto-BOM | HEXAGON_MAPPING_STRATEGY #11 |
| "¿Quién puede cambiar datos?" | Cualquiera, pero change_log registra quién | AUDIT_TRAIL_ARCHITECTURE #1 |
| "¿Qué pasa si cambio created_by?" | Trigger inserta en change_log (auditable) | AUDIT_TRAIL_ARCHITECTURE #3.3 |

---

## 🎓 Próximas Lecciones (Opcionales)

Documentos que PODRÍAN ser útiles en el futuro:

- **Soft Delete Strategy** — is_active bit pattern en todas las tablas
- **Performance Indexing** — estrategia de índices (por tabla, por query patrón)
- **Data Retention Policies** — GDPR Article 17 (derecho al olvido, purgas)
- **Backup & Recovery Architecture** — RPO/RTO, DR strategy
- **Change Data Capture (CDC)** — Replicación, data warehousing

Pero estos 5 documentos actuales son suficientes para:
- ✅ Crear nuevos módulos
- ✅ Modificar BD de forma segura
- ✅ Auditar cambios
- ✅ Cumplir compliance
- ✅ Integrar VISI

---

**Estado**: 🟢 Listo para 72B (5 documentos, ~15,600 líneas)  
**Última actualización**: 2026-04-15 15:50 UTC  
**Próximo**: Esperar feedback usuario sobre VISI import
