# Notas migración frontend legacy → PaverOS (2026-05-20)

Migración realizada en sesión 2026-05-20 (hilo #15, trabajo autónomo) desde
`F:/PaverBD/production/frontend/` → `F:/PaverOS/frontend/`.

## Archivos migrados desde legacy

- `Dockerfile` — multi-stage build node:20-alpine + nginx:alpine
- `nginx.conf` — server con CSP, rate limit, SPA fallback
- `.dockerignore`
- `.env.development` — vars Vite para desarrollo
- `.env.production` — vars Vite para producción
- `RUN_FRONTEND.bat` — launcher Windows
- `start-vite.cjs` — wrapper Node
- `ts_check.txt` — output anterior de tsc
- `frontend.log` — log anterior

## ⚠️ Discrepancias detectadas (requieren revisión Director)

### 1. Puerto backend inconsistente entre entornos

| Archivo | Puerto backend usado | Puerto backend real (sesión 2026-05-20) |
|---|---|---|
| `.env.development` | `8012` | `8012` ✅ |
| `.env.production` | `8000` | `8012` ✅ |
| `nginx.conf` | `8002` | `8012` ✅ |

**RESUELTO 2026-05-20 por Haiku**: Todos los 3 archivos unificados a puerto `8012`.

### 2. `VITE_RP_NAME=PaverBD` (i18n branding)

Los `.env.*` mantienen `VITE_RP_NAME=PaverBD`. Tras el Big Bang ADR-002, el branding
de aplicación oficial es **PaverOS** (carpeta) pero la BD sigue `PaverBD` (ver
`[[feedback-paveros-vs-paverbd-constitutional]]`). El `VITE_RP_NAME` se usa para
WebAuthn (FIDO2) — si lo cambias, los credenciales registrados con `PaverBD` dejan
de funcionar (FIDO2 ata credenciales a RP_NAME).

**Acción pendiente Director**: NO cambiar `VITE_RP_NAME` sin re-registrar FIDO2
credentials. Mantener `PaverBD` por compatibilidad.

### 3. `VITE_DEV_LOGIN_ENABLED=true` en dev

El `.env.development` habilita dev-login. Coherente con que hoy el sistema está en
modo IMPLEMENTACION y solo el Director (006835F4-...) tiene L5+ activo. Cuando
`system_mode` pase a NORMAL, este flag debe ponerse a `false`.

### 4. Dockerfile expone 80 y 443, pero TLS está comentado

`nginx.conf` tiene la sección TLS comentada (líneas 5-23). Para prod hay que:
1. Generar certs y montar en `/etc/nginx/certs/`
2. Descomentar las directivas TLS
3. Activar redirect HTTP→HTTPS (líneas 4-9 nginx.conf)

## Archivos NO migrados (intencionalmente)

- `dist/` — build output regenerable
- `test-results/` — outputs de tests anteriores
- `node_modules/` — ya existe en PaverOS, regenerable

## Verificación post-migración

Pendiente cuando Director vuelva:
- [ ] `npm run build` desde `F:/PaverOS/frontend/` no rompe con los nuevos archivos
- [ ] `docker build .` funciona
- [ ] `RUN_FRONTEND.bat` arranca el dev server
- [ ] Decidir puerto definitivo backend (8000/8002/8012)

Ver también:
- `F:/PaverOS/docs/security/VULNERABILITY_ASSESSMENT_CRITICAL_6_FINDINGS.md`
- Memoria `[[project-paveros-vuln-6-findings]]`
