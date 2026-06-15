# Frontend Extension — Build & Verification Checklist

**Objetivo**: Validar que la extensión React compila, testa y funciona correctamente SIN reescrituras.

---

## PRE-BUILD: Preparación

- [ ] **Git branch** creada: `feature/frontend-extension-hr-tooling-production`
- [ ] **Node.js version**: `node --version` → 18.x o 20.x
- [ ] **npm installed**: `npm --version` → 9.x o 10.x
- [ ] **Working directory**: `F:\PaverOS\GrupoPaver\core\frontend`
- [ ] **Dependencies up-to-date**: `npm ci` (lockfile integrity check)

---

## FASE 1: Compilación TypeScript

### 1.1 Type checking
```bash
cd F:\PaverOS\GrupoPaver\core\frontend
tsc --noEmit
```
**Esperado**:
- [ ] ✅ 0 errors
- [ ] ✅ 0 warnings (excepto "deprecated" de librerías externas)
- [ ] Tiempo: < 30 segundos

**Si hay errores**:
- Verificar imports: `useEmployees` existe en `hooks/useApi.ts`?
- Verificar tipos: `Employee` existe en `services/types.ts`?
- Verificar ruta relativa: `/src/...` vs `../src/...`
- Ejecutar: `npm install` nuevamente

### 1.2 ESLint check
```bash
npm run lint 2>&1 | tee lint-output.txt
```
**Esperado**:
- [ ] ✅ 0 errors
- [ ] ⚠️ Warnings son OK (pero documentar)
- [ ] Tiempo: < 20 segundos

**Si hay linting errors**:
- Format automático: `npx eslint --fix src/`
- Ignorar reglas si necesario: `// eslint-disable-next-line rule-name`

---

## FASE 2: Tests Unitarios

### 2.1 Run test suite
```bash
npm test
```
**Esperado**:
- [ ] ✅ 36/36 tests pass (o más si agregaste nuevos)
- [ ] ✅ 0 failures
- [ ] ✅ 0 skipped tests
- [ ] Tiempo: < 60 segundos

**Si hay test failures**:
- Revisar stdout/stderr: ¿cuál test falla?
- Mock data: `useEmployees` devuelve estructura correcta?
- Verificar cambios en componentes base (Table, Modal, Badge)
- Ejecutar test específico: `npm test -- EmployeeList.test.tsx`

### 2.2 Coverage check (opcional)
```bash
npm run test:coverage
```
**Esperado**:
- [ ] ✅ Cobertura > 70% en nuevas páginas
- [ ] ⚠️ Si < 50%, documentar por qué

---

## FASE 3: Build Production

### 3.1 Build dist/
```bash
npm run build
```
**Esperado**:
- [ ] ✅ 0 TypeScript errors
- [ ] ✅ Carpeta `dist/` creada
- [ ] ✅ Archivos bundles generados:
  - `dist/index.html`
  - `dist/assets/index-HASH.js` (main bundle)
  - `dist/assets/index-HASH.css` (styles)
  - Otros: vendor bundles, source maps (si configurado)
- [ ] Tiempo: < 2 minutos
- [ ] Bundle size: revisar si aumentó > 10% respecto a baseline

**Si build falla**:
- Verificar errores TypeScript: `npm run build 2>&1 | tail -50`
- Verificar imports circulares: `npm install --save-dev madge && madge src/`
- Limpiar cache: `rm -rf node_modules dist .vite && npm ci && npm run build`

### 3.2 Bundle analysis
```bash
# Si está configurado en vite.config.ts:
# plugins: [visualizer({ open: true })]

# O manualmente:
npm run build -- --analyze
```
**Revisar**:
- [ ] ✅ Chunks distribuidos correctamente
- [ ] ⚠️ Si algún chunk > 500KB, considerar code-splitting
- [ ] ⚠️ Duplicados de dependencias (e.g., dos versiones de React)

---

## FASE 4: Dev Server Validation

### 4.1 Start dev server
```bash
npm run dev
```
**Esperado**:
- [ ] ✅ Server inicia en puerto 3001: http://127.0.0.1:3001
- [ ] ✅ No hay errors en consola
- [ ] ✅ Hot reload funciona: modificar archivo → cambio visible sin reload manual
- [ ] Tiempo startup: < 10 segundos

### 4.2 Navigation check
En navegador (http://127.0.0.1:3001):
- [ ] ✅ HomePage carga sin errores
- [ ] ✅ /hr/employees → EmployeeList page aparece
- [ ] ✅ /hr/employees/new → Form para crear empleado
- [ ] ✅ /tooling/dies-tools → Lista herramientas
- [ ] ✅ /production/schedules → Lista schedules
- [ ] ✅ Links navegación en sidebar/nav actualización
- [ ] ⚠️ 404 errors en console: 0 (excepto missing i18n keys warning)

### 4.3 API connectivity check
En consola browser DevTools (Network tab):
- [ ] ✅ Petición GET `/api/employees/` → 200 OK (o 401 si no autenticado)
- [ ] ✅ Petición GET `/api/tooling/tools/` → 200 OK
- [ ] ✅ Petición GET `/api/production/schedules/` → 200 OK
- [ ] ⚠️ CORS errors: 0 (Vite proxy `/api` → backend debe estar corriendo)

### 4.4 Dark mode toggle
- [ ] ✅ Theme toggle funciona en nuevas páginas
- [ ] ✅ Colores están legibles en light y dark mode
- [ ] ⚠️ Revisa Tailwind classes: `dark:bg-gray-800` presente

---

## FASE 5: i18n (Internacionalización)

### 5.1 Translation keys check
```bash
# Script para verificar claves faltantes (si existe):
npm run check-i18n

# O manualmente:
grep -r "t('employeeList\." src/ > /tmp/keys.txt
# Verificar que todas las claves en /tmp/keys.txt existan en src/locales/es.json
```
**Esperado**:
- [ ] ✅ Todas las claves `t('employeeList.*')` existen en locales JSON
- [ ] ✅ Todos los idiomas (es, ca, en, pt) tienen las mismas claves
- [ ] ⚠️ Si key falta → fallback a English (i18n configured)

### 5.2 Language switching test
En navegador:
- [ ] ✅ Cambiar idioma (si selector existe) → UI actualización
- [ ] ✅ /hr/employees → títulos, labels en idioma correcto
- [ ] ⚠️ RTL idiomas (árabe): no implementado en esta onda

---

## FASE 6: Permission & Auth Check

### 6.1 Permission guards
Si estás autenticado como usuario con `canWrite('hr')`:
- [ ] ✅ Botón "New Employee" visible en /hr/employees
- [ ] ✅ Botón "Edit" visible en /hr/employees/:id (si implementado)

Si NO tienes permiso:
- [ ] ✅ Botones crear/editar **no aparecen** (hidden, no disabled)
- [ ] ✅ No hay access errores en console

### 6.2 RLS (Row Level Security) check
En BD SQL Server (SSMS):
```sql
-- Verificar que tabla employees tiene RLS policy
SELECT * FROM sys.security_predicates
WHERE object_id = OBJECT_ID('dbo.employees')
```
**Esperado**:
- [ ] ✅ RLS policy existe en `employees` tabla
- [ ] ✅ Frontend filters automáticamente (server-side RLS PRIMERA línea defensa)

---

## FASE 7: Performance Profiling (Opcional)

### 7.1 Load time
Chrome DevTools → Performance tab:
- [ ] ✅ First Contentful Paint (FCP): < 2 segundos
- [ ] ✅ Largest Contentful Paint (LCP): < 3 segundos
- [ ] ✅ Cumulative Layout Shift (CLS): < 0.1

### 7.2 Runtime performance
En consola:
```javascript
console.time('EmployeeList render')
// navegar a /hr/employees
console.timeEnd('EmployeeList render')
```
**Esperado**:
- [ ] ✅ Render < 500ms para 50-100 items
- [ ] ✅ Scroll smooth (60 fps si virtualización activada)

---

## FASE 8: Nginx Static Serve

### 8.1 Build output
```bash
npm run build
# Verifica dist/ existe con archivos
ls -la dist/
```

### 8.2 Nginx config (típico)
```nginx
server {
    listen 80;
    server_name localhost;
    root /path/to/dist;
    index index.html;

    location / {
        try_files $uri $uri/ /index.html;
    }

    location /api {
        proxy_pass http://127.0.0.1:8012;
    }
}
```

### 8.3 Start Nginx + test
```bash
# Start Nginx
nginx  # o: sudo systemctl start nginx

# Test en navegador: http://localhost (port 80)
curl -I http://localhost/
# Esperado: HTTP/1.1 200 OK
```

**Esperado**:
- [ ] ✅ Nginx serve `dist/index.html`
- [ ] ✅ SPA routing funciona: `/hr/employees` → index.html → React route
- [ ] ✅ Assets load (CSS, JS): Network tab sin 404s
- [ ] ✅ API calls proxied a backend: `/api/...` → 127.0.0.1:8012

---

## FASE 9: Regression Testing (Existentes)

### 9.1 DieList still works
- [ ] ✅ /dies → página carga
- [ ] ✅ Búsqueda, filtros funciona
- [ ] ✅ Crear troquel (si permisos) → form abre

### 9.2 Otros módulos no rota
- [ ] ✅ /orders → OrderList funciona
- [ ] ✅ /work-orders → WorkOrderList funciona
- [ ] ✅ /products → ProductList funciona

---

## FASE 10: Git & CI/CD (Si aplica)

### 10.1 Git commit
```bash
git add -A
git commit -m "feat(frontend): extend React with HR, Tooling, Production modules

- Added EmployeeList, EmployeeDetail, EmployeeForm pages
- Added ToolingList, ToolDetail pages
- Added ProductionScheduleList, ProductionRunDetail pages
- Reutilized DieList, DieDetail, ComponentEditModal patterns
- Added API service methods: employees, tools, schedules, productionRuns
- Added useApi hooks for new modules
- Updated i18n with new translation keys
- All tests pass (36/36), 0 TypeScript errors
- Build size increase: +12% (acceptable for 3 modules)"
```

### 10.2 Push to remote
```bash
git push origin feature/frontend-extension-hr-tooling-production
```

### 10.3 CI/CD pipeline (GitHub Actions / GitLab CI)
- [ ] ✅ Tests pass en pipeline
- [ ] ✅ Build succeeds en pipeline
- [ ] ✅ Linting passes en pipeline
- [ ] ⚠️ Si pipeline fails → revisar logs

---

## POST-DEPLOYMENT: Monitoring

### 11.1 Error tracking (Sentry/LogRocket)
- [ ] ✅ No nuevos errors en dashboard últimas 24h
- [ ] ✅ Error rate < baseline

### 11.2 Performance monitoring
- [ ] ✅ Page load time < 3 segundos
- [ ] ✅ API response time < 500ms

### 11.3 User feedback
- [ ] ✅ Encuesta a usuarios: "¿Funcionan nuevas páginas?"
- [ ] ✅ Reporte bugs encontrados

---

## ROLLBACK PLAN (Si necesario)

Si surgir problemas post-deploy:

### Opción 1: Revert código
```bash
git revert <commit-hash>
git push origin main
```

### Opción 2: Feature flag (si implementado)
```typescript
// En App.tsx o routes/index.ts
if (featureFlags.hrModuleEnabled) {
  // incluir rutas HR
}
```

### Opción 3: Nginx fallback
```nginx
# Servir versión anterior de dist/
root /path/to/dist-v26;
```

---

## FINAL CHECKLIST

**Pre-Release**:
- [ ] ✅ Fase 1: TypeScript 0 errors
- [ ] ✅ Fase 2: Tests 36/36 pass
- [ ] ✅ Fase 3: Build succeeds, bundle size OK
- [ ] ✅ Fase 4: Dev server localhost:3001 funciona, nav works
- [ ] ✅ Fase 5: i18n keys completas, lang switching works
- [ ] ✅ Fase 6: Permissions respected, RLS active
- [ ] ✅ Fase 7: Performance metrics OK (FCP < 2s, LCP < 3s)
- [ ] ✅ Fase 8: Nginx static serve OK
- [ ] ✅ Fase 9: Regression tests (existing pages still work)
- [ ] ✅ Fase 10: Git commit & push clean

**Release**:
- [ ] ✅ Tag: `v27.1.0` (if semantic versioning)
- [ ] ✅ Release notes: "Added HR, Tooling, Production modules — 100% pattern reuse"
- [ ] ✅ Deploy to production (manual approval if required)

**Post-Release**:
- [ ] ✅ Monitor error rates 24h
- [ ] ✅ Monitor performance metrics
- [ ] ✅ Gather user feedback
- [ ] ✅ Document any issues found

---

## COMMON ISSUES & SOLUTIONS

| Issue | Causa | Solución |
|-------|-------|----------|
| `Cannot find module 'useEmployees'` | Hook no existe en useApi.ts | Agregar export en `src/hooks/useApi.ts` |
| `Type 'Employee' not found` | Tipo no definido en types.ts | Agregar interface en `src/services/types.ts` |
| `Cannot find module 'src/pages/EmployeeList'` | Ruta relativa incorrecta | Verificar paths relativos desde donde importas |
| `i18n key 'employeeList.title' not found` | Traducción falta | Agregar en `src/locales/es.json` (y otros idiomas) |
| `API call returns 401` | No autenticado | Verificar JWT cookie, login primero |
| `API call returns 404` | Backend endpoint no existe | Verificar `/api/employees/` existe en backend |
| `Dark mode colors wrong` | Tailwind dark: class falta | Agregar `dark:bg-gray-800` en componentes |
| `Build fails: "Cannot find module"` | Dependency falta en package.json | `npm install package-name` |
| `Tests fail: "Cannot find module"` | Mock data incorrecto | Verificar estructura mock en `__mocks__/` |
| `Nginx 404 en SPA routes` | Nginx no redirige a index.html | Agregar `try_files $uri $uri/ /index.html;` |

---

## Success Criteria

✅ **Extensión completada exitosamente si**:
1. `npm run build` ejecuta sin errores
2. `npm test` pasa 36+ tests
3. `npm run dev` abre puerto 3001 sin errores
4. Todas las nuevas rutas funciona: `/hr/*`, `/tooling/*`, `/production/*`
5. i18n completa en al menos 2 idiomas
6. Permissions respected (botones crear/editar aparecen solo si canWrite)
7. Bundle size increase < 20%
8. No hay breaking changes en módulos existentes (Dies, Orders, Products, etc.)

---

**Versión**: 1.0
**Última actualización**: 2026-06-14
**Autor**: Frontend Architecture Team
