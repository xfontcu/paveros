# 4️⃣ SMOKE TEST — VALIDACIÓN CRÍTICA POST-DEPLOYMENT

**Status**: 📋 PENDIENTE  
**Duración estimada**: 30-45 minutos  
**Expert**: QA Team (4 engineers) + Security Lead

---

## 🎯 OBJETIVO

Validar que tras el deployment de Base de Datos + Frontend + Backend, PAVERBD funciona correctamente con:
- ✅ Login biométrico (WebAuthn/FIDO2)
- ✅ RLS aislamiento multi-tenant (Company A ≠ Company B)
- ✅ Auditoría en tiempo real (biometric_audit_log)
- ✅ Prevención de clonación (sign_count validation)
- ✅ Performance aceptable (P95 < 100ms)

---

## TEST 1: VALIDAR CONEXIÓN BD

**Duración**: 5 min

```bash
# Conectarse a SSMS
sqlcmd -S localhost -d PaverBD

# Validar tablas biométricas
SELECT COUNT(*) FROM dome_iam.biometric_credentials
SELECT COUNT(*) FROM dbo.biometric_audit_log
SELECT COUNT(*) FROM dbo.validacion_final_norms_prompts

# Resultado esperado: 3 queries, cada una retorna 1 fila
```

**Criteria PASS:**
- [ ] Conexión exitosa a PaverBD
- [ ] 3 tablas biométricas existen y tienen estructura correcta
- [ ] validacion_final_norms_prompts tiene registros

---

## TEST 2: VALIDAR API BACKEND

**Duración**: 10 min

### 2.1 — Verificar que servidor FastAPI está corriendo

```bash
# Verificar servidor
curl -i http://localhost:8000/docs

# Resultado esperado: HTTP/1.1 200 OK
```

**Criteria PASS:**
- [ ] Swagger UI carga en http://localhost:8000/docs
- [ ] 6 endpoints WebAuthn visibles

### 2.2 — Validar endpoints individualmente

**Endpoint 1: GET /auth/webauthn/registration-options**

```bash
curl -X POST http://localhost:8000/auth/webauthn/registration-options \
  -H "Content-Type: application/json" \
  -d '{
    "email": "test-user@paverbd.com",
    "user_id": "TEST_USR_001"
  }'

# Resultado esperado:
# HTTP/1.1 200 OK
# {
#   "challenge": "...",
#   "rp_id": "paverbd.com",
#   "rp_name": "PaverBD",
#   ...
# }
```

**Criteria PASS:**
- [ ] HTTP 200
- [ ] Response contiene "challenge", "rp_id", "user_id"

**Endpoint 2: GET /auth/webauthn/authentication-options**

```bash
curl -X POST http://localhost:8000/auth/webauthn/authentication-options \
  -H "Content-Type: application/json" \
  -d '{
    "email": "test-user@paverbd.com"
  }'

# Resultado esperado: HTTP/1.1 200 OK con challenge
```

**Criteria PASS:**
- [ ] HTTP 200
- [ ] Response contiene "challenge"

**Endpoint 3: GET /auth/webauthn/credentials (requiere auth)**

```bash
curl -X GET http://localhost:8000/auth/webauthn/credentials \
  -H "X-User-Id: TEST_USR_001" \
  -H "X-Company-Id: 1"

# Resultado esperado: HTTP/1.1 200 OK
# {
#   "credentials": [],
#   "total": 0
# }
```

**Criteria PASS:**
- [ ] HTTP 200
- [ ] Response es valid JSON con estructura credenciales

---

## TEST 3: VALIDAR FRONTEND

**Duración**: 10 min

### 3.1 — Navegar a página de login

```bash
# Abrir navegador
firefox https://localhost:3000/login

# Validaciones visuales:
```

**Criteria PASS:**
- [ ] Página carga sin errores de consola
- [ ] Input email visible
- [ ] Botón "👆 LOGIN WITH BIOMETRIC" visible en color verde
- [ ] Botón secundario "LOGIN WITH PASSWORD" visible en gris
- [ ] Sin errores en console (F12)

### 3.2 — Validar console protection

```javascript
// En navegador console (F12):
console.log("test")

// Resultado esperado: "test" NO debe aparecer
// Console debe estar bloqueado
```

**Criteria PASS:**
- [ ] Console está bloqueado (F12/Ctrl+Shift+I no abre)
- [ ] DevTools inaccessible

### 3.3 — Validar que DOMPurify está cargado

```javascript
// En navegador console:
typeof DOMPurify

// Resultado esperado: "object"
```

**Criteria PASS:**
- [ ] DOMPurify está disponible en window
- [ ] npm package instalado correctamente

### 3.4 — Navegar a BiometricSettings

```bash
# En navegador:
curl https://localhost:3000/biometric/settings

# O hacer click en menú: Settings → Biometric
```

**Criteria PASS:**
- [ ] Página carga sin errores
- [ ] Botón "ENROLL BIOMETRIC" visible
- [ ] Tabla de credentials (vacía inicialmente)

### 3.5 — Navegar a BiometricAuditDashboard

```bash
# En navegador:
curl https://localhost:3000/biometric/audit

# O hacer click en menú: Dashboard → Biometric Audit
```

**Criteria PASS:**
- [ ] Página carga sin errores
- [ ] Tabla de audit events visible
- [ ] Real-time updates funcionando

---

## TEST 4: VALIDAR RLS ISOLATION (CRÍTICO)

**Duración**: 15 min

### Setup: Crear 2 usuarios de test en diferentes companies

```sql
-- Usuario 1: Company ID = 1
INSERT INTO dbo.users (staff_id, email, company_id, first_name, last_name)
VALUES ('TEST_USR_001', 'test1@paverbd.com', 1, 'Test', 'User1')

-- Usuario 2: Company ID = 2
INSERT INTO dbo.users (staff_id, email, company_id, first_name, last_name)
VALUES ('TEST_USR_002', 'test2@paverbd.com', 2, 'Test', 'User2')

-- Crear datos de prueba: Payments para Company 1
INSERT INTO financial.payments (staff_id, company_id, amount)
VALUES ('TEST_USR_001', 1, 1000.00)

-- Crear datos de prueba: Payments para Company 2
INSERT INTO financial.payments (staff_id, company_id, amount)
VALUES ('TEST_USR_002', 2, 2000.00)
```

### Test: User A NO debe ver datos de User B

**Session 1: User A (Company 1)**

```sql
-- Abrir sesión como User A
EXEC sp_set_user_context @user_id = 'TEST_USR_001', @user_company_id = 1

-- Query: Ver pagos
SELECT staff_id, company_id, amount FROM financial.payments

-- Resultado esperado:
-- staff_id        | company_id | amount
-- TEST_USR_001   | 1          | 1000.00
-- (1 row, NO se ve row de Company 2)
```

**Session 2: User B (Company 2)**

```sql
-- Abrir sesión como User B (paralela)
EXEC sp_set_user_context @user_id = 'TEST_USR_002', @user_company_id = 2

-- Query: Ver pagos
SELECT staff_id, company_id, amount FROM financial.payments

-- Resultado esperado:
-- staff_id        | company_id | amount
-- TEST_USR_002   | 2          | 2000.00
-- (1 row, NO se ve row de Company 1)
```

**Criteria PASS:**
- [ ] User A query retorna SOLO Company 1 rows
- [ ] User B query retorna SOLO Company 2 rows
- [ ] ZERO cross-company data leakage
- [ ] RLS predicate está bloqueando correctamente

---

## TEST 5: VALIDAR AUDITORÍA EN TIEMPO REAL

**Duración**: 5 min

### Trigger biometric event manualmente

```sql
-- Enroll biometric credential
EXEC sp_register_biometric_credential
    @staff_id = 'TEST_USR_001',
    @public_key = CONVERT(VARBINARY(MAX), 'test_public_key'),
    @created_by = 'test1@paverbd.com'

-- Validar que evento se registró
SELECT TOP 5 * FROM dbo.biometric_audit_log
ORDER BY timestamp DESC

-- Resultado esperado:
-- event_type | result  | timestamp           | staff_id
-- enroll     | success | 2026-04-25 15:30:00 | TEST_USR_001
```

**Criteria PASS:**
- [ ] Evento registrado en dbo.biometric_audit_log
- [ ] timestamp es correcto
- [ ] event_type es 'enroll'
- [ ] result es 'success'

---

## TEST 6: VALIDAR PREVENCIÓN DE CLONACIÓN

**Duración**: 10 min

### Simular cloning attempt (sign_count replay)

```sql
-- Setup: Crear credencial con sign_count = 5
INSERT INTO dome_iam.biometric_credentials
(credential_id, staff_id, public_key, sign_count, is_active)
VALUES
(CONVERT(BINARY(64), 'test_cred_001'), 'TEST_USR_001', CONVERT(VARBINARY(MAX), 'key'), 5, 1)

-- Intento 1: Assertion válida (sign_count aumenta: 5 → 6)
EXEC sp_verify_biometric_assertion
    @credential_id = CONVERT(BINARY(64), 'test_cred_001'),
    @new_sign_count = 6

-- Resultado esperado: SUCCESS
-- sign_count actualizado a 6 en tabla

-- Intento 2: CLONING (replay con sign_count = 5, menor que actual 6)
EXEC sp_verify_biometric_assertion
    @credential_id = CONVERT(BINARY(64), 'test_cred_001'),
    @new_sign_count = 5

-- Resultado esperado: FAILURE
-- dbo.biometric_audit_log registra:
-- event_type = 'authenticate'
-- result = 'failure'
-- failure_reason = 'CLONING_ATTEMPT: sign_count not increased'
```

**Criteria PASS:**
- [ ] Primer assertion (sign_count: 5→6) SUCCESS
- [ ] Segundo assertion (sign_count: 5 replay) FAILURE
- [ ] Evento CLONING_ATTEMPT registrado en audit_log

---

## TEST 7: PERFORMANCE BASELINE

**Duración**: 10 min

### Medir latencia de queries críticas

```sql
-- Query 1: RLS query en financial.payments (Company 1)
SET STATISTICS TIME ON
EXEC sp_set_user_context @user_id = 'TEST_USR_001', @user_company_id = 1
SELECT COUNT(*) FROM financial.payments
SET STATISTICS TIME OFF
-- Resultado esperado: < 100ms (P95)

-- Query 2: RLS query en rrhh.employees (Company 2)
SET STATISTICS TIME ON
EXEC sp_set_user_context @user_id = 'TEST_USR_002', @user_company_id = 2
SELECT COUNT(*) FROM rrhh.employees
SET STATISTICS TIME OFF
-- Resultado esperado: < 100ms (P95)

-- Query 3: Audit log read
SET STATISTICS TIME ON
SELECT COUNT(*) FROM dbo.biometric_audit_log
SET STATISTICS TIME OFF
-- Resultado esperado: < 100ms
```

**Criteria PASS:**
- [ ] Todos los queries < 100ms (P95 latency acceptable)
- [ ] No hay index scans (index seeks preferibles)
- [ ] CPU usage < 40%

---

## CHECKLIST FINAL SMOKE TEST

| Test | Pass | Evidence |
|------|------|----------|
| **1. Conexión BD** | ☐ | 3 tablas, registros existentes |
| **2. API Backend** | ☐ | 6 endpoints responden con HTTP 200 |
| **3. Frontend UI** | ☐ | Páginas cargan, botones visibles, console bloqueado |
| **4. RLS Isolation** | ☐ | User A ≠ User B datos, ZERO leakage |
| **5. Auditoría RT** | ☐ | Events registrados en biometric_audit_log |
| **6. Cloning Prevention** | ☐ | Replay attempt rechazado, CLONING_ATTEMPT logged |
| **7. Performance** | ☐ | P95 < 100ms, CPU < 40% |

---

## ESCALATION MATRIX (Si algo falla)

| Falla | Responsable | Acción |
|------|-------------|--------|
| **Conexión BD** | DBA Team | Verificar SQL Server status, conectividad |
| **API no responde** | Backend Team | Verificar que FastAPI está corriendo, logs |
| **Frontend error** | Frontend Team | Verificar console logs, build errors |
| **RLS leakage** | Security + DBA | Revisar SESSION_CONTEXT, RLS policies |
| **Performance lenta** | DBA | Agregar índices, analizar query plans |

---

## SIGN-OFF

```
SMOKE TEST COMPLETADO: ___________
Fecha: ___________
QA Lead: ___________
Security Engineer: ___________

RESULTADO: ☐ PASS (Proceder a PASO 5)  /  ☐ FAIL (Bloqueadores, revisar logs)
```

---

## PRÓXIMO PASO

✅ Completar PASO 4 (Smoke Test)  
↓  
▶️ PASO 5: MONITOREO PRODUCCIÓN (Alertas + Dashboard)
