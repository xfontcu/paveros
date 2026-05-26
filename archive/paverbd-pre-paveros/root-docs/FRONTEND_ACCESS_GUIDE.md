# PaverBD Frontend — Guía de Acceso (Usuario Real + Modo Implementación)

**Fecha:** 2026-05-07  
**Version:** 1.0  
**Objetivo:** Acceder al frontend con dos opciones:
1. **Usuario Real** — Login con email/password (credentials en BD)
2. **Modo Implementación** — Acceso directo sin credenciales (dev-login)

---

## 🚀 OPCIÓN 1: Acceso Rápido (Automatizado)

### Requisitos previos
- Backend corriendo en puerto 8000 (o configure en .env)
- Base de datos `PaverBD` accesible
- Node.js 18+ instalado

### Pasos (Windows)

**1. Abrir dos PowerShell (uno para backend, otro para frontend):**

```powershell
# VENTANA 1: Backend
cd F:\PaverBD\production\backend
python -m venv venv
.\venv\Scripts\Activate.ps1
pip install -r requirements.txt
python -m uvicorn app.main:app --host 127.0.0.1 --port 8000 --reload
```

**2. VENTANA 2: Frontend**

```powershell
# VENTANA 2: Frontend
cd F:\PaverBD\production\frontend
npm install  # Si es primera vez
npm run dev
```

**3. Abrir navegador:**

```
http://localhost:3001
```

---

## 🔐 OPCIÓN 2: Login con Usuario Real

### Credenciales disponibles

Se pueden usar cualquiera de los 57 usuarios poblados en BLOQUE_2_DOME_IAM_POPULATION.sql:

| Email | Password | Rol | Nivel | Empresa |
|-------|----------|-----|-------|---------|
| admin@paver.com | [Ver .env backend] | Admin | 5 | Paver |
| hhamdan@paver.es | [Ver .env backend] | Manager | 4 | Paver |
| usuario1@paver.com | [Por defecto en test] | User | 1 | Grupo Páver |
| ... | ... | ... | ... | ... |

**Nota:** Las contraseñas están configuradas en el backend `.env`. Para OPCIÓN A (desarrollo), todas las contraseñas por defecto en test_users son: `TestPassword123!`

### Pasos en la UI

1. Ir a http://localhost:3001
2. Pantalla de login aparece automáticamente
3. Seleccionar pestaña **"Iniciar Sesión"** (si aparece togglebutton de modo implementación)
4. Ingresar email y contraseña
5. Click **"Iniciar Sesion"**
6. ✅ Acceso autenticado en MODO REAL

---

## ⚡ OPCIÓN 3: Modo Implementación (Dev-Login)

### Qué es
- **dev-login**: Endpoint sin autenticación (`/auth/dev-login`)
- **Uso**: Acceso inmediato durante OPCIÓN A (testing, validación)
- **Restricción**: Solo disponible si `system_mode = IMPLEMENTACION` en BD

### Pasos en la UI

1. Ir a http://localhost:3001
2. Pantalla de login aparece
3. Si `system_mode = IMPLEMENTACION`:
   - Botón **"ENTRAR A PAVERBD"** visible (dorado)
   - Badge amarillo dice: **"MODO IMPLEMENTACIÓN"**
4. Click en el botón dorado
5. ✅ Acceso inmediato sin credenciales

### Cambiar entre modos en login

- **Si estás en Modo Implementación y quieres usuario real:**
  - Click en **"Usar login con credenciales"**
  
- **Si estás en modo Usuario Real y quieres dev-login:**
  - Click en **"Acceso rapido (modo implementacion)"**

---

## 🔄 CAMBIAR ENTRE MODOS

### Cambiar `system_mode` en BD

**Para habilitar dev-login (Modo Implementación):**

```sql
-- En SSMS
USE PaverBD;
GO

UPDATE dome_core.system_state 
SET state_mode = 'IMPLEMENTACION',
    activated_at = GETUTCDATE()
WHERE system_state_id = 1;

-- Verificar
SELECT state_mode, activated_at FROM dome_core.system_state WHERE system_state_id = 1;
```

**Para deshabilitar dev-login (Modo Real):**

```sql
-- En SSMS
UPDATE dome_core.system_state 
SET state_mode = 'PRODUCTION',
    activated_at = GETUTCDATE()
WHERE system_state_id = 1;

-- Verificar
SELECT state_mode FROM dome_core.system_state WHERE system_state_id = 1;
```

---

## 🔐 AUTENTICACIÓN BIOMÉTRICA (Opcional)

El frontend incluye soporte para FIDO2/WebAuthn:

- **Registrar Biométrico**: Button en login → `/auth/biometric-enrollment`
- **Verificar con Biométrico**: Button en login → `/auth/biometric-verify`
- **Login sin Contraseña**: Button en login → `/auth/passwordless-login`

Requiere que el backend tenga los endpoints implementados.

---

## 🛠 TROUBLESHOOTING

### Error: "Acceso denegado" en login usuario real

**Causa:** Credenciales incorrectas o usuario no existe en BD

**Solución:**
1. Verificar que los usuarios están poblados (BLOQUE_2_DOME_IAM_POPULATION.sql ejecutado)
2. Usar credenciales desde la tabla `dome_core.users` en SSMS
3. Si las contraseñas están encriptadas, usar el endpoint `/auth/system-mode` para verificar backend accesible

### Error: "MODO IMPLEMENTACIÓN" no aparece

**Causa:** `system_mode != 'IMPLEMENTACION'` en BD

**Solución:**
1. Ejecutar SQL anterior para cambiar a `IMPLEMENTACION`
2. Recargar página del navegador (F5)

### Error: "Error de conexión con el servidor"

**Causa:** Backend no accesible en puerto 8000

**Solución:**
1. Verificar backend corriendo: `http://127.0.0.1:8000/docs` (SwaggerUI)
2. Verificar puerto en `.env.development`: `VITE_API_URL`
3. Verificar firewall Windows no bloqueando puerto 8000
4. Restart backend: `python -m uvicorn app.main:app --host 127.0.0.1 --port 8000`

### Frontend en blanco / No carga

**Causa:** Vite no compiló correctamente

**Solución:**
1. Limpiar cache: `rm -Recurse dist` (PowerShell)
2. Reinstalar: `npm install --force`
3. Restart: `npm run dev`

---

## 📊 ARQUITECTURA

```
┌─────────────────────────────────────────────────────┐
│                  FRONTEND (React)                    │
│              http://localhost:3001                   │
│                                                      │
│  ┌──────────────────────────────────────────────┐   │
│  │  Login.tsx (Pantalla de Login)               │   │
│  │  • Detecta system_mode via API               │   │
│  │  • Si IMPLEMENTACION → muestra dev-login     │   │
│  │  • Si PRODUCTION → muestra form email+pwd    │   │
│  │  • Toggle entre modos                        │   │
│  └──────────────────────────────────────────────┘   │
│                                                      │
│  AuthContext.tsx (Gestión de sesión)                │
│  • Cookie httpOnly (desde backend)                  │
│  • localStorage (datos display)                     │
│  • Timer inactividad (30min)                        │
└─────────────────────────────────────────────────────┘
                          ↓ (API proxy: /api → backend)
┌─────────────────────────────────────────────────────┐
│               BACKEND (FastAPI)                      │
│              http://127.0.0.1:8000                   │
│                                                      │
│  ┌────────────────────────────────────────────┐     │
│  │  /auth/system-mode                         │     │
│  │  → Retorna: { "mode": "IMPLEMENTACION" }   │     │
│  │  → Determina si dev-login visible          │     │
│  └────────────────────────────────────────────┘     │
│                                                      │
│  ┌────────────────────────────────────────────┐     │
│  │  /auth/dev-login (solo IMPLEMENTACION)     │     │
│  │  POST (sin body) → Cookie httpOnly + user  │     │
│  └────────────────────────────────────────────┘     │
│                                                      │
│  ┌────────────────────────────────────────────┐     │
│  │  /auth/login (PRODUCTION)                  │     │
│  │  POST { email, password }                  │     │
│  │  → Cookie httpOnly + JWT + user data       │     │
│  └────────────────────────────────────────────┘     │
│                                                      │
│  ┌────────────────────────────────────────────┐     │
│  │  /auth/me                                  │     │
│  │  GET → Retorna user data (validar sesión)  │     │
│  └────────────────────────────────────────────┘     │
└─────────────────────────────────────────────────────┘
                          ↓
┌─────────────────────────────────────────────────────┐
│            BASE DE DATOS (SQL Server)               │
│               PAVER-TEC-6/PaverBD                    │
│                                                      │
│  dome_core.users (57 usuarios poblados)             │
│  dome_core.system_state (mode: IMPLEMENTACION)      │
│  dome_iam.mfa_enrollments (TEST DATA)               │
│  dome_iam.behavioral_profiles (TEST DATA)           │
│  ... (342+ rows nuevas de OPCIÓN A)                 │
└─────────────────────────────────────────────────────┘
```

---

## ✅ CHECKLIST PRE-OPCIÓN A

Antes de ejecutar OPCIÓN A (24h continuas), verificar:

- [ ] Backend accesible en http://127.0.0.1:8000
- [ ] Frontend accesible en http://localhost:3001
- [ ] `/auth/system-mode` retorna response válida
- [ ] Usuarios poblados en BD (BLOQUE_2_DOME_IAM_POPULATION.sql ejecutado)
- [ ] `system_state.state_mode` = `IMPLEMENTACION` o `PRODUCTION`
- [ ] `.env.development` presente con `VITE_API_URL=http://127.0.0.1:8000`
- [ ] `npm install` completado (node_modules presente)
- [ ] `npm run dev` ejecutándose sin errores

---

## 🎯 DURANTE OPCIÓN A

**T+0h-T+6h:** 
- Frontend accesible via dev-login
- Monitoreo de sistema_state para cambios
- Backend asegura `/auth/dev-login` funcionando

**T+6h-T+12h:**
- Frontend build realizado (BLOQUE_5_FRONTEND_BUILD.sh)
- E2E tests validando SSMS INSERT → API → React (BLOQUE_5_E2E_TESTS.sql)
- Usuarios + MFA visibles en UI

**T+12h-T+24h:**
- TEAM 5 finaliza validaciones E2E
- Toggle entre usuario real + modo implementación
- Performance monitoreado

---

## 📝 Notas

- El frontend tiene `devMode` detectado automáticamente desde `/auth/system-mode`
- Las credenciales de usuario se cargan de la BD (tabla `dome_core.users`)
- Las contraseñas son hasheadas con bcrypt (nunca se almacenan en plain text)
- Las cookies httpOnly evitan acceso desde JavaScript (protección XSS)
- El timeout de inactividad es 30 minutos (configurable en AuthContext.tsx)
- Los logs del navegador mostrarán detalles de auth si `VITE_LOG_LEVEL=debug`

---

*Guía preparada para OPCIÓN A (2026-05-07 → 2026-05-09)*  
*SSMS Puro 100% | 47 expertos | 11/11 PROMPTS + 6/6 NORMS*
