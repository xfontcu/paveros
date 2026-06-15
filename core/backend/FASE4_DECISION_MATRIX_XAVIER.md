# FASE 4: Matriz de Decisiones para Director (Xavier)
## Qué Hacer Cuando Cada Pilar Falla — Decisiones Inmediatas

---

## ESTRUCTURA DE LA MATRIZ

Para cada pilar IATF, este documento muestra:
1. **¿Qué significa que falle?** (explicación en español)
2. **¿Cuál es la acción?** (comando/decisión inmediata)
3. **¿Cuánto tiempo?** (estimación)
4. **¿Escalate a quién?** (si necesario)

---

## 1. PILAR: DATA INTEGRITY (Integridad de Datos)

### Síntoma 1A: M-2395 no está visible (`m2395_visible=false`)

```
¿QUÉ SIGNIFICA?
  M-2395 es el die REAL de Pàver que debe estar siempre visible.
  Si is_active=0 (soft-deleted), el REAL mode muestra 1 die (solo M-2041).
  Auditor: "¿dónde están los 2 dies certificados?"

¿QUIÉN ESCALATED?
  Criticidad: 🔴 CRÍTICO
  Decisión inmediata requerida.

OPCIONES:
  (A) Restaurar M-2395 is_active=1
      SQL: UPDATE engineering.dies SET is_active=1 WHERE die_number='M-2395'
      Tiempo: < 1 min
      Riesgo: NINGUNO (M-2395 ya existe, solo reactiva)
      Acción: Ejecutar en SSMS ahora

  (B) Usar backup PRE-V703 (si B corrompido)
      Pasos:
        1. RESTORE DATABASE PaverBD FROM DISK='F:\Backups\PRE-V703.bak' WITH REPLACE
        2. Esperar 5 min
        3. Verificar: SELECT COUNT(*) FROM engineering.dies WHERE die_number='M-2395' AND is_active=1
      Tiempo: ~5 min
      Riesgo: Pierde cambios post-backup (últimas horas)
      Acción: Usar solo si opción A no limpia

DECISIÓN RECOMENDADA: Opción A (ejecutar en <1 min)
```

### Síntoma 1B: role_permissions count ≠ 6 (`role_permissions_count=5` o `=7`)

```
¿QUÉ SIGNIFICA?
  ROL24 "Administrador Sistema" (Xavier) debe tener exactamente 6 permisos:
    1. engineering.read
    2. engineering.write
    3. engineering.approve
    4. engineering.visi_import
    5. [x2 permisos especiales]
  
  Si count ≠ 6:
    - count=0: Xavier sin permisos → CRÍTICO (no puede actuar)
    - count<6: Xavier sin algunos permisos (p.ej., approve) → ALTO
    - count>6: Permisos duplicados o mal asignados → MEDIO

¿QUIÉN ESCALATED?
  Criticidad: 🟠 ALTO
  Decisión inmediata si count=0, puedes esperar si count<6

OPCIONES:
  (A) Verificar en BD qué permisos faltan
      SQL: SELECT * FROM dome_iam.role_permissions WHERE role_id='ROL24_UUID'
      Decisión: ¿Cuáles deben estar?

  (B) Restaurar rol defaults (creado en migration)
      SQL: Ejecutar migration V660+ que crea ROL24 defaults
      Tiempo: 10 min
      Riesgo: Puede overwrite permisos custom
      Acción: Contactar Claude Code si necesario

DECISIÓN RECOMENDADA:
  Si count=0: Opción B (restaurar defaults)
  Si count<6: Opción A (verificar qué falta) → Claude Code suma 1-2 permisos faltantes
  Si count>6: Opción A (identificar duplicados) → Claude Code elimina duplicate
```

### Síntoma 1C: orphaned_components > 0

```
¿QUÉ SIGNIFICA?
  Existen die_components que referencian dies inactivos/borrados.
  Ejemplo: M-2395 tiene 33 componentes, pero 5 apuntan a dies no-existent.
  
  Significado: Integridad referencial comprometida.
  IATF requiere: 0 huérfanos para certificación.

¿QUIÉN ESCALATED?
  Criticidad: 🟡 MEDIUM
  Acción: Fijar en 24h antes de auditoría

OPCIONES:
  (A) Listar orphans
      SQL: SELECT * FROM engineering.die_components dc
           WHERE NOT EXISTS (SELECT 1 FROM engineering.dies d 
                           WHERE d.id=dc.die_id AND d.is_active=1)
      Decisión: ¿Qué hacer con cada uno?
        - Si padre no debe existir: DELETE die_component
        - Si padre debe reactivarse: UPDATE dies SET is_active=1

  (B) Bulk delete orphans (si irrecuperables)
      SQL: DELETE FROM engineering.die_components
           WHERE NOT EXISTS (...)
      Tiempo: < 1 min
      Riesgo: Si los orphans son valiosos, pérdida de datos
      Acción: BACKUP primero (F:\Backups\PRE-ORPHAN-CLEAN.bak)

DECISIÓN RECOMENDADA:
  1. Opción A — listar orphans
  2. Contactar a Pàver (departamento responsable) — ¿mantener o borrar?
  3. Aplicar A o B según decisión
  4. Documentar decisión para auditor
```

### Síntoma 1D: audit_ledger_last_entry_mins > 120

```
¿QUÉ SIGNIFICA?
  Ninguna acción ha sido registrada en audit_ledger en >2 horas.
  
  Posibilidades:
    a) Sistema está idle (normal, nada que auditar)
    b) audit_ledger inserts fallando silenciosamente
    c) event_worker_loop detenido

¿QUIÉN ESCALATED?
  Criticidad: 🟡 MEDIUM (si sistema debe estar activo)

OPCIONES:
  (A) Crear entry manual de prueba
      SQL: EXEC sp_audit_action 'TEST_HEARTBEAT', 'dbo.test', ...
      Esperar 5s, verificar que aparece en audit_ledger
      
      Si aparece: Sistema OK (fue solo idle)
      Si NO aparece: event_worker_loop o trigger fallado → ir a Opción B

  (B) Verificar event_worker_loop
      Log: tail -100 paverbd.log | grep "event_worker"
      ¿Hay errores?
        - SÍ: Revisar error, restart worker, retry
        - NO: event_worker corriendo, pero audit_ledger insert issue

  (C) Restart backend (última opción)
      PowerShell: Detener backend (Ctrl+C) → esperar 60s → restart
      Tiempo: 2 min downtime

DECISIÓN RECOMENDADA:
  1. Opción A (crear entry test)
  2. Si falla: Opción B (revisar logs)
  3. Si sigue fallando: Opción C (restart backend)
```

---

## 2. PILAR: AUTHENTICATION 3-LAYER

### Síntoma 2A: JWT validation failing (`jwt_validation_ok=false`)

```
¿QUÉ SIGNIFICA?
  Clientes no pueden autenticarse.
  - dev-login falla
  - /auth/me retorna 401
  - Todos los requests protegidos retornan 401

Ejemplos de fallos:
  a) JWT secret cambiado o perdido
  b) Token expirado (pero debería regenerarse)
  c) Signature verification falló (compromised key)

¿QUIÉN ESCALATED?
  Criticidad: 🔴 CRÍTICO
  Acción inmediata: Sistema inutilizable sin auth

OPCIONES:
  (A) Verificar JWT secret en .env
      File: F:\PaverOS\GrupoPaver\core\backend\.env
      Buscar: JWT_SECRET=xxxxx
      ¿Existe? ¿Tiene contenido?
      
      Si vacío: Regenerar secret
        1. Generar nuevo: openssl rand -hex 32 (o usar generator en Python)
        2. Actualizar .env: JWT_SECRET=<nuevo>
        3. Restart backend
        4. Todos los clientes requieren nuevo dev-login
      
      Tiempo: 5 min
      Riesgo: Todos los JWT existentes inválidos (debe relogin todos)

  (B) Rotar JWT keys (if compromised suspected)
      Acción:
        1. Generar nuevo secret (ver A)
        2. Ejecutar migration para invalidar tokens antiguos
        3. Audit log: "JWT secret rotated" + timestamp
      
      Tiempo: 10 min + comunicación usuarios
      Riesgo: ALTO (todos los clientes afectados)
      Acción: Coordinar con Fable 5 para comunicación

DECISIÓN RECOMENDADA:
  1. Opción A (verificar + regenerar si vacío)
  2. Si aún falla: Contactar security team (posible breach)
  3. Opción B solo si suspected compromise
```

### Síntoma 2B: SESSION_CONTEXT not set (`session_context_ok=false`)

```
¿QUÉ SIGNIFICA?
  Middleware SessionContextMiddleware falla al establecer SESSION_CONTEXT en BD.
  
  Resultado: RLS funciona silenciosamente (retorna 0 filas sin error).
  Cliente hace GET /api/v1/dies → retorna [] (lista vacía, no error).
  Usuario ve cero dies (aunque debería ver 33).
  
  CRÍTICO: Sin error aparente, pero datos inaccesibles.

¿QUIÉN ESCALATED?
  Criticidad: 🔴 CRÍTICO
  Síntoma silencioso + destructivo

OPCIONES:
  (A) Verificar sp_set_session_context stored procedure
      SQL: SELECT * FROM sys.procedures WHERE name='sp_set_session_context'
      
      Si NO existe: 
        → Migration faltante (V703 menciona creación)
        → Crear: ejecutar migration script
        → Tiempo: 2 min
      
      Si existe pero falla:
        → Revisar error en log
        → Típicamente: invalid parameter names o tipo mismatch
        → Contactar Claude Code para diagnóstico

  (B) Aumentar logging en SessionContextMiddleware
      File: app/middleware/session_context.py
      Agregar: logger.info(f"Setting context: user_id={...}, company_id={...}")
      Restart backend
      Esperado: Ver logs "Setting context..." por cada request
      
      Si NO ve logs: Middleware no se ejecutando (¿middleware order?)
      Si VE logs pero "empty": sp_set_session_context fallando silenciosamente

  (C) Test manual en SSMS
      SQL: EXEC sp_set_session_context @key=N'user_id', @value=N'xfontcuberta'
           EXEC sp_set_session_context @key=N'company_id', @value=N'1960bf0d-541e-f111-bd92-3ce9f7c1abeb'
           SELECT SESSION_CONTEXT(N'user_id'), SESSION_CONTEXT(N'company_id')
      
      ¿Retorna valores? SÍ = SP OK, problema en Python
                      NO = SP inválido, necesita migración

DECISIÓN RECOMENDADA:
  1. Opción A (verificar sp_set_session_context)
  2. Opción C (test manual en SSMS)
  3. Si falla: ejecutar migration V703 (crear SP)
  4. Si aún falla: Opción B (aumentar logging + contactar Claude Code)
```

---

## 3. PILAR: MULTI-TENANT ISOLATION (RLS)

### Síntoma 3A: RLS function not found (`rls_function_active=false`)

```
¿QUÉ SIGNIFICA?
  fn_rls_filter_by_company_guid no existe en BD.
  
  Resultado: CRÍTICO
  - RLS no se aplica
  - Pàver ve dies de Relem
  - Multi-tenancy = 0 (data bleed garantizado)

¿QUIÉN ESCALATED?
  Criticidad: 🔴 CRÍTICO (auditoría NULA)

OPCIONES:
  (A) Crear función RLS desde scratch
      SQL: Copiar de F:\PaverOS\GrupoPaver\PaverBD\schema\functions\fn_rls_filter_by_company_guid.sql
      
      Pasos:
        1. Verificar archivo existe (si no, Claude Code recupera from git)
        2. Ejecutar SQL en SSMS
        3. Verificar: SELECT * FROM sys.objects WHERE name LIKE '%rls_filter%'
      
      Tiempo: 5 min
      Riesgo: BAJO (solo CREATE FUNCTION)

  (B) Restaurar desde backup
      Último backup con RLS: PRE-V703.bak
      
      RESTORE DATABASE PaverBD FROM DISK='F:\Backups\PRE-V703.bak' WITH REPLACE
      Esperar 5 min
      
      Tiempo: ~5 min + pérdida datos recientes
      Riesgo: Pierde cambios post-backup

DECISIÓN RECOMENDADA:
  Opción A (crear función, rápida y reversible)
  Si falla (error de sintaxis): Contactar Claude Code

### Síntoma 3B: column_drift_endpoints > 50

```
¿QUÉ SIGNIFICA?
  >50 endpoints retornan HTTP 500.
  
  Causa: Pydantic schema Python ≠ actual BD columns.
  Ejemplo: BE espera column "component_name", BD cambió a "name".
  
  Resultado: 210 endpoints broken (del análisis mitocondrial).

¿QUIÉN ESCALATED?
  Criticidad: 🟠 ALTO (MVP puede no ser usable)

OPCIONES:
  (A) Ejecutar diagnose-column-drift.py script
      PowerShell: python F:\PaverOS\GrupoPaver\core\backend\scripts\diagnose-column-drift.py
      
      Salida: CSV con endpoint→table→missing_column
      Tiempo: 5-10 min scan
      
      Decisión: Por cada endpoint:
        - ¿La BD es correcta? Update Pydantic schema (Python fix)
        - ¿Python schema correcto? Migrate BD (SQL migration)

  (B) Batch fix (si schema Python es verdad)
      Decisión: Apply V XXX migration para sincronizar BD a schema Python
      
      Steps:
        1. Crear V XXX migration script (Claude Code)
        2. Backup PRE-V-XXX.bak
        3. Ejecutar migration en SSMS
        4. Test endpoint (GET /api/v1/dies → 200?)
      
      Tiempo: 30 min - 2h (depends on migration complexity)

DECISIÓN RECOMENDADA:
  1. Opción A (diagnose script → CSV)
  2. Triage: cuál es truth (BD or Python)?
  3. Contactar Claude Code → apply fix batch
  4. Escalate si>100 endpoints (posible revert necesario)
```

---

## 4. PILAR: AUDIT TRACEABILITY

### Síntoma 4A: Hash chain broken (`hash_chain_intact=false`)

```
¿QUÉ SIGNIFICA?
  audit_ledger[n].integrity_hash ≠ SHA256(audit_ledger[n-1].integrity_hash + action + timestamp)
  
  = Cadena de custodia ROTA
  = Alguien modificó una entrada sin actualizar hashes siguientes
  = Certificación NULA (evidencia comprometida)

¿QUIÉN ESCALATED?
  Criticidad: 🔴 CRÍTICO (ALERT SEGURIDAD INMEDIATAMENTE)

ACCIÓN INMEDIATA (NO OPCIONES):
  1. FREEZE: audit_ledger en modo READ-ONLY
     SQL: ALTER TABLE audit_ledger SET (LOCK_ESCALATION=TABLE)
     
  2. SNAPSHOT para forensics
     Backup: F:\Backups\POST-HASH-BREAK.bak
     
  3. ESCALATE A SEGURIDAD
     Email: security@paver.es
     Subject: "🔴 AUDIT LEDGER HASH BREAK DETECTED"
     Body: 
       - Entry indices where break detected
       - Hash values que no coinciden
       - Timestamp de detección
       - Usuario probablemente responsable (perform_by field)
  
  4. Contactar AUDITOR (si ya en proceso de certificación)
     Explicar: "Detectamos cambio no-autorizado en auditoría. Investigando."
  
  5. Restore PRE-BREAK si disponible
     SQL: RESTORE audit_ledger desde PRE-V703.bak
     
     Decisión: ¿Qué hacer con cambios en BD post-break?
     Opciones:
       a) Aceptar pérdida (rollback completo pre-break)
       b) Investigar quién/cuándo y aplicar compensating transactions

NO HAY "OPCIÓN B" — esto es INCIDENT RESPONSE
```

### Síntoma 4B: audit_latency p99 > 5s

```
¿QUÉ SIGNIFICA?
  p99 (percentil 99) de latencia entre action + audit_ledger entry > 5 segundos.
  
  Resultado: Auditoría lenta (aceptable máximo 1s, tolerance 5s).
  Posibles causas:
    a) audit_ledger index fragmented (>50% = malo)
    b) event_worker_loop laggy
    c) BD connection pool exhausted
    d) Concurrent audit load demasiada

¿QUIÉN ESCALATED?
  Criticidad: 🟡 MEDIUM (system degrading, pero aún funcional)

OPCIONES:
  (A) Ejecutar REBUILD audit_ledger
      SQL: ALTER INDEX idx_audit_ledger_company_performed_at ON audit_ledger REBUILD
      
      Tiempo: 2-3 horas (BD 7.8GB)
      Impacto: audit_ledger read-only durante rebuild
      
      Decisión: ¿Puedo hacer downtime ahora?
        SÍ: Ejecutar ahora (off-hours si posible)
        NO: Schedule para noche (cron job)

  (B) Verificar event_worker_loop health
      Log: tail -100 paverbd.log | grep "event_worker"
      
      ¿Errors? 
        SÍ: Fix error + restart worker
        NO: Worker OK, problema en BD (ir a Opción A)

  (C) Monitor pool connections
      SQL: SELECT COUNT(*) FROM sys.dm_exec_connections
      
      Esperado: <50 (BD.pool_size configurado)
      Si >70: Pool exhausted, audit_ledger compite por conexión
      
      Acción: Aumentar pool size en backend .env
        SQLALCHEMY_POOL_SIZE=100 (aumentar de 50 a 100)
        Restart backend

DECISIÓN RECOMENDADA:
  1. Opción B (verificar worker)
  2. Si OK: Opción A (REBUILD, schedule para noche)
  3. Si pool exhausted: Opción C (aumentar size) + A
```

---

## 5. PILAR: RECOVERABILITY

### Síntoma 5A: Backup PRE-V703 not restorable

```
¿QUÉ SIGNIFICA?
  Archivo backup existe pero:
    a) Corrupted (no puede restore)
    b) Permissions issue (no lectura)
    c) Storage falta espacio para restore

Resultado: No rollback path → CRÍTICO

¿QUIÉN ESCALATED?
  Criticidad: 🔴 CRÍTICO (sin rollback)

OPCIONES:
  (A) Verificar integridad backup
      PowerShell: certutil -hashfile "F:\Backups\PRE-V703.bak" SHA256
      Comparar con checksum guardado (si existe)
      
      Si hash NO coincide: Backup corrupted, usar otro
      Si hash SÍ coincide: Backup OK

  (B) Test restore en BD de prueba
      SQL: RESTORE FILELISTONLY FROM DISK='F:\Backups\PRE-V703.bak'
      
      Si error: Backup inválido
      Si OK: Backup válido, restore en BD-test para verificar
      
      Tiempo: 10 min

  (C) Crear nuevo backup ahora
      SQL: BACKUP DATABASE PaverBD 
           TO DISK='F:\Backups\EMERGENCY-$(date).bak'
      
      Tiempo: 5-10 min
      Acción: Usar este como nuevo "rollback point"

DECISIÓN RECOMENDADA:
  1. Opción A (verificar integridad) + B (test restore)
  2. Si fallante: Opción C (crear backup nuevo)
  3. Si perdida crítica: Contactar DBA backup specialist
```

### Síntoma 5B: Pool watchdog not recovering (`pool_watchdog_active=false`)

```
¿QUÉ SIGNIFICA?
  Connection pool agotado (0 disponibles).
  Watchdog debería auto-recover en 30s, pero no.
  
  Resultado: Backend lento/frozen, no nuevos requests pueden procesarse.

¿QUIÉN ESCALATED?
  Criticidad: 🟠 ALTO (partial outage)

OPCIONES:
  (A) Verificar pool_watchdog_loop en logs
      Log: tail -100 paverbd.log | grep "pool_watchdog"
      
      ¿Hay errors?
        SÍ: Fix error, restart worker
        NO: pool_watchdog corriendo, pero no limpiando conexiones stale

  (B) Forzar cleanup de conexiones stale
      SQL: KILL connections a PaverBD que están idle > 5 min
           sys.dm_exec_sessions → KILL session_id
      
      Tiempo: < 1 min
      Riesgo: Puede interrumpir requests en progreso

  (C) Restart backend
      PowerShell: Stop-Process python
      Esperar 60s (graceful shutdown + drain)
      Restart: python app/main.py
      
      Tiempo: 2 min downtime
      Riesgo: Bajo (graceful shutdown preserva state)

DECISIÓN RECOMENDADA:
  1. Opción A (verificar logs)
  2. Si worker OK: Opción B (kill stale connections)
  3. Si aún problem: Opción C (restart backend)
```

---

## 6. MATRIZ DE SEVERIDAD & ESCALATION

| Pilar | Síntoma | Severidad | Acción | Tiempo | Escalate |
|-------|---------|-----------|--------|--------|----------|
| Data Integrity | M-2395 not visible | 🔴 CRITICAL | UPDATE is_active=1 | <1 min | NO (self-service) |
| Data Integrity | role_permissions ≠ 6 | 🟠 HIGH | Verify + add perms | 10 min | Claude Code si <6 |
| Data Integrity | orphaned components | 🟡 MEDIUM | DELETE orphans | 30 min | Departamento responsible |
| Data Integrity | audit_ledger lag > 2h | 🟡 MEDIUM | Test heartbeat | 10 min | Claude Code si no fix |
| Auth 3-Layer | JWT validation fails | 🔴 CRITICAL | Verify JWT_SECRET | 5 min | Security si rotated |
| Auth 3-Layer | SESSION_CONTEXT not set | 🔴 CRITICAL | Create sp_set_session_context | 5 min | Claude Code |
| RLS | fn_rls_filter missing | 🔴 CRITICAL | CREATE FUNCTION | 5 min | Claude Code if fails |
| RLS | column-drift > 50 | 🟠 HIGH | Run diagnose script | 30 min | Claude Code for batch fix |
| Audit | Hash chain broken | 🔴 CRITICAL | FREEZE + INCIDENT | NOW | Security + Auditor |
| Audit | latency p99 > 5s | 🟡 MEDIUM | REBUILD audit_ledger | 2-3h | No (schedule nightly) |
| Recovery | Backup not restorable | 🔴 CRITICAL | Test + create new | 30 min | DBA if not recoverable |
| Recovery | Pool watchdog fails | 🟠 HIGH | Kill stale connections | 10 min | Claude Code if persist |

---

## 7. QUICK REFERENCE: DECISION TREE

```
GET /api/health/iatf-status

↓ status?

🟢 HEALTHY
  → No action. Continue monitoring.
  → Review recommendations[] (should be empty).
  → Next check: 24h

🟡 DEGRADED
  → Read recommendations[] field.
  → Execute suggested action (REBUILD, diagnostic script, etc.).
  → Wait 60s, recheck status.
  → If still degraded: Escalate to Claude Code.

🔴 UNHEALTHY
  → STOP ALL OPERATIONS.
  → Read error field.
  → Find matching Symptom in this document.
  → Execute immediate action.
  → If not clear: CALL XAVIER + SECURITY.

┌─────────────────────────────────────┐
│ ESCALATION PATHS:                   │
├─────────────────────────────────────┤
│ 🟡 DEGRADED                         │
│   → Wait 60s (auto-recover attempt) │
│   → Escalate if not fixed in 1h     │
│                                     │
│ 🔴 UNHEALTHY                        │
│   → Immediate action (< 5 min)      │
│   → If not clear → CALL XAVIER      │
│                                     │
│ Security incident:                  │
│   → Hash chain broken               │
│   → Data bleed detected             │
│   → RLS bypass                      │
│   → CALL SECURITY + AUDITOR NOW     │
└─────────────────────────────────────┘
```

---

## 8. CONTACT DIRECTORY

| Scenario | Contact | Channel | Urgency |
|----------|---------|---------|---------|
| General monitoring | Claude Code | Slack #backend | Async |
| Column-drift / Diagnosis | Claude Code | Slack #backend | 1h |
| SQL issues / Backup | DBA (TBD) | Email + Phone | Immediate |
| Security breach | Security Team | Email security@paver.es + Phone | IMMEDIATE |
| Hash break / Incident | Xavier + Security | Call + Email | IMMEDIATE |
| RLS bypass / Data bleed | Xavier + Security + Auditor | Call + Email | IMMEDIATE |
| Certification blockers | Xavier | Email + Call | 4h |

---

**Document**: Decision Matrix para Director  
**Version**: 1.0  
**Date**: 2026-06-11  
**Valid**: Junio-Julio 2026 (FASE 4)  
**Last Updated**: 2026-06-11  
**Owner**: Claude Code (Dev Implementation Lead)

---

**IMPORTANTE**: Este documento está vivo. Agregar síntomas nuevos conforme se descubran durante FASE 4.
