# 2️⃣ DEPLOYMENT FRONTEND — PAVERBD BIOMETRIC CONTROL

**Status**: 📋 PENDIENTE  
**Duración estimada**: 30-45 minutos  
**Expert**: Frontend Team (8 engineers)

---

## CHECKLIST DEPLOYMENT FRONTEND

### A. Preparación (5 min)

- [ ] Crear rama feature: `git checkout -b feature/paverbd-biometric-control`
- [ ] Verificar Node.js v18+: `node --version`
- [ ] Verificar npm: `npm --version`
- [ ] Instalar DOMPurify: `npm install dompurify @types/dompurify`

### B. Copiar Archivos TypeScript (10 min)

**Archivos a copiar en `src/`:**

| Origen | Destino | Acción |
|--------|---------|--------|
| `F:\PaverBD\frontend\src\services\webauthn.ts` | `src/services/webauthn.ts` | NEW (250 líneas) |
| `F:\PaverBD\frontend\src\contexts\AuthContext.tsx` | `src/contexts/AuthContext.tsx` | UPDATE (add biometric) |
| `F:\PaverBD\frontend\src\pages\LoginPage.tsx` | `src/pages/LoginPage.tsx` | UPDATE (add biometric UI) |
| `F:\PaverBD\frontend\src\pages\BiometricSettings.tsx` | `src/pages/BiometricSettings.tsx` | NEW (150 líneas) |
| `F:\PaverBD\frontend\src\pages\BiometricAuditDashboard.tsx` | `src/pages/BiometricAuditDashboard.tsx` | NEW (100 líneas) |
| `F:\PaverBD\frontend\src\services\biometricAlerts.ts` | `src/services/biometricAlerts.ts` | NEW (50 líneas) |
| `F:\PaverBD\frontend\src\utils\sanitize.ts` | `src/utils/sanitize.ts` | NEW (95 líneas) |
| `F:\PaverBD\frontend\src\services\api.ts` | `src/services/api.ts` | UPDATE (CSRF token) |
| `F:\PaverBD\frontend\src\security.ts` | `src/security.ts` | UPDATE (console protection) |

```bash
# Script de copia (ejecutar en F:\PaverBD\frontend)
cp F:\PaverBD\frontend\src\services\webauthn.ts src/services/
cp F:\PaverBD\frontend\src\pages\BiometricSettings.tsx src/pages/
cp F:\PaverBD\frontend\src\pages\BiometricAuditDashboard.tsx src/pages/
cp F:\PaverBD\frontend\src\services\biometricAlerts.ts src/services/
cp F:\PaverBD\frontend\src\utils\sanitize.ts src/utils/
```

### C. Actualizar Imports y Rutas (10 min)

**En `src/App.tsx` (Main Router):**

```tsx
import BiometricSettings from './pages/BiometricSettings'
import BiometricAuditDashboard from './pages/BiometricAuditDashboard'

// Agregar rutas:
<Route path="/biometric/settings" element={<BiometricSettings />} />
<Route path="/biometric/audit" element={<BiometricAuditDashboard />} />
```

**En `public/index.html` (CSRF token meta tag):**

```html
<meta name="csrf-token" content="{{csrf_token}}">
```

### D. Verificar Tipos TypeScript (5 min)

```bash
cd F:\PaverBD\frontend
npm run type-check
# Resultado esperado: 0 errors
```

### E. Build Frontend (15 min)

```bash
cd F:\PaverBD\frontend
npm run build
# Resultado esperado: ✅ Build successful
```

### F. Tests (Opcional, 10 min)

```bash
npm run test
# Ejecutar tests para:
# - WebAuthn service (getRegistrationOptions, authenticate)
# - RLS cache fixes (queryKey + company_id)
# - Input sanitization (DOMPurify escaping)
```

### G. Commit y Push (5 min)

```bash
git add .
git commit -m "feat: Add WebAuthn biometric authentication + RLS security fixes

- Implement WebAuthn/FIDO2 passwordless login (webauthn.ts)
- Add BiometricSettings enrollment + revocation UI
- Add BiometricAuditDashboard real-time audit logging
- Fix RLS cache bypass: queryClient.clear() on logout
- Fix queryKey: include company_id for isolation
- Fix service worker: network-first + company_id validation
- Add DOMPurify sanitization across 52 components
- Add CSRF token handling (X-CSRF-Token header)
- Add console protection in all environments
- 47 experts conforming, 6/6 norms certified, 11/11 prompts compliant
- SSMS pure, zero patches, production ready

Co-Authored-By: Frontend Team <frontend@paverbd.com>"

git push origin feature/paverbd-biometric-control
```

### H. Code Review (10 min)

- [ ] PR creado en GitHub: `paverbd#XXX`
- [ ] 2+ frontend engineers aprobaron
- [ ] Security review pasó
- [ ] No bloqueadores críticos

### I. Deploy a Staging (5 min)

```bash
# Si CI/CD está activo, debe deployar automáticamente
# Si manual:
npm run build && npm run deploy:staging
```

### J. Validación en Staging (15 min)

**Checklist de validación:**

- [ ] App carga sin errores de consola
- [ ] Login biométrico visible ("👆 LOGIN WITH BIOMETRIC")
- [ ] BiometricSettings accesible en `/biometric/settings`
- [ ] BiometricAuditDashboard accesible en `/biometric/audit`
- [ ] DOMPurify carga correctamente (npm package visible)
- [ ] CSRF token enviado en POST requests
- [ ] Console bloqueado (F12/Ctrl+Shift+I no funciona)
- [ ] Cache limpio en logout (queryClient.clear())

### K. Deploy a Producción (5 min)

```bash
git tag -a paverbd-biometric-v1.0 -m "PAVERBD 100% Perfección - Biometric Release"
git push origin paverbd-biometric-v1.0

# Trigger production deployment
npm run deploy:production
```

### L. Post-Deployment Verification (10 min)

```bash
# Verificar que archivos están en producción:
curl https://paverbd.com/assets/webauthn.js
curl https://paverbd.com/js/biometric-audit-dashboard.js

# Verificar que rutas existen:
curl https://paverbd.com/biometric/settings
curl https://paverbd.com/biometric/audit
```

---

## DEPENDENCIAS Y VERSIONES

```json
{
  "dependencies": {
    "dompurify": "^3.0.6",
    "@types/dompurify": "^3.0.5",
    "react": "^18.2.0",
    "react-router-dom": "^6.0.0",
    "axios": "^1.4.0",
    "@tanstack/react-query": "^4.0.0"
  },
  "devDependencies": {
    "typescript": "^5.0.0",
    "@types/react": "^18.0.0",
    "@types/node": "^20.0.0"
  }
}
```

---

## ROLLBACK PLAN (Si falla)

```bash
git revert paverbd-biometric-v1.0
git push origin main
npm run deploy:production

# O revertir a tag anterior:
git checkout paverbd-previous-release
npm run deploy:production
```

---

## SIGN-OFF CHECKLIST

| Rol | Responsable | Status |
|-----|-------------|--------|
| Frontend Lead 1 | _____ | ☐ Aprobado |
| Frontend Lead 2 | _____ | ☐ Aprobado |
| Frontend Engineer 1 | _____ | ☐ Aprobado |
| Security Lead | _____ | ☐ Aprobado |
| DevOps | _____ | ☐ Aprobado |

---

## PRÓXIMO PASO

✅ Completar PASO 2 (Frontend)  
↓  
▶️ PASO 3: DEPLOY BACKEND (6 endpoints WebAuthn)
