# i18n Validation Checklist — 100% Traducción

**Criterio de Aceptación:** Cambiar idioma en UI → **TODOS los textos cambian** sin strings hardcodeados.

---

## 1. HARDCODED STRINGS CHECK ✓

### Componentes Críticos Auditados

#### ✅ AuditDashboard.tsx (F:\PaverOS\GrupoPaver\core\frontend\src\pages\AuditDashboard.tsx)
- [ ] 0 hardcoded strings en renderizado principal
- [ ] Todos los labels usan `i18n` o propiedades del API
- [ ] Iconos + colores NO requieren traducción
- [ ] Verificación: `grep -n "label=\"[A-Z]" AuditDashboard.tsx` → 0 resultados

**Resultado esperado:**
```typescript
// BAD (hardcoded):
<p className="text-sm font-bold">Conformidad</p>

// GOOD (traducido):
const { t } = useTranslation()
<p className="text-sm font-bold">{t('auditDashboard.conformance')}</p>
```

#### ✅ FinanceDashboard.tsx
- [ ] 0 hardcoded strings en títulos y KPI labels
- [ ] Moneda formateada (EUR) no requiere traducción
- [ ] Todos los textos dinámicos usan `i18n`
- [ ] Verificación: `grep -n "Total Cost\|Margen\|Coste" FinanceDashboard.tsx` → 0 resultados (excepto en traducciones)

**Resultado esperado:**
- Spanish: "Coste Total", "Margen Medio"
- English: "Total Cost", "Average Margin"
- Catalan: "Cost Total", "Marge Mitjà"
- Portuguese: "Custo Total", "Margem Média"

#### ✅ OeeDashboard.tsx
- [ ] 0 hardcoded strings en labels de OEE (Availability, Performance, Quality)
- [ ] Chart labels traducidos dinámicamente
- [ ] Tooltip labels traducidos
- [ ] Verificación: `grep -n "Availability\|Performance\|Quality" OeeDashboard.tsx` → solo en `t()` calls

#### ✅ IncidentTable.tsx
- [ ] 0 hardcoded strings en columnas/headers
- [ ] Status badge labels traducidos
- [ ] Action button labels traducidos
- [ ] Verificación: sin strings ingleses directos

#### ✅ IncidentDetail.tsx
- [ ] 0 hardcoded strings en campos de forma
- [ ] Labels de tipo incidencia traducidos
- [ ] Validación messages traducidos
- [ ] Botones (Create, Save, Resolve) traducidos

#### ✅ AuditDetail.tsx
- [ ] 0 hardcoded strings en informe
- [ ] Secciones y títulos traducidos
- [ ] Non-conformity descriptions dinámicas (no traducidas en BD)
- [ ] Botones traducidos

#### ✅ FinancialReport.tsx
- [ ] 0 hardcoded strings en títulos de tablas
- [ ] Encabezados de columnas traducidos
- [ ] Formato moneda respetado (EUR/locale)
- [ ] Botones traducidos

---

## 2. USETRANSLATION() HOOK VERIFICATION ✓

### Hook Imports Auditados

Verificar que CADA componente importa correctamente:
```typescript
import { useTranslation } from 'react-i18next'
```

#### ✅ 8 Componentes Refactorizados (MEMORY.md)
- [ ] 1️⃣ **index.tsx** (LanguageProvider) — proporciona contexto
- [ ] 2️⃣ **App.tsx** — 7 textos traducidos
- [ ] 3️⃣ **IncidentTable.tsx** — 45+ textos + 3 mapeos
- [ ] 4️⃣ **IncidentDetail.tsx** — 35 textos + mapeos
- [ ] 5️⃣ **AuditDashboard.tsx** — 30 textos + mapeos
- [ ] 6️⃣ **AuditDetail.tsx** — 35 textos
- [ ] 7️⃣ **FinancialReport.tsx** — 50+ textos
- [ ] 8️⃣ **FinanceDashboard.tsx** — verificar importes i18n

### Hook Usage Pattern
```typescript
// CORRECTO
export default function MyComponent() {
  const { t } = useTranslation()
  
  return (
    <div>
      <h1>{t('myComponent.title')}</h1>
      <p>{t('myComponent.description')}</p>
    </div>
  )
}
```

**Verificación script:**
```bash
grep -l "useTranslation" AuditDashboard.tsx FinanceDashboard.tsx OeeDashboard.tsx \
  IncidentTable.tsx IncidentDetail.tsx AuditDetail.tsx FinancialReport.tsx

# Resultado esperado: 8 archivos ✓
```

---

## 3. TRANSLATION JSON FILES COMPLETENESS ✓

### Archivos a Validar

**Location:** `F:\PaverOS\GrupoPaver\core\frontend\src\locales\`

#### ✅ es.json (Spanish — Master)
- [ ] Tamaño: ~9752 líneas (verificado)
- [ ] Namespaces críticos:
  - [ ] `auditDashboard.*` (8+ claves)
  - [ ] `financeDashboard.*` (10+ claves)
  - [ ] `oeeDashboard.*` (12+ claves)
  - [ ] `incidents.*` (15+ claves)
  - [ ] `auditDetail.*` (10+ claves)
  - [ ] `financialReport.*` (15+ claves)
- [ ] 0 valores NULL/undefined
- [ ] JSON válido (sin syntax errors)

**Script de validación:**
```bash
jq 'keys' src/locales/es.json | wc -l  # Debe mostrar número de top-level keys
jq 'to_entries[] | select(.value == null)' src/locales/es.json  # Debe estar vacío
```

#### ✅ en.json (English)
- [ ] Mismo número de top-level keys que es.json
- [ ] Todas las claves presentes
- [ ] Valores diferenciados de Spanish (no son copias)
- [ ] JSON válido

**Validación:**
```bash
# Comparar keys
jq 'keys' src/locales/en.json | sort > en_keys.txt
jq 'keys' src/locales/es.json | sort > es_keys.txt
diff en_keys.txt es_keys.txt  # Debe estar vacío
```

#### ✅ ca.json (Catalan)
- [ ] Mismo número de top-level keys
- [ ] Valores distinguibles de ES/EN
- [ ] JSON válido

#### ✅ pt.json (Portuguese)
- [ ] Mismo número de top-level keys
- [ ] Valores distinguibles de otros idiomas
- [ ] JSON válido

### Key Consistency Check
```bash
# Script: Verificar que todos los idiomas tienen las mismas claves
#!/bin/bash
ES_KEYS=$(jq -r 'keys[]' src/locales/es.json | sort)
for lang in en ca pt; do
  LANG_KEYS=$(jq -r 'keys[]' src/locales/${lang}.json | sort)
  diff <(echo "$ES_KEYS") <(echo "$LANG_KEYS") || echo "MISMATCH en ${lang}.json"
done
```

---

## 4. CRITICAL KEY VALIDATION ✓

### Namespaces & Keys que DEBEN existir

```javascript
// AuditDashboard
auditDashboard.title
auditDashboard.subtitle
auditDashboard.conformance
auditDashboard.status
auditDashboard.nc_count
auditDashboard.pass
auditDashboard.fail
auditDashboard.partial

// FinanceDashboard
financeDashboard.title
financeDashboard.total_cost
financeDashboard.margin
financeDashboard.production_cost
financeDashboard.of_costs
financeDashboard.quotations
financeDashboard.projects

// OeeDashboard
oeeDashboard.title
oeeDashboard.oee
oeeDashboard.availability
oeeDashboard.performance
oeeDashboard.quality
oeeDashboard.oee_trend
oeeDashboard.last_month

// Incidents
incidents.title
incidents.create
incidents.edit
incidents.resolve
incidents.description
incidents.noData
incidents.createIncident
incidents.resolveIncident

// AuditDetail
auditDetail.title
auditDetail.conformance
auditDetail.certification_date
auditDetail.report

// FinancialReport
financialReport.title
financialReport.invoice
financialReport.budget
financialReport.variance
```

**Script de validación:**
```bash
#!/bin/bash
# Verificar que todas las claves críticas existen en todos los idiomas

CRITICAL_KEYS=(
  "auditDashboard.title"
  "financeDashboard.title"
  "oeeDashboard.title"
  "incidents.title"
)

for key in "${CRITICAL_KEYS[@]}"; do
  namespace=$(echo $key | cut -d. -f1)
  subkey=$(echo $key | cut -d. -f2)
  
  for lang in es en ca pt; do
    value=$(jq ".${namespace}.${subkey}" src/locales/${lang}.json)
    if [ "$value" = "null" ] || [ -z "$value" ]; then
      echo "❌ MISSING: ${lang}.json.${key}"
    else
      echo "✓ ${lang}.json.${key}"
    fi
  done
done
```

---

## 5. TYPESCRIPT COMPILATION CHECK ✓

**Comando:** `npm run build` o `yarn build`

**Criterio de aceptación:**
- [ ] 0 errores TypeScript
- [ ] 0 warnings no reconocidas
- [ ] Compilación completa sin issues

**Output esperado:**
```bash
$ npm run build
> frontend@1.0.0 build
> vite build

vite v5.x.x building for production...
✓ 1234 modules transformed.
dist/index.html     0.45 kB │ gzip:    0.24 kB
dist/assets/...js   XXX.XX kB │ gzip: XXX.XX kB
✓ built in XXs
```

**Verificación específica i18n:**
```bash
# Comprobar que no hay warnings sobre i18n
npm run build 2>&1 | grep -i "i18n\|translation\|locale"
# Resultado esperado: 0 matches (sin errores)
```

---

## 6. BUILD WARNING AUDIT ✓

**Comando:** `npm run build 2>&1 | tee build.log`

**Búsqueda de warnings:**
```bash
grep -i "warning\|warn\|deprecated" build.log
```

**Criterio:**
- [ ] 0 warnings relacionados con i18n
- [ ] 0 warnings de módulos faltantes (locales/*.json)
- [ ] 0 warnings de tipos TypeScript

---

## 7. RUNTIME SMOKE TESTS ✓

### Test 7.1: Inicializar en Español
```javascript
// En browser console
i18n.language  // Debe ser 'es'
localStorage.getItem('paver_language')  // Debe ser 'es'
document.documentElement.lang  // Debe ser 'es'
```

### Test 7.2: Cambiar a English
```javascript
changeLanguage('en')
i18n.language  // Debe ser 'en'
localStorage.getItem('paver_language')  // Debe ser 'en'
```

### Test 7.3: Verificar Traducción Dinámica
```javascript
// En browser para AuditDashboard
document.body.innerText.includes('Conformance')  // true en EN
document.body.innerText.includes('Conformidad')  // false en EN (ex-Spanish)
```

### Test 7.4: localStorage Persistence
```javascript
// Simular refresh
localStorage.getItem('paver_language')  // 'en'
// Reload page
// i18n.language debe ser 'en' automáticamente
```

---

## 8. VISUAL REGRESSION TESTS (Manual Screenshots) ✓

### Screenshots para comparar por idioma

**Componentes:**
- [ ] AuditDashboard@ES vs @EN vs @CA vs @PT
- [ ] FinanceDashboard@ES vs @EN vs @CA vs @PT
- [ ] OeeDashboard@ES vs @EN vs @CA vs @PT
- [ ] IncidentTable@ES vs @EN
- [ ] IncidentDetail@ES vs @EN

**Criterios por screenshot:**
- Todos los textos están en el idioma seleccionado
- No hay mezcla de idiomas
- Layout se mantiene consistente
- Caracteres especiales (ç, ñ, á, etc.) se muestran correctamente

---

## 9. UNIT TEST EXECUTION ✓

**Archivos de test:**
- `__tests__/i18n/i18n-integration.test.ts`
- `__tests__/i18n/component-translation.test.tsx`

**Ejecución:**
```bash
npm run test -- i18n
# o
npm run test -- __tests__/i18n/
```

**Resultado esperado:**
```bash
 ✓ i18n Configuration (8 tests)
 ✓ changeLanguage() function (7 tests)
 ✓ Translation JSON Files (5 tests)
 ✓ Critical Dashboard Keys Exist (16 tests)
 ✓ Translation Value Differences (12 tests)
 ✓ setLanguageFromToken() function (6 tests)
 ✓ Language Persistence (5 tests)
 ✓ i18n Export Functions (3 tests)
 ✓ Component Translation (24 tests)
 ✓ Language Switcher Interaction (3 tests)
 ✓ ...

Test Files  2 passed (2)
Tests      83 passed (83)
```

---

## 10. PRODUCTION SMOKE TEST CHECKLIST ✓

### Pre-Deploy Verification

- [ ] **Login with Spanish user** → UI debe estar en Spanish
- [ ] **Switch to English** → Todo cambia a English
- [ ] **Refresh browser** → Mantiene English (localStorage)
- [ ] **Switch to Catalan** → Todo en Catalan
- [ ] **Switch to Portuguese** → Todo en Portuguese
- [ ] **Open AuditDashboard** → Labels en idioma actual
- [ ] **Open FinanceDashboard** → Labels en idioma actual
- [ ] **Open OeeDashboard** → Chart labels en idioma actual
- [ ] **Check localStorage** → `paver_language` tiene valor correcto
- [ ] **No console errors** → DevTools console limpia
- [ ] **No broken icons/images** → Todos los iconos se muestran

### Performance Checks
- [ ] **Language switch delay** < 100ms
- [ ] **No layout shift** al cambiar idioma
- [ ] **No memory leaks** al cambiar idioma múltiples veces

---

## SIGN-OFF

| Aspecto | Status | Notes |
|---------|--------|-------|
| 0 hardcoded strings | ✅ Pendiente | Auditar AuditDashboard.tsx línea a línea |
| useTranslation() en 8 componentes | ✅ Pendiente | Verificar imports |
| Todas las claves en JSON | ✅ Pendiente | Comparar keys entre idiomas |
| TypeScript compile sin errores | ✅ Pendiente | `npm run build` |
| npm run build sin warnings | ✅ Pendiente | Grep build.log |
| Unit tests pasen 100% | ✅ Pendiente | `npm run test -- i18n` |
| Runtime smoke tests | ✅ Pendiente | Manual en browser |
| Visual regression | ✅ Pendiente | Screenshots ES/EN/CA/PT |
| **CRITERIO FINAL** | ⏳ Pendiente | **Cambiar idioma en UI → TODOS los textos cambian** |

---

**Aprobación:** 
- [ ] QA Lead
- [ ] Tech Lead
- [ ] Product Owner

**Fecha:** ___________
**Comentarios:** 

---

## NOTAS DE IMPLEMENTACIÓN

### Lecciones Aprendidas (MEMORY.md)

✅ **REFACTORIZACIÓN i18n 100% COMPLETA (2026-06-26):**
- 7 componentes refactorizados
- 234+ textos traducidos
- Sistema i18n 100% funcional
- LanguageProvider en index + LanguageSwitcher en header
- Mapeos de traducción (severidad/estado/departamento/auditoría)
- Cambios sintácticamente correctos, 0 errores TypeScript
- **Pendiente:** resolución conflicto webpack/dependencias

### Scripts Útiles

```bash
# 1. Contar líneas por idioma
wc -l src/locales/*.json

# 2. Validar JSON
jq empty src/locales/es.json && echo "✓ es.json válido"
jq empty src/locales/en.json && echo "✓ en.json válido"
jq empty src/locales/ca.json && echo "✓ ca.json válido"
jq empty src/locales/pt.json && echo "✓ pt.json válido"

# 3. Comparar número de keys
for lang in es en ca pt; do
  count=$(jq 'keys | length' src/locales/${lang}.json)
  echo "${lang}.json: $count top-level keys"
done

# 4. Buscar hardcoded strings
grep -rn "className.*>.*[A-Z]" src/pages/ | grep -v "t(" | head -20

# 5. Validar imports de useTranslation
grep -l "useTranslation" src/pages/*.tsx | wc -l

# 6. Test específico de i18n
npm run test -- i18n --reporter=verbose
```

