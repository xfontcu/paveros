# 🔬 INFORME FORENSE MITOCONDRIAL — PaverBD
**Fecha:** 2026-05-05 08:52 CEST | **Analista:** Opus 4.6 | **Modo:** Destructivo Molecular  
**Scope:** `F:\PaverBD\production\` (backend completo + esquema BD + configuración)

---

## 1. INVENTARIO DEL SISTEMA ANALIZADO

| Componente | Valor |
|------------|-------|
| Archivos de ruta API | 139 (.py) |
| Endpoints registrados | ~1.878+ (@router decorators) |
| Middlewares activos | 8 (audit, cache, error_handler, rate_limit, sanitize, security, session_context) |
| Pool de conexiones | Custom thread-safe (min=20, max=80, overflow=30) |
| Base de datos | SQL Server — `PaverBD` en `PAVER-TEC-6` |
| Autenticación | JWT (HS256) + bcrypt + cookies httpOnly |
| RLS | SESSION_CONTEXT via `sp_set_session_context` |
| Archivos raíz PaverBD | 611+ (documentación, scripts, logs) |
| Archivos raíz production | 262+ archivos, 28 subdirectorios |

---

## 2. HALLAZGOS CRÍTICOS (🔴 Severidad Máxima)

### C-01: `.env` configurado como DEVELOPMENT en servidor
**Archivo:** `F:\PaverBD\production\backend\.env`  
**Líneas:** 2-3

```
ENVIRONMENT=development
DEBUG=true
```

**Impacto directo:**
- El endpoint `/auth/dev-login` está **ACTIVO** — permite obtener JWT de nivel L5 (admin máximo) sin credenciales desde localhost
- La validación de longitud de `JWT_SECRET ≥ 64 chars` en producción está **DESACTIVADA**
- La obligatoriedad de `IOT_API_KEY` está **DESACTIVADA**
- El CSP (Content Security Policy) permite `unsafe-inline` y `unsafe-eval` en scripts
- El `sys.exit(1)` para secretos inseguros **NO SE EJECUTA**

**Referencia en código:** `config.py:162-163` — `if env == "production": sys.exit(1)` nunca se alcanza.

---

### C-02: JWT_SECRET predecible
**Archivo:** `F:\PaverBD\production\backend\.env`  
**Línea:** 12

```
JWT_SECRET=paver-secure-jwt-secret-test-2026-development-key-min-64-chars-please-use-strong-secret
```

| Propiedad | Valor | Riesgo |
|-----------|-------|--------|
| Longitud | 89 chars | Cumple mínimo técnico |
| Entropía | ~3.5 bits/char | BAJA — texto legible |
| Contiene "test" | Sí | Indicador de secreto no productivo |
| Contiene "development" | Sí | Indicador de secreto no productivo |

**Impacto:** Si un atacante obtiene acceso de lectura al filesystem (LFI, backup expuesto, disco compartido), puede **forjar JWTs válidos** para cualquier usuario incluyendo admins L5.

---

### C-03: 113+ consultas SQL con f-strings (inyección potencial)
**Scope:** `F:\PaverBD\production\backend\app\api\routes\` (139 archivos)

**Desglose por tipo de operación:**

| Patrón | Ocurrencias | Archivos afectados |
|--------|-------------|-------------------|
| `f"SELECT ...{var}..."` | 50+ | 30+ archivos |
| `f"UPDATE ...{var}..."` | 50+ | 35+ archivos |
| `f"INSERT ...{var}..."` | 12+ | 6 archivos |
| **TOTAL** | **113+** | — |

**Casos de riesgo REAL** (no solo RLS where-clause con params):

| Archivo | Línea | Código | Riesgo |
|---------|-------|--------|--------|
| `ai_health.py` | 306 | `f"SELECT TOP 1 * FROM [{safe_v}]"` | Tabla dinámica |
| `ai_sql_sandbox.py` | 448 | `f"SELECT TOP 100 * FROM {table} {where}"` | Tabla + WHERE dinámicos |
| `calculation_engines.py` | 264 | `f"SELECT TOP 20 * FROM {safe_object}"` | Objeto dinámico |
| `crud_generic.py` | 360 | `f"SELECT COUNT(*) FROM {config['table']} WHERE {where}"` | Tabla + WHERE genéricos |
| `crud_generic.py` | 405 | `f"SELECT * FROM {config['table']} WHERE {where}"` | Tabla + WHERE genéricos |
| `crud_generic.py` | 489 | `f"INSERT INTO {config['table']} ..."` | INSERT genérico |
| `crud_generic.py` | 549, 631 | `f"SELECT * FROM {config['table']} WHERE ..."` | 2 más en mismo archivo |
| `concilio_v27_new.py` | 1180 | `f"SELECT COUNT(*) FROM {table} t WHERE {rls_sql}"` | Tabla dinámica en concilio |
| `concilio_v27_new.py` | 1194 | `f"SELECT COUNT(*) FROM {table}"` | Tabla sin WHERE |
| `master_data.py` | 437, 451, 466 | `f"INSERT INTO {fqn} ..."` | FQN dinámico (3 ocurrencias) |

**Nota:** La mayoría de las f-strings usan variables `rls_sql` que provienen de `rls_company_filter()` con parámetros `?`. Estas son **seguras** — el riesgo real está en los nombres de tabla/objeto dinámicos listados arriba.

---

### C-04: 8 bare `except:` sin tipo de excepción
**Ubicaciones exactas:**

| # | Archivo | Línea | Contexto |
|---|---------|-------|----------|
| 1 | `services/file_naming_service.py` | 98 | Conversión UUID de company_id |
| 2 | `api/routes/documents.py` | 716 | Limpieza de directorio temporal (rmdir) |
| 3 | `api/routes/rrhh_biometric.py` | 243 | Decodificación base64 biométrica (fingerprint verify) |
| 4 | `api/routes/rrhh_biometric.py` | 335 | Decodificación base64 facial (facial enroll) |
| 5 | `api/routes/rrhh_biometric.py` | 436 | Decodificación base64 facial (facial verify) |
| 6 | `api/error_handling_standard.py` | 220 | Ejemplo de anti-patrón (marcado como ❌) |
| 7 | `api/error_handling_standard.py` | 315 | Función interna de logging |
| 8 | `api/error_handling_standard.py` | 322 | Función interna de logging |

**Impacto:** `except:` captura `SystemExit`, `KeyboardInterrupt`, `GeneratorExit` y errores de corrupción de memoria. En el caso de biometría (3 ocurrencias), un error de sistema durante la decodificación podría ser silenciado, permitiendo que el flujo continúe con datos corruptos.

---

## 3. HALLAZGOS ALTOS (🟠 Severidad Alta)

### A-01: 106+ archivos con `except Exception` genérico
**Scope:** `F:\PaverBD\production\backend\app\` (todo el backend)

**Archivos más críticos:**

| Archivo | Contexto | Riesgo |
|---------|----------|--------|
| `database.py` | Pool de conexiones — `_is_connection_healthy`, `checkin`, `_dispose_connection` | Errores de BD silenciados |
| `middleware/audit.py` | Toda la auditoría envuelta en try/except | Fallos de audit trail ocultos |
| `middleware/session_context.py` | Resolución de SESSION_CONTEXT | RLS puede no aplicarse silenciosamente |
| `security/rls_decorator.py` | Decorador RLS | Filtro de seguridad puede fallar sin aviso |

---

### A-02: API Keys de test en producción
**Archivo:** `F:\PaverBD\production\backend\.env` (líneas 15-19)

| Key | Valor | Uso |
|-----|-------|-----|
| `VISI_BRIDGE_API_KEY` | `test-visi-bridge-key-mig098-development` | Acceso al bridge VISI CAD/CAM |
| `PROMETHEUS_API_KEY` | `test-prometheus-key-metrics-development` | Lectura de métricas del sistema |
| `IOT_API_KEY` | `test-iot-key-development` | Envío de datos IoT a la BD |

**Impacto:** Cualquiera que conozca o adivine estas keys puede acceder a sistemas internos.

---

### A-03: HTTPS deshabilitado
**Archivo:** `config.py:140`  
```python
HTTPS_ENABLED: bool = False
```
**Archivo:** `F:\PaverBD\production\certs\` — directorio vacío (sin certificados)

**Impacto:** Cookies JWT (`access_token`, `refresh_token`) transmitidas en cleartext. En red industrial, permite captura de sesiones via sniffing.

---

### A-04: Cookies JWT con `Secure=False`
**Archivo:** `auth.py:361`  
```python
secure=settings.HTTPS_ENABLED,  # → False
```

Afecta a 4 puntos de emisión de cookies:
- Login normal (línea 361)
- Dev-login (línea 570)
- Refresh token login (línea 383)
- Refresh token dev-login (línea 591)

---

### A-05: Pool de conexiones — errores silenciados sin logging
**Archivo:** `database.py`

| Método | Línea | Problema |
|--------|-------|----------|
| `_is_connection_healthy()` | 158-159 | `except Exception: return False` — sin `logger.warning()` |
| `_dispose_connection()` | 248-249 | `except Exception: pass` — sin logging |
| `checkin()` | 230-232 | Error de rollback silenciado |
| `connection()` context manager | 318-319 | Variable de excepción reutilizada (`except Exception as e` en líneas 315 y 318) |

---

## 4. HALLAZGOS MEDIOS (🟡 Severidad Media)

### M-01: Desorden documental — 611+ archivos en raíz PaverBD

| Categoría | Cantidad estimada |
|-----------|-------------------|
| Documentos `.md` | ~300+ |
| Scripts `.sql` | ~150+ |
| Scripts `.ps1` | ~30+ |
| Logs/resultados `.txt` | ~80+ |
| Backups duplicados | 5+ directorios |
| Versiones de FASE_7 solapadas | 7+ variantes del mismo load test |

---

### M-02: CORS con IPs internas hardcodeadas
**Archivo:** `config.py:64-88`

```python
"http://192.168.0.62:3000",
"http://192.168.0.62:3001",
"http://192.168.0.62:5173",
"http://192.168.0.62:8002",
"http://PAVER-TEC-6:3000",
"http://PAVER-TEC-6:3001",
"http://PAVER-TEC-6:5173",
"http://PAVER-TEC-6:8002",
```

14 orígenes configurados incluyendo IPs internas y hostnames. Cualquier dispositivo en la LAN puede hacer requests cross-origin.

---

### M-03: WAF solo inspecciona query params (GET), no body (POST)
**Archivo:** `middleware/security.py:38-47`

```python
query_str = str(request.query_params).upper()
# Solo filtra query_params, NO el body JSON de POST/PUT/DELETE
```

---

### M-04: Rate limiter in-memory (no persistente)
**Archivo:** `middleware/rate_limit.py:44`

```python
_rate_counters: dict[tuple[str, str], list[float]] = defaultdict(list)
```

Se resetea al reiniciar el proceso. Un atacante puede forzar restart para evadir bloqueos.

---

### M-05: SESSION_CONTEXT fallback silencioso a nivel 1
**Archivo:** `middleware/session_context.py:125`

```python
return 1  # Nivel minimo por defecto
```

Si la BD falla al resolver security_level, el usuario recibe nivel mínimo. Correcto como "fail-closed" pero puede causar pérdida de funcionalidad sin aviso al usuario.

---

## 5. DEFENSAS SÓLIDAS VALIDADAS (🟢)

| ID | Defensa | Estado | Detalle |
|----|---------|--------|---------|
| S-01 | Autenticación | ✅ Robusta | bcrypt sin plaintext fallback, JWT con claims completos, refresh token rotation |
| S-02 | dev-login blindado | ✅ Correcto* | Kill switch, bloqueo en production*, solo localhost, requiere L5 (*cuando ENVIRONMENT=production) |
| S-03 | Security Headers | ✅ Completos | CSP, HSTS, X-Frame-Options DENY, COOP, CORP, Cache-Control no-store |
| S-04 | Session Context + RLS | ✅ Funcional | `sp_set_session_context` parametrizado, limpieza en `finally` |
| S-05 | Pool de conexiones | ✅ Robusto | Thread-safe, health check, reciclaje 3600s, QUOTED_IDENTIFIER ON |
| S-06 | Audit Middleware | ✅ Funcional | Captura POST/PUT/DELETE, UUID de URL, IP cliente, fallos = CRITICAL |
| S-07 | Brute force protection | ✅ Activo | 5 intentos / 15 min, fail-closed si BD falla |
| S-08 | Password policy | ✅ Estricta | 12 chars + complejidad + zxcvbn (si disponible) |
| S-09 | Rate limiting por ruta | ✅ Granular | AI=10/min, SQL sandbox=5/min, login=5/min, uploads=20/min |
| S-10 | Input sanitization middleware | ✅ Presente | Header size limit (32KB), SQL keyword WAF en query params |

---

## 6. SCORING MITOCONDRIAL

```
╔══════════════════════════════════════════════════════════╗
║  CAPA                │ PUNTUACIÓN │ ESTADO               ║
╠══════════════════════════════════════════════════════════╣
║  Autenticación       │   8.5/10   │ 🟢 Robusta           ║
║  Autorización (RLS)  │   7.5/10   │ 🟢 Funcional         ║
║  SQL Injection       │   4.0/10   │ 🔴 113+ f-strings    ║
║  Config Producción   │   2.0/10   │ 🔴 Env=development   ║
║  Gestión Errores     │   5.0/10   │ 🟠 106+ catch-all    ║
║  Capas Middleware    │   8.0/10   │ 🟢 Completas         ║
║  Pool Conexiones     │   8.5/10   │ 🟢 Thread-safe       ║
║  Documentación       │   3.0/10   │ 🟠 611+ archivos     ║
║  Crypto/Secretos     │   3.5/10   │ 🔴 Keys de test      ║
║  Transporte (TLS)    │   2.0/10   │ 🔴 HTTPS disabled    ║
╠══════════════════════════════════════════════════════════╣
║  GLOBAL              │   5.2/10   │ 🟠 NO PRODUCTION     ║
╚══════════════════════════════════════════════════════════╝
```

---

## 7. PLAN DE REMEDIACIÓN SUGERIDO (SIN EJECUTAR)

### Prioridad 1 — Bloqueadores Inmediatos (~30 min)
1. Cambiar `.env`: `ENVIRONMENT=production`, `DEBUG=false`
2. Generar `JWT_SECRET` criptográfico: `python -c "import secrets; print(secrets.token_urlsafe(96))"`
3. Regenerar API keys con `secrets.token_hex(32)`
4. Generar certificados TLS y activar `HTTPS_ENABLED=true`

### Prioridad 2 — Críticos de Código (~13h)
5. Auditar y parametrizar las 10 f-strings SQL con tabla/objeto dinámico (8h)
6. Reemplazar 8 bare `except:` por excepciones específicas (30 min)
7. Revisar 106 `except Exception` en rutas críticas de seguridad (4h)
8. Añadir logging a errores silenciados en pool de conexiones (30 min)

### Prioridad 3 — Mejoras Estructurales (~7h)
9. Organizar 611 archivos de documentación en carpetas temáticas (2h)
10. Extender WAF para inspeccionar body JSON (2h)
11. Migrar rate limiting a almacenamiento persistente (Redis) (3h)

---

## 8. VEREDICTO FINAL

```
╔══════════════════════════════════════════════════════════════════╗
║                                                                  ║
║    VEREDICTO: ❌ NO APTO PARA PRODUCCIÓN (estado actual)         ║
║                                                                  ║
║    CAUSA PRINCIPAL:                                              ║
║    .env con ENVIRONMENT=development desactiva todas las          ║
║    protecciones de producción que el código SÍ implementa.       ║
║                                                                  ║
║    POTENCIAL: ✅ ALTO                                            ║
║    La arquitectura de seguridad (JWT + RLS + Middleware +         ║
║    Session Context + Audit Trail) es sólida.                     ║
║    El problema es que está APAGADA por la configuración.         ║
║                                                                  ║
║    ESFUERZO PARA PRODUCCIÓN SEGURA:                              ║
║    • Configuración (.env): 30 minutos                            ║
║    • Auditoría SQL f-strings: 8 horas                            ║
║    • Cleanup excepciones: 4.5 horas                              ║
║    • TOTAL: ~13 horas de trabajo técnico                         ║
║                                                                  ║
╚══════════════════════════════════════════════════════════════════╝
```

---

**Firmado:** Opus 4.6 — Análisis Forense Mitocondrial (Solo Lectura)  
**Timestamp:** 2026-05-05T08:52:04+02:00  
**Ningún archivo del sistema fue modificado durante este análisis.**
