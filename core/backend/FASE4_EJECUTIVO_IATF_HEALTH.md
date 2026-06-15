# IATF 16949 HEALTH STATUS — Guía Ejecutiva
## Qué significa "HEALTHY" en PaverBD (Fase 4)

---

## 1-PAGE EXECUTIVE SUMMARY

### Dashboard en Vivo (GET /api/health/iatf-status)

```
┌─────────────────────────────────────────────────────────────┐
│ 🟢 HEALTHY (Certificación lista para auditar)               │
├─────────────────────────────────────────────────────────────┤
│                                                             │
│  1. INTEGRIDAD DATOS                          ✓ 5/5       │
│     • M-2395 visible + editable                            │
│     • Roles = 6 permisos (Xavier = ROL24)                  │
│     • 0 componentes huérfanos                              │
│     • audit_ledger últimas 2 min                           │
│                                                             │
│  2. AUTENTICACIÓN 3-CAPAS                     ✓ 5/5       │
│     • JWT válido (exp/iat/sig checks)                      │
│     • SESSION_CONTEXT set en BD (user_id + company_id)    │
│     • Cascada DEPT→EMPRESA→GRUPO enforcing                │
│     • dev-login bloqueado en REAL mode                     │
│                                                             │
│  3. AISLAMIENTO MULTI-TENANT (RLS)            ✓ 5/5       │
│     • fn_rls_filter_by_company_guid active                │
│     • Demo data oculto (soft-deleted)                      │
│     • User A ≠ ve dies de User B                          │
│     • 0 column-drift endpoints (HTTP 500)                  │
│                                                             │
│  4. TRAZABILIDAD AUDITORÍA                    ✓ 5/5       │
│     • audit_ledger: latencia p99 < 1s                      │
│     • Hash-chain intacta (sin broken links)                │
│     • Anomalías detectadas < 15 min                        │
│     • Logs centralizados + searchable                      │
│                                                             │
│  5. RECUPERABILIDAD (Chaos Tests)             ✓ 5/5       │
│     • Backup PRE-V703 restaurable < 5 min                  │
│     • Pool watchdog auto-recovery < 30s                    │
│     • Workers restart con backoff exponencial              │
│     • Graceful shutdown: 60s drain + flush                 │
│                                                             │
└─────────────────────────────────────────────────────────────┘

STATUS = HEALTHY  ⟺  Todas 5 pilares = VERDE
         ↓
         CERTIFICACIÓN IATF LISTA PARA AUDITOR
         (Fases 3A, 3B, 3C, 3D, 3E, 3F)
```

---

## 2. CÓMO SE VE CADA PILAR

### 2.1 PILAR 1: INTEGRIDAD DATOS

**Qué verificamos**:
| Métrica | Valor Esperado | Si Falla |
|---------|---|---|
| M-2395 visible | is_active=1 | 🔴 CRÍTICO (no hay REAL data) |
| M-2041 visible | is_active=1 | 🔴 CRÍTICO (no hay REAL data) |
| role_permissions | count=6 | 🟠 Alto (ROL24 sin perms) |
| orphaned components | 0 | 🟡 Medio (data corruption) |
| audit_ledger last entry | < 60 min | 🟡 Medio (no activity) |

**Significado IATF**: Sin datos reales + permisos, sistema ficticio → no auditable.

---

### 2.2 PILAR 2: AUTENTICACIÓN 3-CAPAS

**Qué verificamos**:
| Métrica | Valor Esperado | Si Falla |
|---------|---|---|
| JWT parsing | exp/iat/sig OK | 🔴 CRÍTICO (no auth) |
| SESSION_CONTEXT | user_id + company_id set | 🔴 CRÍTICO (RLS silent) |
| Cascada DEPT→EMPRESA→GRUPO | effective_token_level OK | 🟡 Medio (bypass local) |
| dev-login rate limit | <100/h en IMPLEMENTACION | 🟠 Alto (demo mode abuse) |

**Significado IATF**: Auth fallida = cualquier usuario puede actuar como cualquiera = certificación imposible.

---

### 2.3 PILAR 3: AISLAMIENTO MULTI-TENANT (RLS)

**Qué verificamos**:
| Métrica | Valor Esperado | Si Falla |
|---------|---|---|
| RLS function exists | fn_rls_filter_by_company_guid | 🔴 CRÍTICO (no filtro) |
| Column-drift endpoints | 0 HTTP 500 | 🟠 Alto (210 endpoints broken) |
| Demo data hidden | soft-deleted invisible | 🟡 Medio (visibilidad) |
| db_owner queries | <10/h | 🟡 Medio (admin override abuse) |

**Significado IATF**: Sin RLS = Pàver ve dies de Relem = violación multi-tenancy → certificación anulada.

---

### 2.4 PILAR 4: TRAZABILIDAD AUDITORÍA

**Qué verificamos**:
| Métrica | Valor Esperado | Si Falla |
|---------|---|---|
| Audit entry latency | p99 < 1s | 🟡 Medio (auditabilidad lenta) |
| Hash-chain integrity | 0 broken links | 🔴 CRÍTICO (evidencia comprometida) |
| Anomaly detection | active (15 min response) | 🟠 Alto (sin alertas) |
| Log centralization | searchable + archived | 🟡 Medio (discovery lento) |

**Significado IATF**: Sin trazabilidad = no hay evidencia quién hizo qué → Auditor rechaza.

---

### 2.5 PILAR 5: RECUPERABILIDAD

**Qué verificamos**:
| Métrica | Valor Esperado | Si Falla |
|---------|---|---|
| Backup PRE-V703 | existe + restorable | 🔴 CRÍTICO (no hay rollback) |
| Pool watchdog | auto-recovery < 30s | 🟠 Alto (outage prolongado) |
| Worker restart | backoff exponencial OK | 🟡 Medio (infinite loops) |
| Graceful shutdown | 60s drain + flush | 🟡 Medio (data loss) |

**Significado IATF**: Sin recuperabilidad = cualquier fallo = pérdida de auditoría → irrecuperable.

---

## 3. CAMBIOS DE ESTADO & ALERTAS

### 3.1 Transiciones de Status

```
HEALTHY ──(1-2 pilares degrade)──> DEGRADED ──(3+ pilares fail)──> UNHEALTHY

Ejemplo transición:
  HEALTHY (08:00)
    ↓
  DEGRADED (14:30) — audit_ledger fragmentation > 50%
    ↓
  DEGRADED (16:45) — column-drift detected (5 endpoints HTTP 500)
    ↓
  UNHEALTHY (18:00) — RLS function not found + hash-chain broken
    → 🔴 ESCALATE INMEDIATAMENTE A XAVIER + SECURITY
```

### 3.2 Alertas Automáticas (webhook + email)

| Condición | Severity | Acción |
|-----------|----------|--------|
| STATUS = UNHEALTHY | 🔴 CRITICAL | Email Xavier + Security, kill all requests |
| RLS no-bleed violated | 🔴 CRITICAL | Incident mode: freeze BD writes, notify auditor |
| Hash-chain broken | 🔴 CRITICAL | Forensic mode: audit_ledger read-only |
| audit_latency p99 > 5s | 🟠 HIGH | Page on-call DBA |
| column-drift > 50 endpoints | 🟠 HIGH | Page backend lead |
| audit_ledger fragmentation > 70% | 🟡 MEDIUM | Schedule REBUILD (off-hours) |

---

## 4. EJEMPLOS REALES

### 4.1 ¿Por qué M-2395 debe estar VISIBLE?

```
PaverBD tiene 2 modos:
  - IMPLEMENTACION: 54 dies visibles (demo + training)
  - REAL: solo 2 dies visibles (M-2395 + M-2041, verdaderos)

Si M-2395 is_active=0 (soft-deleted):
  → REAL mode muestra 1 die (solo M-2041)
  → Auditor: "¿dónde están los 2 datos certificados?"
  → FAIL auditoría

El pilar INTEGRIDAD DATOS verifica:
  ✓ m2395_visible = true (SQL: WHERE die_number='M-2395' AND is_active=1)
```

### 4.2 ¿Por qué RLS IMPORTA?

```
Pàver (company_id=20) tiene 33 componentes en M-2395.
Si RLS "silenciosamente" falla:
  → User de Relem (company_id=30) hace GET /api/v1/dies/M-2395/components
  → RETORNA 33 componentes (debería retornar 0)
  → Auditor: "Cross-tenant data leak!"
  → FAIL certificación (irrecuperable)

El pilar AISLAMIENTO RLS verifica:
  ✓ fn_rls_filter_by_company_guid existe
  ✓ User A company_id ≠ User B company_id → datos diferentes
```

### 4.3 ¿Por qué AUDITORÍA es Crítica?

```
2026-06-11 14:30: Xavier crea BOM en M-2395 (CREATE action)
2026-06-11 14:30:30: audit_ledger entry: staff_id=Xavier, action=CREATE, integrity_hash=abc123

Si audit entry se PIERDE O se REESCRIBE:
  → Auditor no puede verificar quién hizo qué
  → Certificación NULA (cadena de custodia rota)

El pilar TRAZABILIDAD verifica:
  ✓ entry timestamp ≤ 1 segundo post-action
  ✓ hash[n] = SHA256(hash[n-1] + action) — cadena intacta
  ✓ cero modificaciones (append-only table con trigger)
```

---

## 5. DASHBOARDS & MONITOREO

### 5.1 Qué Ver en 5 Segundos

**URL**: `http://127.0.0.1:8012/api/health/iatf-status`

```json
{
  "status": "healthy",  ← 🟢 = listo para certificación
  "timestamp": "2026-06-11T14:30:45.123Z",
  "pillars": {
    "data_integrity": { "status": "healthy", ... },
    "authentication_3_layer": { "status": "healthy", ... },
    "multi_tenant_isolation": { "status": "healthy", ... },
    "audit_traceability": { "status": "healthy", ... },
    "recoverability": { "status": "healthy", ... }
  },
  "recommendations": []  ← vacío = no hay acciones requeridas
}
```

### 5.2 Qué Hacer si `status="degraded"`

```
1. Leer recommendations (p.ej., "REBUILD audit_ledger")
2. Revisar cuál pilar está en "degraded" (p.ej., audit_traceability)
3. Ejecutar comando específico (p.ej., SSMS REBUILD)
4. Esperar 60s (caché se refresca)
5. Llamar GET /api/health/iatf-status nuevamente
6. Si aún degraded: escalate a Xavier

Ejemplo:
  status="degraded" + recommendations=[
    "⚠️  audit_ledger fragmentation > 50%"
  ]
  → SSMS: REBUILD INDEX idx_audit_ledger_company_performed_at ON audit_ledger
  → Esperar 2-3h
  → Verificar de nuevo
```

---

## 6. CHECKLIST: "¿ESTAMOS LISTOS PARA CERTIFICACIÓN?"

```
☐ GET /api/health/iatf-status retorna 200 OK?
☐ status = "healthy" en todos los 5 pilares?
☐ recommendations = [] (vacío)?
☐ audit_ledger últimas 24h sin broken hashes?
☐ RLS: 0 cross-tenant leaks detectadas?
☐ DB connectivity > 99.95%?
☐ M-2395 + M-2041 visibles (is_active=1)?
☐ role_permissions count = 6?
☐ Backup PRE-V703 restorable?
☐ JWT validation success rate > 99.99%?

Si TODOS = ✓ → LLAMAR AUDITOR (Olas 3A-3F)
Si ALGUNO = ✗ → DETENER y FIXEAR (escalate si no clear)
```

---

## 7. CRONOGRAMA FASE 4

| Período | Qué | Health Status |
|---------|-----|---|
| Día 1-2 | Setup + REBUILD audit (fragmentation) | HEALTHY |
| Día 3-5 | Column-drift diagnostic + RLS testing | HEALTHY |
| Día 6-9 | Hash-chain validator + log centralization | HEALTHY |
| Día 10 | Triple verificación (3 métodos independientes) | HEALTHY |
| Día 11-20 | Refinamiento performance + anomaly detection | HEALTHY |
| Día 21-30 | Documentación final + handoff para IAs locales | HEALTHY |
| Día 31+ | **READY FOR CERTIFICATION AUDIT** | 🟢 HEALTHY |

---

## CONTACTO: SI ALGO NO ESTÁ "HEALTHY"

**Nivel**: 🟢 HEALTHY (no action needed)
→ Continuar con plan

**Nivel**: 🟡 DEGRADED (warning)
→ Execute recomendación en 24h  
→ Contactar Claude Code si no clear

**Nivel**: 🟠 HIGH (error detectado)
→ Execute recomendación ahora  
→ Contactar Claude Code + Xavier

**Nivel**: 🔴 UNHEALTHY (critical failure)
→ **STOP ALL OPERATIONS**  
→ **LLAMAR XAVIER + SECURITY INMEDIATAMENTE**  
→ Usar backup PRE-V703 si es necesario

---

**Documento**: Ejecutivo IATF Health  
**Versión**: 1.0  
**Fecha**: 2026-06-11  
**Autor**: Claude Code  
**Período de Validez**: Junio 2026 - Julio 2026 (FASE 4)
