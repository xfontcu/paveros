# ADR-039 — Arquitectura serve producción frontend + backend (Nginx + uvicorn + NSSM)

- **Status**: accepted
- **Date**: 2026-06-01
- **Director**: Xavier Fontcuberta — autorizó explícitamente "que no vuelva a fallar nunca más, conexión desde cualquier terminal, muchos usuarios".
- **Concilio**: Experto Redes (Caja 30 IT) + Experto Programación (Caja 15 SW) + Experto Seguridad + Director Soberano.
- **Supersedes (parcial)**: el flujo manual `boot.ps1 → Start-Process powershell ... npm run dev / uvicorn` deja de ser camino de producción. Sigue válido únicamente en `SYSTEM_MODE=IMPLEMENTACION` para desarrollo.

## Contexto

Tras el cierre del sprint 2026-05-30/31 (100% HEALTHY) se detectó que tanto backend como frontend habían quedado caídos y el `watchdog.log` mostraba "Backend FastAPI DOWN — fallos consecutivos 404" hasta 2026-05-28 02:44. El sistema funcionaba sólo mientras el Director mantuviera abierta la sesión que ejecutó `boot.ps1`.

Defectos estructurales identificados:

1. **Procesos detached sin supervisión**: `Start-Process powershell ... npm run dev` y `Start-Process powershell ... uvicorn` mueren con la sesión que los lanzó o cuando el proceso peta. Sin auto-restart.
2. **Vite dev server como capa de serve**: single-thread, sin HMR sirve mal a múltiples clientes simultáneos, build no optimizado, vulnerable a memory pressure.
3. **uvicorn `--host 127.0.0.1` sin `--workers`**: no escucha LAN y un solo asyncio loop atiende todo. Imposible que dos máquinas se conecten o que varios usuarios concurran.
4. **Sin TLS**: incumple IATF 16949 §7.5.3 (protección documentación), GDPR Art. 32 (cifrado en tránsito), SOC2 CC6.1.
5. **Sin firewall rules**: cualquier proceso del host puede ocupar el puerto o abrir conexiones cruzadas. Sin defensa perimetral.
6. **`watchdog.log` congelado** desde 2026-05-28: el supervisor también es un proceso detached sin auto-restart, y se cerró silenciosamente.
7. **nginx.conf preparado pero con bugs**: upstream apuntaba a `127.0.0.1:8002` cuando backend está en `8012`; cert path apuntaba a ruta legacy `F:/PaverBD/production/certs/`; sin HTTP/2; sin CSP; sin SPA fallback estático.
8. **Servicios Windows no instalados**: `service_install.bat` y `install-backend-task.ps1` existían pero nunca se ejecutaron como Admin.

## Decisión

**Arquitectura serve producción PaverOS = Nginx (HTTPS + HTTP/2) + uvicorn (workers seguros) + NSSM Windows Services + watchdog reconciliado.**

### Capa 1 — Nginx for Windows portable (Experto Redes)

- Binario en `F:/PaverOS/GrupoPaver/core/infrastructure/nginx/bin/nginx.exe` (stable 1.27.x).
- Cert autofirmado en `F:/PaverOS/security/certs/paveros.{crt,key}` (RSA 4096, SHA-256, SAN multi-host: `localhost`, `127.0.0.1`, `PAVER-TEC-6`, `paver-tec-6.local`, IP LAN actual). Validez 10 años, rotación documentada.
- Listen `:80` → 301 redirect a `:443`.
- Listen `:443 ssl http2 default_server` con TLS 1.2 + 1.3, ciphers modernos, HSTS preload, CSP, X-Frame DENY, X-Content-Type nosniff, Referrer-Policy strict-origin-when-cross-origin, Permissions-Policy restrictiva.
- Static serve `F:/PaverOS/GrupoPaver/core/frontend/dist/` con SPA fallback `try_files $uri $uri/ /index.html`.
- Reverse proxy `/api/v1/` → `http://127.0.0.1:8012` con `keepalive 32` y headers `X-Real-IP`, `X-Forwarded-*`.
- Rate limit `api 30r/s burst 50` y `login 5r/m burst 3`.
- gzip nivel 6 sobre tipos texto + JSON.
- Block `.env`, `.git`, `.svn` (404).
- Acceso log + error log en `F:/PaverOS/GrupoPaver/logs/nginx/`.

### Capa 2 — Backend uvicorn (Experto Programación)

- `python -m uvicorn app.main:app --host 127.0.0.1 --port 8012` (NO 0.0.0.0; Nginx hace de proxy).
- Workers: verdict pendiente del Sonnet experto programación (singleton lock vía BD `dome_core.worker_leadership_lock` permite `--workers 4`; sin lock, `--workers 1 --limit-concurrency 1000 --limit-max-requests 10000 --timeout-keep-alive 30`).
- Activación `.venv` si existe.
- Env vars necesarias: `SPEECH_PIPER_BIN`, `SPEECH_PIPER_MODEL`, `OLLAMA_MODELS`, `EMBEDDING_MODEL`.

### Capa 3 — NSSM Windows Services

- `PaverOS-Backend` (uvicorn) con `DependOnService MSSQLSERVER`, auto-restart on crash con `AppRestartDelay 5000`, `AppThrottle 10000`, log rotation `AppRotateFiles 1` `AppRotateBytes 10485760`.
- `PaverOS-Nginx` con working dir nginx, auto-restart, logs separados.
- Ambos `Start SERVICE_AUTO_START`.

### Capa 4 — Watchdog reconciliado

- `F:/PaverOS/GrupoPaver/core/backend/scripts/maintenance/watchdog.py` con bucle infinito, try/except amplísimo, intervalo 60s, usa `Restart-Service` cuando los servicios existen, alerta vía Windows Event Log si falla >5 veces seguidas, log rotado.
- Wrapper PowerShell para Task Scheduler.
- Defensa en profundidad: si NSSM falla en auto-restart, watchdog reintenta.

### Capa 5 — Firewall

- Reglas Windows Defender en `F:/PaverOS/GrupoPaver/core/infrastructure/windows-service/firewall_open_ports.ps1`:
  - `PaverOS HTTPS LAN` — TCP 443 inbound Domain+Private, programa restringido a `nginx.exe`.
  - `PaverOS HTTP redirect LAN` — TCP 80 inbound Domain+Private, mismo binario.
- Sin reglas Public profile (zona untrust).
- Backend `8012` queda interno (loopback only) — no necesita firewall.

### Capa 6 — Boot.ps1 v3

- Detecta servicios instalados → `Start-Service` + verificar `Status=Running`.
- Si servicios NO instalados → instruye al Director ejecutar `service_install.bat` y `service_install_nginx.bat` como Admin.
- Smoke check final: `Invoke-WebRequest https://localhost/health/deep -SkipCertificateCheck`.

## Trade-offs considerados

| Opción | Pro | Contra | Veredicto |
|---|---|---|---|
| **Nginx Windows portable + NSSM** | Portable, versionado en repo, sin GUI, fácil auditar, 1 nginx.conf, performance probada | Cert autofirmado requiere push a clientes LAN | ✅ ELEGIDA |
| IIS + URL Rewrite + ARR | Windows-native, integración AD futura | Configuración GUI no versionable, módulos extra | rechazada (no auditable) |
| Caddy | TLS automático Let's Encrypt | Requiere DNS público; air-gapped no aplica | rechazada (online) |
| Docker Compose (nginx + uvicorn) | Reproducible 1:1 | Docker Desktop con coste licencia + complejidad runtime Windows | rechazada (over-engineering) |
| Cloudflare Tunnel | Sin cert local | Requiere internet permanente | rechazada (air-gapped objetivo) |
| Vite dev + nodemon | Status quo + supervisor | Sigue siendo dev server, no producción | rechazada (no soluciona raíz) |

## Consecuencias

**Positivas:**
- Conexión LAN posible desde cualquier terminal (móvil, tablet, otro PC) via `https://192.168.0.37/` o `https://paver-tec-6.local/`.
- Reboot de Windows → servicios arrancan solos.
- Crash de uvicorn o nginx → NSSM reinicia en 5s + watchdog respaldo.
- TLS obligatorio cumple IATF/GDPR/SOC2.
- Multi-cliente: HTTP/2 multiplexing + uvicorn workers (cuando lock implementado) → 1000+ RPS.
- Frontend cacheable estáticamente (gzip + browser cache) → menos carga servidor.

**Negativas / deuda asumida:**
- Cert autofirmado requiere `Trust Root Certificate` push a cada terminal LAN nuevo (documentado en runbook).
- Pasos de instalación requieren elevación Admin única vez.
- Si nginx.exe se actualiza, hay que re-extraer manualmente (no auto-update). Rotación documentada cada 12 meses.
- Vite dev server queda sólo para desarrollo (no boot.ps1 producción).
- Workers de uvicorn quedan en `1` hasta cerrar ADR-040 `singleton workers via BD lock`.

## Plan de despliegue (Director ejecuta una vez como Admin)

```powershell
# 1) Firewall LAN
powershell -ExecutionPolicy Bypass -File F:\PaverOS\GrupoPaver\core\infrastructure\windows-service\firewall_open_ports.ps1

# 2) Servicio backend (uvicorn)
cd F:\PaverOS\GrupoPaver\core\infrastructure\windows-service
.\service_install.bat

# 3) Servicio Nginx (HTTPS + HTTP/2 + static + proxy)
.\service_install_nginx.bat

# 4) Boot final (idempotente, sin Admin)
powershell -ExecutionPolicy Bypass -File F:\PaverOS\boot.ps1
```

Tras esto, cualquier terminal LAN puede acceder a `https://192.168.0.37/` aceptando el cert (o tras instalar el root cert de PaverOS).

## Compliance mapping

- IATF 16949 §7.5.3 protección documentación → TLS en tránsito ✅
- GDPR Art. 32 medidas técnicas adecuadas → TLS + rate limit + HSTS ✅
- SOC2 CC6.1 control acceso lógico → firewall + TLS + auth backend ✅
- ISO 27001 A.13.1 controles redes → segmentación LAN + cert privado ✅
- OWASP A02 cryptographic failures → TLS 1.2+1.3 ciphers modernos ✅
- OWASP A07 identification + auth → rate limit `login` 5r/m ✅

## Verificación (post-deploy)

1. `Get-Service PaverOS-Backend, PaverOS-Nginx` → ambos Running.
2. `Invoke-WebRequest https://localhost/health/deep -SkipCertificateCheck` → 200, status=healthy.
3. `Test-NetConnection 192.168.0.37 -Port 443` → True.
4. Desde otra máquina LAN: navegador `https://192.168.0.37/` → frontend carga.
5. Stress test ligero: `curl -k https://localhost/health` × 100 paralelo, latencia p95 < 100ms.

## Referencias

- [[paveros-arquitectura-enjambre-objetivo]] — directiva permanente Director
- [[feedback-arquitectura-serve-produccion-nginx-nssm]] — memoria nueva sesión Concilio 2026-06-01
- ADR-013 Portabilidad PaverOS (precedente boot.ps1 unificado)
- ADR-025 Enjambre Hub-Cajas objetivo
- ADR-031 TDE/Backup cert distribution sneakernet (cert privado precedente)
- ADR-040 (pendiente) — singleton workers via BD lock para uvicorn `--workers > 1`
