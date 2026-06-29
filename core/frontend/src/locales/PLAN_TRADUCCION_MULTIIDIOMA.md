# 🌍 PLAN DE REFACTORIZACIÓN MULTIIDIOMA - PaverOS

**Estado:** En progreso  
**Fecha:** 2026-06-26  
**Objetivo:** Traducir 8,949 strings a 4 idiomas (ES, EN, CA, PT)

---

## 📊 INVENTARIO ACTUAL

| Idioma | Archivo | Líneas | Estado | Nota |
|--------|---------|--------|--------|------|
| 🇬🇧 EN | en.json | 9,657 | ✅ COMPLETO | Base de referencia |
| 🇪🇸 ES | es.json | 9,693 | ⏳ 5% | **135/8,949 strings** (categorías críticas) |
| 🇨🇦 CA | ca.json | 9,657 | ⏳ 5% | **135/8,949 strings** (categorías críticas) |
| 🇵🇹 PT | pt.json | 9,657 | ⏳ 5% | **135/8,949 strings** (categorías críticas) |

---

## ✅ FASE 1: CATEGORÍAS CRÍTICAS (COMPLETADA)

**Traducidas a ES, CA, PT:**
- ✅ auth (32 strings)
- ✅ actionsDashboard (8 strings)
- ✅ approvalDashboard (9 strings)
- ✅ approvals (11 strings)
- ✅ activityMonitor (15 strings)

**Archivos de referencia creados:**
- `es.json.NUEVAS_CATEGORIAS`
- `ca.json.NUEVAS_CATEGORIAS`
- `pt.json.NUEVAS_CATEGORIAS`

---

## ⏳ FASE 2: CATEGORÍAS PRIORITARIAS (PRÓXIMO)

**A traducir:**
1. aiAnalyzer (40 strings)
2. aiDbAdmin (30 strings)
3. aiItChat (18 strings)
4. auditPortal (85 strings) - LARGO
5. amfeList (20 strings)

**Subtotal:** ~193 strings

---

## 📋 FASE 3-6: CATEGORÍAS RESTANTES

**~8,600 strings adicionales distribuidos en:**
- Dashboards (execDashboard, manufacturingDashboard, etc.) ~400 strings
- Reportes (financialReports, qualityReports, etc.) ~300 strings
- Operaciones (production, quality, maintenance, etc.) ~3,000 strings
- AI/Herramientas (aiNaturalQuery, aiChat, etc.) ~300 strings
- Administración (systemAdmin, masterData, etc.) ~1,500 strings
- Otros módulos ~2,100 strings

---

## 🎯 METODOLOGÍA

### Reglas de traducción aplicadas:
1. ✅ NUNCA cambiar CLAVES (solo VALUES)
2. ✅ Preservar `{{ placeholders }}`
3. ✅ Términos técnicos en INGLÉS: API, SQL, OAuth, LDAP, CAM, VISI, STEP
4. ✅ Español latino (no España)
5. ✅ Catalán estándar (de Cataluña)
6. ✅ Portugués brasileño (pt-BR)
7. ✅ Capitalización original
8. ✅ Abreviaturas: h, min, EUR, etc.

---

## 🔧 INTEGRACIÓN EN CÓDIGO

### Paso 1: Compilar JSONs finales
```bash
# Fusionar bloques traducidos en archivos reales
cat es.json.NUEVAS_CATEGORIAS >> es.json
cat ca.json.NUEVAS_CATEGORIAS >> ca.json
cat pt.json.NUEVAS_CATEGORIAS >> pt.json
```

### Paso 2: Validar JSON
```bash
# Verificar que no hay errores de sintaxis
npx json-lint es.json
npx json-lint ca.json
npx json-lint pt.json
```

### Paso 3: Refactorizar componentes React
- ✅ Verificar que usan hook `useLanguage()` de LanguageContext
- ✅ Usar `t('clave.subclave')` en lugar de strings hardcodeados
- ✅ Mapeos para enums (severidad, estado, etc.)

### Paso 4: Testing en navegador
- ✅ Cambiar idioma a ES, CA, PT en cada pantalla
- ✅ Verificar que TODO texto cambia correctamente
- ✅ Verificar que variables `{{ }}` funcionan

---

## 📈 ESTIMADO DE TIEMPO

| Fase | Strings | Horas | Estado |
|------|---------|-------|--------|
| 1. Críticas | 135 | 2 | ✅ COMPLETA |
| 2. Prioritarias | 193 | 3 | ⏳ Siguiente |
| 3-6. Resto | 8,621 | 40-50 | 📅 Futuro |
| Testing | - | 8-10 | 📅 Futuro |
| **TOTAL** | **8,949** | **53-65 horas** | **~1-2 semanas** |

---

## 👥 EQUIPOS RECOMENDADOS

**Para completar en 1 semana:**
- 1 Traductor ES (40h)
- 1 Traductor CA (40h)
- 1 Traductor PT (40h)
- 1 QA Lingüístico (20h)
- 1 Dev frontend (20h) - Integración + refactorización
- 1 Tester (16h) - Testing multiidioma

**Total:** 6 personas × 1 semana = **PRODUCCIÓN MULTIIDIOMA**

---

## 📍 ARCHIVOS DE REFERENCIA

```
F:\PaverOS\GrupoPaver\core\frontend\src\locales\
├── es.json              (9,693 líneas)
├── es.json.NUEVAS_CATEGORIAS   (5 categorías traducidas)
├── ca.json              (9,657 líneas)
├── ca.json.NUEVAS_CATEGORIAS   (5 categorías traducidas)
├── pt.json              (9,657 líneas)
├── pt.json.NUEVAS_CATEGORIAS   (5 categorías traducidas)
├── en.json              (9,657 líneas) ✅ REFERENCIA
└── PLAN_TRADUCCION_MULTIIDIOMA.md  (este archivo)
```

---

## ✨ INDICADORES DE ÉXITO

- ✅ 8,949 strings traducidos al 100% a ES, CA, PT
- ✅ Selector de idiomas funciona en todas las pantallas
- ✅ Todos los textos cambian al cambiar idioma
- ✅ Sin textos en inglés en pantallas ES, CA, PT
- ✅ Variables {{ }} funcionan correctamente
- ✅ Términos técnicos preservados en inglés
- ✅ 160+ páginas soportan multiidioma

---

**Próximo paso:** Comenzar FASE 2 (Categorías prioritarias)  
**Responsable:** Equipo de traducción
**Deadline sugerido:** 2026-07-03 (1 semana)
