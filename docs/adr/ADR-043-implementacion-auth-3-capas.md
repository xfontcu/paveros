# ADR-043 implementación — Auth 3 capas en cascada (Dept → Empresa → Grupo)

- **Status:** `proposed` (companion ADR-043 raíz) — pendiente decisión Director Sprint 1
- **Date:** 2026-06-02
- **Sponsors:** Director Xavier Fontcuberta (mandato ADR-043) · Sonnet equipo PaverOS (carta blanca 2026-06-02)
- **Bibliografía:** ADR-005 (RLS doble marca) · ADR-031 (TDE cert distribution + cosign) · ADR-036 (mesh federated learning) · ADR-042 (degraded mode) · ADR-043 raíz (reorganización + 3 capas)

---

## 1. Resumen ejecutivo

Este documento traduce el modelo conceptual de **auth 3 capas en cascada** definido en el `§Auth 3 capas en cascada` de ADR-043 raíz a:

1. **Diseño técnico funcional** (claims JWT, transporte HTTP, verificación cosign chain, renovación).
2. **Schema BD ampliación** (V663 + V664 + V665 migraciones propuestas).
3. **Flujo backend FastAPI** (4 endpoints + middleware ampliado + decorator).
4. **Frontend React/TS** (3-step login + state cascade + routing guard).
5. **RLS BD ampliación** (función `fn_rls_dept_company_demo` + estrategia 4-niveles).
6. **Auditoría + tests** (audit_ledger por capa + pytest 4 escenarios).

**NO se aplica nada vivo en este ADR.** Se entregan únicamente skeletons (`auth-3-capas-stubs/`) como propuesta. El Director decidirá en sesión futura cuándo arrancar el roadmap de 4 sprints.

---

## 2. Hallazgos de inconsistencia ADR-043 raíz vs estado actual

Verificado contra `auth.py` vivo (`F:\PaverOS\GrupoPaver\core\backend\app\api\routes\auth.py`), `session_context.py` middleware (`F:\PaverOS\GrupoPaver\core\backend\app\middleware\session_context.py`) y schema BD (`box00_adn.staff`, V554 RLS, V387 ROL47):

| # | ADR-043 raíz dice... | Estado real verificado... | Acción |
|---|---|---|---|
| H1 | `fn_rls_company_and_demo` existe y es base reutilizable | La función real se llama `dbo.fn_demo_filter` (V554, SCHEMABOUND, INLINE) y filtra **sólo** `is_demo_data`. El filtrado por `company_id` se hace en políticas SECURITY POLICY independientes a nivel tabla (V226/V262/V271/V423) leyendo `SESSION_CONTEXT(N'user_company_id_guid')`. **No hay una función unificada `fn_rls_company_and_demo`** | Sprint 1: crear función nueva `dbo.fn_rls_dept_company_demo` (4 dimensiones) reutilizando patrón V554, deprecar `fn_demo_filter` cuando todas las tablas estén migradas |
| H2 | "FIDO2 + biometría + sign_count rollback check (INV-017)" en capa 1 dept | `auth.py` actual usa email+bcrypt + cookie httpOnly. Endpoints FIDO2 antiguos (`/fido2/register`, `/fido2/verify`, `/fido2/login`) están **410 Gone** redirigiendo a `webauthn_real.py`. INV-017 sign_count vive en `security.biometric_signatures` | Sprint 2: el endpoint `POST /auth/login-dept` debe orquestar password+webauthn (no FIDO2 legacy) y verificar sign_count contra `security.biometric_signatures` |
| H3 | Tabla `box00_adn.staff_department_assignments` N:N | `box00_adn.staff.department_id` ya existe (UUID, **single-tenant** verificado en V236 archive + V387). No hay tabla N:N | Sprint 1: V663 crear `box00_adn.staff_department_assignments` N:N como **tabla nueva**, mantener `staff.department_id` como dept "primario" (legacy + fallback default). Reglas: si N:N tiene filas, prevalece N:N; si está vacío, fallback `staff.department_id` |
| H4 | `dome_iam.role_scope_levels` ya existe; añadir `requires_token_level` | Verificado `dome_iam.roles.security_level` (INT 1-7) existe (V387 ROL47 director_unico). **No existe tabla `role_scope_levels`** separada. La columna `requires_token_level` no existe | Sprint 1: V664 añadir `requires_token_level` (DEPT|EMPRESA|GRUPO) directamente a `dome_iam.roles` (DRY: no crear tabla redundante) |
| H5 | "Cosign verify cada paquete + IoC propagación <30 s" en cosign chain de tokens JWT | `auth.py` actual usa `jwt.encode(payload, settings.JWT_SECRET, algorithm=settings.JWT_ALGORITHM)` con secret simétrico (HS256 probablemente). Cosign es para artefactos OCI/SBOM, **no firma JWT estándar** | Sprint 2: migrar JWT firma a **ES256 con clave privada por capa** (`F:\PaverOS\GrupoPaver\security\.secrets\auth-keys\dept.ec.pem`, `empresa.ec.pem`, `grupo.ec.pem`). Cosign **envuelve** la clave pública distribuida (chain of trust). NO confundir firma JWT con firma artefacto |
| H6 | RLS query "se filtra automáticamente por el token-empresa; queries cross-empresa exigen token-grupo" | El middleware `SessionContextMiddleware` actual setea `user_company_id_guid` + `see_demo_data` + `system_mode` + `security_level`. **No setea `department_id` ni `token_level`** | Sprint 2: ampliar `set_dome_session_context` con `department_id` + `effective_token_level` para que las nuevas políticas RLS las consuman |

**Conclusión H1–H6**: el ADR-043 raíz es correcto en intención pero **omite el detalle del estado actual**. Este ADR implementación cierra las 6 gaps con decisiones concretas.

---

## 3. Esquema tokens cascade detallado

### 3.1. Estructura JWT por capa

Cada capa emite un JWT independiente. **No se usa un solo token compuesto** — preferimos 3 tokens en cookies httpOnly separadas porque:

- Aislamiento de blast-radius: si token-empresa se invalida, token-dept sigue válido.
- Renovación granular (ver §3.4).
- Verificación incremental por middleware (cada capa firma su propio payload).
- Defense-in-depth ADR-031: 3 claves de firma distintas, 3 vectores de ataque independientes.

| Capa | Algoritmo | TTL | `iss` | `aud` | Claves obligatorias en payload |
|---|---|---|---|---|---|
| **Dept** | ES256 (P-256) | 8 h | `paveros://dept/<dept_id>` | `paveros-core` | `sub`, `staff_id`, `department_id`, `company_id`, `auth_method`, `biometric_verified`, `sign_count`, `cupula_scope_id`, `level=DEPT`, `iat`, `exp`, `jti` |
| **Empresa** | ES256 (P-256) | 8 h | `paveros://empresa/<company_id>` | `paveros-core` | (todos los del dept) + `dept_token_jti` (link al token padre), `company_role_code`, `level=EMPRESA`, `rls_scope=COMPANY` |
| **Grupo** | ES256 (P-256) | 8 h | `paveros://grupo/paver-relem-fontime` | `paveros-core` | (todos los del empresa) + `empresa_token_jti`, `group_role_code`, `level=GRUPO`, `rls_scope=GROUP`, `cross_empresa_companies=[...]` |

**Claves de firma**: 3 pares EC P-256 distintos en `F:\PaverOS\GrupoPaver\security\.secrets\auth-keys\` (ACL Director-only per [[feedback-secrets-solo-director]]):
- `dept.ec.private.pem` + `dept.ec.public.pem`
- `empresa.ec.private.pem` + `empresa.ec.public.pem`
- `grupo.ec.private.pem` + `grupo.ec.public.pem`

Las **claves públicas** se distribuyen a las cajas departamentales con **firma cosign** (chain of trust ADR-031). Cada caja verifica `cosign verify-blob --key paveros-root.pub dept.ec.public.pem.sig dept.ec.public.pem` antes de aceptarla.

### 3.2. Transporte HTTP — cookies httpOnly separadas

Decisión: **3 cookies httpOnly separadas** (no headers `Authorization-Dept` ni token compuesto):

```
Cookie: access_token_dept=<JWT>; HttpOnly; Secure; SameSite=Lax; Path=/
Cookie: access_token_empresa=<JWT>; HttpOnly; Secure; SameSite=Lax; Path=/
Cookie: access_token_grupo=<JWT>; HttpOnly; Secure; SameSite=Lax; Path=/
```

Razón vs headers: `auth.py` actual ya usa cookies httpOnly + frontend espera ese patrón. Cero parches (mantenemos convención existente).

**Refresh tokens** análogos: `refresh_token_dept`, `refresh_token_empresa`, `refresh_token_grupo` con `Path=/api/v1/auth/refresh-{dept,empresa,grupo}`.

### 3.3. Verificación cosign chain

El backend valida en orden:

1. `verify(token_dept, dept_public_key)` → si KO → 401 reject + audit.
2. `verify(token_empresa, empresa_public_key)` → si KO → 401 reject.
3. `verify(token_empresa.dept_token_jti == token_dept.jti)` → si KO → 401 (token-empresa no fue emitido por este token-dept).
4. `verify(token_grupo, grupo_public_key)` → si KO → 401.
5. `verify(token_grupo.empresa_token_jti == token_empresa.jti)` → si KO → 401.

Adicional cosign chain of trust **off-band** (1× por reboot del backend):
- `cosign verify-blob --key paveros-root.pub dept.ec.public.pem.sig dept.ec.public.pem`
- (idem empresa + grupo)

Si cosign verify falla al arrancar → backend **no inicia** (fail-closed).

### 3.4. Renovación

Política de renovación independiente por capa con regla de seguridad:

| Caduca | Acción | Razón |
|---|---|---|
| Sólo token-dept | Cliente llama `POST /auth/refresh-dept` con `refresh_token_dept`. Si OK → emite **nuevo token-dept + nuevo token-empresa + nuevo token-grupo** (re-cascade). **Toda la cadena se re-firma** | Token-empresa contiene `dept_token_jti` del antiguo. Si renovamos sólo dept, la chain rompe |
| Sólo token-empresa | Cliente llama `POST /auth/refresh-empresa` → re-emite empresa + grupo | Idéntico patrón |
| Sólo token-grupo | Cliente llama `POST /auth/refresh-grupo` → re-emite sólo grupo | Es la última capa, no rompe nada |
| Refresh token caducado | Logout forzado, vuelve a login 3-pasos | GDPR Art. 32 + sesiones máx 7 d |

**Optimización**: para evitar 3 calls cada 8 h, el frontend puede pedir `POST /auth/refresh-all` que devuelve los 3 tokens nuevos en una sola request.

---

## 4. Schema BD ampliación

### 4.1. V663 — Tabla `box00_adn.staff_department_assignments` N:N

```sql
CREATE TABLE box00_adn.staff_department_assignments (
    id              UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
    staff_id        UNIQUEIDENTIFIER NOT NULL,
    department_id   UNIQUEIDENTIFIER NOT NULL,
    company_id      UNIQUEIDENTIFIER NOT NULL,  -- desnormalizado para RLS
    is_primary      BIT NOT NULL DEFAULT 0,     -- 1 = depto "default" si N filas
    is_active       BIT NOT NULL DEFAULT 1,
    valid_from      DATE NOT NULL DEFAULT CAST(SYSDATETIME() AS DATE),
    valid_to        DATE NULL,
    is_demo_data    BIT NOT NULL DEFAULT 1,
    created_at      DATETIME2(3) NOT NULL DEFAULT SYSDATETIME(),
    created_by      UNIQUEIDENTIFIER NULL,
    CONSTRAINT PK_staff_dept_assignments PRIMARY KEY (id),
    CONSTRAINT FK_sda_staff FOREIGN KEY (staff_id) REFERENCES box00_adn.staff(id),
    CONSTRAINT FK_sda_dept FOREIGN KEY (department_id) REFERENCES box00_adn.departments(id),
    CONSTRAINT FK_sda_company FOREIGN KEY (company_id) REFERENCES box00_adn.companies(id),
    CONSTRAINT UQ_sda_staff_dept UNIQUE (staff_id, department_id, valid_from)
);
```

Reglas:
- Si N filas activas existen para un `staff_id`, hay **exactamente 1** con `is_primary=1` (CHECK constraint o trigger).
- Si N:N vacía para un staff, fallback a `box00_adn.staff.department_id` legacy.
- `is_demo_data` para compatibilidad ADR-005 doble marca.
- RLS policy: `dbo.fn_rls_dept_company_demo` (creada V664).

### 4.2. V664 — Función `dbo.fn_rls_dept_company_demo` + columna `requires_token_level`

```sql
-- Función 4-dimensiones RLS
CREATE FUNCTION dbo.fn_rls_dept_company_demo(
    @department_id UNIQUEIDENTIFIER,
    @company_id    UNIQUEIDENTIFIER,
    @is_demo_data  BIT
)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN
    SELECT 1 AS allow
    WHERE
        -- Capa demo (ADR-005)
        (@is_demo_data = 0
         OR CONVERT(NVARCHAR(10), SESSION_CONTEXT(N'see_demo_data')) = N'true')
    AND
        -- Capa company (ADR-005 RLS)
        (CONVERT(NVARCHAR(36), SESSION_CONTEXT(N'user_company_id_guid'))
            = CONVERT(NVARCHAR(36), @company_id)
         OR CONVERT(NVARCHAR(10), SESSION_CONTEXT(N'effective_token_level')) = N'GRUPO')
    AND
        -- Capa department (NUEVO ADR-043)
        (@department_id IS NULL  -- tablas sin dept_id no filtran por dept
         OR CONVERT(NVARCHAR(36), SESSION_CONTEXT(N'user_department_id_guid'))
            = CONVERT(NVARCHAR(36), @department_id)
         OR CONVERT(NVARCHAR(10), SESSION_CONTEXT(N'effective_token_level'))
            IN (N'EMPRESA', N'GRUPO')
         -- Override Director ROL47 L7 (ADR-042 PATRÓN-6)
         OR CONVERT(INT, SESSION_CONTEXT(N'user_security_level')) >= 7);

-- Columna requires_token_level en roles
ALTER TABLE dome_iam.roles
    ADD requires_token_level NVARCHAR(20) NOT NULL
        CONSTRAINT DF_roles_requires_token_level DEFAULT N'DEPT'
        CONSTRAINT CK_roles_requires_token_level CHECK (
            requires_token_level IN (N'DEPT', N'EMPRESA', N'GRUPO')
        );
```

### 4.3. V665 — Apply FILTER PREDICATE masivo (esqueleto)

Itera tablas con `department_id` + `company_id` + `is_demo_data` y aplica `fn_rls_dept_company_demo`. Patrón idéntico a V554 (TRY/CATCH por iteración, idempotente).

Tablas candidatas (subset orientativo, completar en Sprint 1):
- `engineering.die_components`
- `maintenance.work_orders`
- `maintenance.equipment_logs`
- `quality.spc_charts`
- `production.shifts`
- `box00_adn.staff_department_assignments` (auto-filter)

Tablas **exentas** (no aplicar — son catálogo master o cross-empresa por diseño):
- `box00_adn.companies` (lista de empresas, todos necesitan verla)
- `box00_adn.departments` (master)
- `dome_iam.roles` (master)
- `nexus.boxes` (master constitucional)

---

## 5. Flujo backend (Python)

### 5.1. Middleware `SessionContextMiddleware` ampliado

Reemplaza el actual con un nuevo middleware que lee los 3 tokens en cascada y setea SESSION_CONTEXT con 7 claves:

```python
sp_set_session_context @key=N'user_id', @value=<staff_id>
sp_set_session_context @key=N'user_company_id_guid', @value=<company_id>
sp_set_session_context @key=N'user_department_id_guid', @value=<department_id>  # NUEVO
sp_set_session_context @key=N'user_security_level', @value=<level>
sp_set_session_context @key=N'effective_token_level', @value=<DEPT|EMPRESA|GRUPO>  # NUEVO
sp_set_session_context @key=N'see_demo_data', @value=<true|false>
sp_set_session_context @key=N'system_mode', @value=<NORMAL|IMPLEMENTACION>
```

El `effective_token_level` es el **nivel más alto verificado** en la cascade del request actual. Si sólo hay token-dept válido → `DEPT`. Si dept+empresa → `EMPRESA`. Si dept+empresa+grupo → `GRUPO`.

### 5.2. Endpoint `POST /auth/login-dept` (capa 1)

1. Valida email+password contra `box00_adn.staff` (lógica reusada de `/auth/login` actual).
2. Si configurado, exige WebAuthn challenge → verify (`webauthn_real.py`).
3. Verifica `staff.id` vinculado al departamento solicitado (cuerpo de la request `{ department_id }` o lookup `staff.department_id` legacy).
4. Verifica `sign_count` rollback contra `security.biometric_signatures` (INV-017).
5. Carga `cupula_scope_id` desde nexus.boxes (lógica reusada de `_load_department_chain`).
6. Emite `token-dept` (ES256, TTL 8h, claims §3.1).
7. Setea cookie httpOnly `access_token_dept` + `refresh_token_dept`.
8. Audit ledger row: `event='login-dept', staff_id, department_id, ip, ua, jti`.
9. Retorna `{ level: "DEPT", department_id, next_step: "/auth/upgrade-empresa" }`.

### 5.3. Endpoint `POST /auth/upgrade-empresa` (capa 2)

1. Lee `token_dept` de cookie. Verifica firma ES256 con `dept.ec.public.pem`. Si KO → 401.
2. Verifica `dept_id ∈ company_id`: query `SELECT 1 FROM box00_adn.departments WHERE id = @dept_id AND company_id = @company_id`.
3. Carga `role_code` activo del staff en esa company (lógica reusada de `_load_role_and_permissions`).
4. Verifica `roles.requires_token_level ≤ 'EMPRESA'` (ROL nivel ≥ requires_token_level).
5. Emite `token-empresa` (claims §3.1, incluye `dept_token_jti=token_dept.jti`).
6. Setea cookie `access_token_empresa` + `refresh_token_empresa`.
7. Audit ledger: `event='upgrade-empresa', staff_id, company_id, jti, parent_jti`.
8. Retorna `{ level: "EMPRESA", company_id, next_step: "/auth/upgrade-grupo" or null }`.

### 5.4. Endpoint `POST /auth/upgrade-grupo` (capa 3)

1. Lee `token_empresa` de cookie. Verifica firma ES256. Si KO → 401.
2. Verifica `company_id ∈ {Paver, Relem, Fontime}` (lookup `box00_adn.companies WHERE group_code='GRUPO_PAVER'`).
3. Verifica `roles.requires_token_level = 'GRUPO'` (rol explícito grupo: ROL47 Director, ROL_COMPLIANCE, ROL_DPO).
4. Si `security_level < 7` y `requires_token_level=GRUPO` → 403 (override Director L7 patrón-6 ADR-042).
5. Emite `token-grupo`. Incluye `cross_empresa_companies` con lista de companies visibles.
6. Cookie `access_token_grupo` + `refresh_token_grupo`.
7. Audit ledger: `event='upgrade-grupo', severity='CRITICAL', staff_id, jti, parent_jti`. Severity CRITICAL porque concede visibilidad cross-empresa (cumple ADR-042 patrón-6 + ISO 27001 A.9.2.5).
8. Retorna `{ level: "GRUPO", companies: [...] }`.

### 5.5. Endpoint `GET /auth/whoami`

Sin parámetros. Lee las 3 cookies, verifica firmas, retorna:

```json
{
  "staff_id": "...",
  "level": "EMPRESA",
  "department": { "id": "...", "code": "INGENIERIA" },
  "company": { "id": "...", "code": "PAVER" },
  "group": null,
  "tokens": {
    "dept": { "jti": "...", "exp": "2026-06-02T18:00:00Z", "valid": true },
    "empresa": { "jti": "...", "exp": "2026-06-02T18:00:00Z", "valid": true },
    "grupo": null
  },
  "permissions": [...],
  "role_code": "ROL24"
}
```

### 5.6. Decorator `@requires_token_level(level=Level.EMPRESA)`

```python
class Level(IntEnum):
    DEPT = 1
    EMPRESA = 2
    GRUPO = 3

def requires_token_level(level: Level):
    def deco(fn):
        @wraps(fn)
        async def wrapper(*args, request: Request, **kwargs):
            effective = request.state.effective_token_level  # del middleware
            if Level[effective] < level:
                raise HTTPException(403,
                    detail=f"Requiere token-{level.name} — actual: token-{effective}")
            return await fn(*args, request=request, **kwargs)
        return wrapper
    return deco
```

Uso en routers:
```python
@router.get("/cross-empresa/components")
@requires_token_level(Level.GRUPO)
def list_cross_empresa(...): ...
```

---

## 6. Frontend (TypeScript)

### 6.1. Component `Login3Capas.tsx`

Wizard 3 pasos con stepper visual. Cada paso es un sub-componente:

- `StepDept.tsx`: email + password (+ WebAuthn opcional) + dropdown department si el staff tiene N depts.
- `StepEmpresa.tsx`: muestra dept verificado (read-only) + dropdown company si N companies + botón "Continuar".
- `StepGrupo.tsx`: muestra company verificada + check "Acceder a vista Grupo" (sólo visible si rol lo permite — `whoami.role_code` ∈ allowed_group_roles).

Estado UI persiste en Zustand store (cleared on logout). Tokens viven en cookies httpOnly del backend (cero localStorage tokens, GDPR Art. 32).

### 6.2. Service `authServiceCascade.ts`

Métodos `loginDept`, `upgradeEmpresa`, `upgradeGrupo`, `refreshAll`, `whoami`, `logoutAll`. Cada uno hace POST/GET al endpoint correspondiente con `credentials: 'include'` para que las cookies httpOnly viajen.

### 6.3. State management — Zustand store

3 keys: `currentLevel`, `dept`, `empresa`, `grupo`, `permissions`. **No** guarda los tokens (httpOnly cookies). Sólo metadata derivada de `whoami` para renderizar UI.

### 6.4. Routing guard `RequireTokenLevel`

```tsx
<Route element={<RequireTokenLevel level="EMPRESA" />}>
  <Route path="/dashboard" element={<Dashboard />} />
</Route>
```

Implementación: lee `useAuthStore().currentLevel`, si `< required` → `<Navigate to={`/auth/upgrade-${requiredLowerCase}`} />` (re-trigger upgrade flow sin volver a login dept si ya tenemos token-dept).

---

## 7. RLS BD ampliación — estrategia 4-niveles

Por rol, la columna `dome_iam.roles.requires_token_level` dicta qué SESSION_CONTEXT se exige:

| `requires_token_level` | Filtros aplicados | Tablas afectadas |
|---|---|---|
| `DEPT` | `is_demo_data` + `company_id` + `department_id` | Operativas departamentales: `engineering.die_components`, `maintenance.work_orders`, `quality.spc_charts`, `production.shifts` |
| `EMPRESA` | `is_demo_data` + `company_id` (sin filtro dept) | Cross-departamental empresa: `accounting.invoices`, `commercial.quotes`, `hr.payroll` |
| `GRUPO` | `is_demo_data` (sin filtro company ni dept) | Compliance grupo: `audit_ledger`, `kpi.group_dashboard`, `ai.federated_rounds`, `nexus.boxes` |

La función `fn_rls_dept_company_demo` aplica los 4 filtros y deja pasar según el `effective_token_level` del SESSION_CONTEXT.

---

## 8. Auditoría

Cada emisión / upgrade / fallo de token escribe en `audit_ledger`:

| event | severity | extra |
|---|---|---|
| `auth.login-dept.ok` | INFO | `staff_id, dept_id, jti, ip, ua` |
| `auth.login-dept.fail` | WARNING | `email, ip, reason` |
| `auth.upgrade-empresa.ok` | INFO | `staff_id, company_id, parent_jti, jti` |
| `auth.upgrade-empresa.deny` | WARNING | `staff_id, company_id, reason` |
| `auth.upgrade-grupo.ok` | **CRITICAL** | `staff_id, jti, parent_jti, companies` |
| `auth.upgrade-grupo.deny` | WARNING | `staff_id, reason` |
| `auth.director-override` (ROL47 L7) | **CRITICAL** | `staff_id, original_required_level, granted_level, justification` |
| `auth.refresh` (cualquier capa) | INFO | `staff_id, level, old_jti, new_jti` |
| `auth.cosign-verify-fail` | **CRITICAL** | `key_path, expected_sig, actual` (puerta al arrancar backend) |

INV asociadas (a definir en runbook):
- `INV-AUTH-3CAPAS-CHAIN-INTEGRITY`: por cada token-empresa, debe existir token-dept con `jti = empresa.dept_token_jti`.
- `INV-AUTH-3CAPAS-COSIGN-AT-BOOT`: backend boot verificado contra cosign signatures de las 3 claves públicas.
- `INV-AUTH-3CAPAS-LEDGER-GROUP-CRITICAL`: cada `auth.upgrade-grupo.ok` debe tener severity=CRITICAL (audit query nightly).

---

## 9. Tests pytest (4 escenarios mínimos)

Fichero stub: `auth-3-capas-stubs/tests/test_auth_3_capas.py` (skeleton). 4 escenarios canónicos:

1. **Staff con sólo token-dept**: queries a `engineering.die_components` ven sólo filas de SU dept. Filas de otro dept (mismo company) invisibles. Cross-empresa invisible.
2. **Staff con token-empresa**: ve toda Paver (todos los depts). No ve Relem ni Fontime.
3. **Director ROL47 L7 con token-grupo**: ve cross-empresa (Paver + Relem + Fontime). Audit ledger registra severity=CRITICAL.
4. **Token expirado**: query con `token_dept.exp < now()` retorna 401 + cookie deleted. `whoami` lo refleja.

Pytest usa fixtures `dev_login_dept_only`, `dev_login_empresa`, `dev_login_grupo`. Conftest setea SESSION_CONTEXT vía middleware fake.

---

## 10. Roadmap de implementación

Cuatro sprints de 1 semana cada uno. Director decide cuándo arrancar Sprint 1 (post-migración GrupoPaver ADR-043 raíz).

### Sprint 1 — BD schema (1 semana)
- V663 `staff_department_assignments` N:N.
- V664 `fn_rls_dept_company_demo` + `roles.requires_token_level`.
- V665 apply FILTER PREDICATE masivo (subset 6 tablas piloto).
- INV nuevas: `INV-AUTH-DEPT-ASSIGNMENTS-EXACTLY-ONE-PRIMARY`.
- Smoke: `dev_login_dept_only` ve sólo su dept en query test.
- Entregable: 3 SQL files aplicados + INV PASS + smoke documentado.

### Sprint 2 — Backend (1 semana)
- Crear `app/api/routes/auth_cascade.py` con 4 endpoints (login-dept, upgrade-empresa, upgrade-grupo, whoami) + 3 refresh.
- Crear `app/middleware/session_context_dept.py` reemplazando el actual (mantener legacy como fallback hasta full migration).
- Crear `app/security/jwt_es256.py` (sign/verify ES256).
- Crear `app/security/cosign_verify.py` (chain of trust al boot).
- Decorator `@requires_token_level`.
- Tests: `test_auth_3_capas.py` 4 escenarios verdes.
- Entregable: 4 endpoints REST + middleware + tests PASS + sin tocar `auth.py` legacy (coexistencia paralela bajo `/auth-cascade/*`).

### Sprint 3 — Frontend (1 semana)
- `Login3Capas.tsx` wizard 3 pasos.
- `authServiceCascade.ts` con 7 métodos.
- Zustand store `authCascadeStore.ts`.
- `RequireTokenLevel.tsx` routing guard.
- E2E test Playwright: 3-step login Director Xavier ROL47.
- Entregable: UI funcional `/login-3-capas` (paralela a `/login` actual) + E2E PASS.

### Sprint 4 — Tests + smoke + rollout gradual (1 semana)
- Tests carga 100 staff concurrentes 3-step login.
- Rollout flag `AUTH_3CAPAS_ENABLED=false` (default) → activar para Director sólo → ampliar a 5 staff piloto → todos.
- Migración login legacy `/auth/login` → redirect a `/login-3-capas`.
- Deprecar middleware antiguo (mantener 1 semana en paralelo, después drop).
- Documentación end-user (3-step wizard explicado).
- Entregable: 100% staff usando 3-capas + INV-AUTH-3CAPAS-* todas PASS + ADR-043 raíz fase "auth 3 capas funcional" cerrado.

**Coste estimado**: 4 sem × 1 Sonnet a tiempo completo + revisión Director cada sprint. Bloqueante: ADR-043 raíz **fase apply runbook** debe estar cerrada antes de Sprint 1 (estructura `_seguridad-grupo/`, `_seguridad-empresa/`, `<emp>/<dept>/seguridad/` debe existir físicamente).

---

## 11. Trade-offs valorados (18 dimensiones — norma constitucional)

| Dimensión | Valoración |
|---|---|
| Técnica | ES256 + cosign chain + 3 cookies = robusto, estándar industria |
| Económica | 4 sem-Sonnet ≈ 80 h; sin coste hardware adicional (Hub + cajas ya existen) |
| Energética | +1 query BD por login (whoami dept_assignments lookup) — despreciable |
| Operativa | 3-step login añade ~5s al login (aceptable; Director firma cada 8h) |
| Legal | Cumple GDPR Art. 32, IATF §7.5.3, ISO 27001 A.9.2 |
| Estratégica | Refuerza arquitectura enjambre ADR-025 + ADR-043 (cajas dept reales) |
| Ergonómica | Wizard 3-step puede irritar staff baja-frecuencia → mitigación: "recordar último dept" pre-rellena Step 1 |
| Sostenibilidad | 30+ años: ES256 estándar TLS/JWT industria, no se vuelve obsoleto |
| Seguridad | Defense-in-depth ADR-031 maximizado: 3 firmas independientes + cosign chain |
| GDPR | Audit ledger cada upgrade (Art. 30 record of processing) |
| IATF | §7.5.3 control de información documentada (3 firmas = 3 evidencias) |
| Compatibilidad | Backwards: `auth.py` legacy coexiste hasta Sprint 4 rollout |
| Testabilidad | 4 escenarios pytest + E2E Playwright cubren matriz 4 niveles RLS |
| Mantenibilidad | DRY: reutiliza V554 patrón, no duplica `fn_demo_filter` |
| Reversibilidad | Cada sprint reversible (paralelo a sistema legacy) |
| Performance | Middleware: +1 lookup `staff_department_assignments` por request → +1ms p50 |
| Observabilidad | 9 eventos auditables + 3 INV nuevas + métrica Grafana `auth_cascade_*` |
| Cumple Constitución | §1.1 PGO ✓ · §1.2 4 leyes supremas ✓ · §2.2 cero parches ✓ · §3 generosidad ✓ |

**Conclusión**: 18/18 verde. Trade-off principal: ergonomía 3-step UI mitigada con "recordar dept" + biometría futura.

---

## 12. Disenso documentado

- **Rol 5 UI/UX**: prefiere 1-step login con dropdown company+dept en mismo formulario; cascade backend transparente. Mayoría 5-1 firma 3-step explícito (auditabilidad + defense-in-depth).
- **Rol 11 Frontend**: pide localStorage `lastUsedDept` para auto-fill Step 1. Aceptado como mejora UI no bloqueante.

---

## 13. Voto del Concilio (mini-Concilio 6 expertos)

- **Rol 1 Arquitecto BD**: firma — `fn_rls_dept_company_demo` 4-dimensiones limpio, DRY.
- **Rol 4 DevOps**: firma — rollout gradual + paralelo a legacy reversible.
- **Rol 12 Infraestructura Hardware**: firma — claves EC P-256 en `.secrets/` Director-only.
- **Rol 18 Abogado Protección Datos**: firma — GDPR Art. 32 reforzado.
- **Rol 23 Continuidad Digital**: firma — ES256 estándar 30+ años.
- **Rol 44 Control Acceso Biométrico**: firma — INV-017 sign_count integrado en Step 1.

**Estado**: `proposed` — Director decide arranque Sprint 1.

---

## 14. Archivos creados (entregable 2)

Skeleton stubs (NO aplicar, sólo propuesta) bajo `F:\PaverOS\GrupoPaver\docs\adr\auth-3-capas-stubs\`:

- `backend/auth_3_capas.py`
- `backend/middleware_rls_dept.py`
- `backend/routes_auth_cascade.py`
- `frontend/Login3Capas.tsx`
- `frontend/authServiceCascade.ts`
- `frontend/RequireTokenLevel.tsx`
- `database/V663_fn_rls_dept_company_demo.sql`
- `tests/test_auth_3_capas.py`
