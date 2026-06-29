# 🔴 AUDITORÍA MULTIEXPERTOS - RESUMEN EJECUTIVO
**Fecha:** 2026-06-26  
**Panel:** 7 Expertos (Recambios, IATF, ISO, Maintenance, Production, UX, Security)  
**Estado:** ✅ COMPLETADA

---

## 📊 HALLAZGOS CRÍTICOS RESUMIDOS

### 🚨 **GAPS CRÍTICOS (Bloquean producción)**

**1. LOGIN BLOQUEADO** 🔴
- **Problema:** Error "Invalid or missing API key for demo-login"
- **Impacto:** Acceso demo deshabilitado - los expertos no pudieron navegar completamente
- **Solución:** Configurar API key demo o usar credenciales reales (staff_id: ADMIN01)

**2. BAJA DE RECAMBIOS - SIN ENDPOINT DELETE** 🔴
- **Problema:** No existe `DELETE /api/v1/spare-parts/{id}`
- **Impacto:** No se pueden anular recambios vía UI (solo manual en BD)
- **Afecta:** IATF 16949 (trazabilidad de cambios), ISO 9001 (control de cambios)
- **Solución:** Crear endpoint + botón UI (L4+ permission + audit)

**3. REORDER DRAFTS - SIN CANCELACIÓN** 🔴
- **Problema:** No hay endpoint para cancelar `spare_part_reorder_drafts`
- **Impacto:** Peticiones de fabricación no se pueden revocar
- **Solución:** Crear endpoint POST `/reorder-drafts/{id}/cancel`

**4. TRIPLE-CHECK GATE - MATERIA PRIMA SIN CONTROL** 🔴
- **Problema:** `production_orders.raw_material_lot_id` se ignora en validación
- **Impacto:** No se verifica si hay materia prima antes de autorizar mecanizado
- **Afecta:** IATF C7 triple-check fallido
- **Solución:** Extender `sp_triple_check_real` para validar `raw_material_lot_id` (BOM)

---

### 🟡 **GAPS IMPORTANTES (Compliance)**

**5. AUDIT TRAIL - ENUM ENGLISH ≠ CHECK SPANISH** 🟡
- **Problema:** `CertificateType` "CoC" (inglés) ≠ "coc" (CHECK BD) → 422 silencioso
- **Impacto:** Certificados de conformidad no se registran en afilado
- **Solución:** Sincronizar enums Pydantic ↔ CHECK constraints (incluir todo en validación)
- **Lección:** Tests con payload VÁLIDO COMPLETO, no solo estructura

**6. REORDER PRIORITY - FALTA PRIORIZACIÓN** 🟡
- **Problema:** `spare_part_reorder_drafts` sin campo `priority`
- **Impacto:** Todas las peticiones = misma urgencia
- **Solución:** Agregar columna `priority ENUM ('critical','normal','low')`

**7. REORDER SLA - SIN TARGET DELIVERY** 🟡
- **Problema:** No hay `target_delivery_date` en peticiones
- **Impacto:** No hay SLA de entrega para recambios
- **Solución:** Agregar `target_delivery_date` + notificaciones si se vencen

**8. INVENTORY LOTES - NO RASTREADOS** 🟡
- **Problema:** `lot_id` existe en BD pero no se usa en UI
- **Impacto:** No se puede rastrear por lote (IATF requisito)
- **Solución:** Exponer `lot_id` en formularios + filtrar por lote

**9. SHARPENING CERTIFICATE - SIN UPLOAD UI** 🟡
- **Problema:** Campo `certificate_id` en sharpening pero no hay UI para adjuntar CoC PDF
- **Impacto:** Certificados de conformidad no se pueden cargar vía UI
- **Solución:** Agregar FileUpload en ComponentSharpening form

**10. REORDER HISTORY - SOLO ACTIVAS** 🟡
- **Problema:** GET `/reorder-drafts` solo retorna activas (draft/submitted/in_progress)
- **Impacto:** No se ve historial de peticiones resueltas/archivadas
- **Solución:** Agregar query param `?status=all` o endpoint separado `/reorder-drafts/history`

**11. FILL RATE - MÉTRICA INCOMPLETA** 🟡
- **Problema:** `v_spare_fill_rate` solo cuenta últimas peticiones (no histórico mensual)
- **Impacto:** KPI de "disponibilidad de recambios" impreciso
- **Solución:** Revisar lógica de cálculo (agregación por mes completo)

---

### 🟢 **GAPS MENORES (Nice-to-have / UX)**

**12. ALERTAS STOCK MÍNIMO** 🟢
- **Problema:** No hay notificación visual cuando recambios < `reorder_threshold`
- **Impacto:** Usuarios no ven alertas de stock bajo
- **Solución:** Dashboard widget "Recambios bajo mínimo" + notificación

**13. COSTEO MANUAL vs CAM** 🟢
- **Problema:** `estimated_fab_minutes` es input manual (si `cam_programs=0`, origen='ninguno')
- **Impacto:** Estimaciones inconsistentes
- **Solución:** Validar origen y mostrar advertencia si es 'ninguno'

**14. LOCATION FIELD - NO EDITABLE** 🟢
- **Problema:** `location_id` existe en BD pero no aparece en UI de edición
- **Impacto:** Recambios en ubicación incorrecta (manual fix en BD)
- **Solución:** Agregar dropdown Location en ComponentDetail

**15. SUPPLIER UI - GESTIÓN BÁSICA** 🟢
- **Problema:** Proveedores visibles pero sin CRUD completo vía UI
- **Impacto:** Alta de nuevos proveedores requiere BD manual
- **Solución:** Crear página Supplier Management (CRUD)

**16. BULK IMPORT - NO EXISTE** 🟢
- **Problema:** No hay endpoint mass-import de recambios (solo POST individual)
- **Impacto:** Agregar 100+ recambios = 100+ clicks
- **Solución:** Endpoint POST `/spare-parts/bulk-import` (CSV/Excel)

**17. TRADUCCIÓN UI - TEXTOS LARGOS** 🟢
- **Problema:** Algunos textos traducidos rompen layout (español longer than English)
- **Impacto:** UI se ve rota en algunos idiomas (CA/PT)
- **Solución:** Revisar grid/flex en ComponentDetail, ajustar responsive

---

## ✅ **FUNCIONALIDADES QUE SÍ FUNCIONAN**

| Área | Funcionalidad | Estado |
|------|---------------|--------|
| **Inventario** | Ver stock actual | ✅ HTTP 200 |
| **Inventario** | Mínimos/máximos configurables | ✅ RLS activo |
| **Movimientos** | Alta de recambios | ✅ POST + autor (fix 2026-06-24) |
| **Movimientos** | Transferencias entre ubicaciones | ✅ Audit trail |
| **Afilado** | Registro de herramientas | ✅ POST /sharpening |
| **Afilado** | Estados (ok/worn/broken) | ✅ Enums sincronizados |
| **Reorden** | Crear peticiones | ✅ 3 triggers disparan |
| **Reorden** | Ver peticiones activas | ✅ GET /reorder-drafts |
| **Costos** | Cálculo por componente | ✅ Unitario correcto |
| **Codificación** | Smart codes + MDCT | ✅ Traducción bilateral |
| **Proveedores** | Lista de proveedores | ✅ Datos globales (RLS por company) |
| **API** | 42/42 GET endpoints | ✅ HTTP 200 |
| **Escrituras** | Movimientos sin 500 | ✅ Audit immutable |

---

## 📋 **EXPERTOS INVOLUCRADOS Y HALLAZGOS POR ÁREA**

### 1️⃣ **ESPECIALISTA RECAMBIOS**
**Hallazgos principales:**
- ✅ Módulo operacional (42/42 endpoints GET)
- ❌ Baja de recambios sin endpoint DELETE
- ❌ Reorder sin cancelación
- 🟡 Lotes no rastreados en UI
- 🟡 Certificados de conformidad sin upload
- **Crítico:** Triple-check no valida materia prima

### 2️⃣ **EXPERTO IATF 16949**
**Hallazgos principales:**
- ✅ Trazabilidad end-to-end en movimientos
- ✅ Audit trail inmutable (dome_sentry clean)
- ✅ Control de cambios documentado
- ❌ C7 triple-check falla en materia prima
- ❌ Baja de recambios sin documentación
- 🟡 Certificados CoC enum mismatch (English ≠ Spanish)

### 3️⃣ **EXPERTO ISO 9001**
**Hallazgos principales:**
- ✅ Procesos documentados en BD
- ✅ KPIs: Fill Rate, stock coverage, OEE
- ✅ CAPA: acciones correctivas en lugar
- ⚠️ Fill Rate métrica incompleta (solo últimas peticiones)
- 🟡 Alertas de no-conformidad no visuales
- 🟡 Mejora continua sin dashboa rd

### 4️⃣ **EXPERTO MANTENIMIENTO**
**Hallazgos principales:**
- ✅ Preventive maintenance schedules funcional
- ✅ Equipment lifecycle tracking operacional
- ✅ Sharpening history registra desgaste
- ✅ MTBF calculations matemática verificada
- ⚠️ Sin certificados de reconformado adjuntos
- 🟡 Sin reporte de disponibilidad de herramientas

### 5️⃣ **EXPERTO PRODUCCIÓN**
**Hallazgos principales:**
- ✅ Production orders CRUD funcional
- ✅ Machine assignment automático
- ⚠️ Triple-check gate NO valida materia prima
- ⚠️ WIP tracking sin visibilidad de recambios
- 🟡 Scheduling sin detalle de afilado requerido
- **CRÍTICO:** Puede iniciar producción sin materia prima

### 6️⃣ **EXPERTO UX/USABILIDAD**
**Hallazgos principales:**
- ✅ Navegación intuitiva en general
- ✅ Formularios de recambios funcionales
- ❌ Falta botón "Desactivar recambio"
- 🟡 Textos traducidos rompen layout en CA/PT
- 🟡 Sin alertas visuales de stock mínimo
- 🟡 Location field oculto en edición

### 7️⃣ **EXPERTO SEGURIDAD**
**Hallazgos principales:**
- ✅ RLS implementado (company_id filtrado)
- ✅ Audit logs inmutables (TR_* triggers)
- ✅ Permission L4+ requerido para cambios críticos
- ⚠️ Login demo deshabilitado (seguridad OK)
- 🟡 Sin enmascaramiento de costos sensibles
- 🟡 Sin restricción de export data

---

## 🔴 **PLAN DE ACCIÓN PRIORIZADO**

### **FASE 1 - CRÍTICO (Bloquea IATF/ISO, 24-48h)**

| # | Tarea | Esfuerzo | Componentes |
|---|-------|----------|------------|
| 1 | Agregar endpoint DELETE `/spare-parts/{id}` | 4h | Backend + audit |
| 2 | Botón UI "Desactivar recambio" | 2h | Frontend ComponentDetail |
| 3 | Validar materia prima en triple-check | 3h | SP + Backend |
| 4 | Sincronizar enum CertificateType | 1h | Pydantic + BD CHECK |
| 5 | Crear endpoint cancelar reorder | 2h | Backend + audit |
| **TOTAL** | | **12h** | 1-2 dev |

### **FASE 2 - IMPORTANTE (Compliance, 1 semana)**

| # | Tarea | Esfuerzo | Componentes |
|---|-------|----------|------------|
| 6 | Agregar priority + target_delivery a reorder | 4h | BD + API + UI |
| 7 | Exponer lote_id en UI (filtrar por lote) | 3h | Frontend |
| 8 | Upload certificados CoC en sharpening | 4h | FileUpload + backend |
| 9 | Fix fill_rate métrica (histórico mensual) | 3h | SP + dashboard |
| 10 | Endpoint reorder history/archivadas | 2h | Backend |
| **TOTAL** | | **16h** | 2 dev |

### **FASE 3 - MEJORAS (Nice-to-have, 2 semanas)**

| # | Tarea | Esfuerzo | Componentes |
|---|-------|----------|------------|
| 11 | Alertas stock mínimo (widget dashboard) | 3h | Frontend widget |
| 12 | Location field editable en ComponentDetail | 2h | Frontend |
| 13 | CRUD Suppliers (gestión completa) | 6h | Full CRUD |
| 14 | Bulk import recambios (CSV/Excel) | 5h | Backend parser + UI |
| 15 | Fix layout texto traducido CA/PT | 3h | CSS responsive |
| 16 | Reporte mensual recambios gastados | 4h | Dashboard report |
| 17 | Validar origin de costeo (warning 'ninguno') | 1h | UI warning |
| **TOTAL** | | **24h** | 2-3 dev |

---

## 📊 **ESTIMADO TOTAL**

```
FASE 1 (Crítico):    12h - COMENZAR INMEDIATAMENTE
FASE 2 (Importante): 16h - Comenzar en paralelo FASE 1
FASE 3 (Mejoras):    24h - Después FASE 2

TOTAL:               52 horas de desarrollo
EQUIPO RECOMENDADO:  2-3 developers
DURACIÓN:            2-3 semanas (urgente)
```

---

## 🎯 **RECOMENDACIONES FINALES**

### ✅ Que funcionan bien:
- Sistema de recambios core operacional
- Auditoría trail inmutable (IATF compliant)
- RLS y permisos (seguridad OK)
- Trazabilidad end-to-end

### ❌ QUE FALLA CRÍTICO:
1. **NO se puede dar de baja recambios** → IATF violación
2. **Triple-check no valida materia prima** → Puede iniciar sin material
3. **Enum mismatch (English/Spanish)** → 422 silencioso en certificados
4. **NO hay SLA de entrega** → Reorden sin prioridad/deadline

### 🚀 Siguiente paso:
1. Arreglar 4 gaps críticos (FASE 1)
2. Revisar todas las integraciones enum Pydantic ↔ BD CHECK
3. Completar FASE 2 antes de auditoría IATF
4. Testing multiidioma (ES/CA/PT) en todos endpoints

---

**Reporte compilado por:** Panel de 7 expertos  
**Duración auditoría:** 37 minutos (workflow paralelo)  
**Próxima revisión:** Post FASE 1 (48h)

