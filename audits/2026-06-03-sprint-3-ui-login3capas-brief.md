# Brief Sprint 3 UI — Login3Capas wizard (Dept → Empresa → Grupo)

**Origen**: ADR-043 auth 3 capas (2026-06-02).
**Estado**: brief técnico, Sonnet implementa post-reset Anthropic.
**Pre-requisito**: V678/V679/V680 aplicados + Sprint 2.A middleware operativo.

## 1. Objetivo

Reemplazar `Login.tsx` actual (1 capa email + password) por wizard 3 pasos:

1. **Dept**: usuario selecciona departamento → token `DEPT` válido para acceso normal operario.
2. **Empresa** (opcional): escalada con segunda verificación → token `EMPRESA` para cross-dept dentro misma empresa.
3. **Grupo** (opcional): escalada Director → token `GRUPO` para cross-empresa.

Sólo el paso 1 es obligatorio para login normal. Pasos 2 y 3 son opt-in para Director ROL47 + roles cross-functional.

## 2. Arquitectura componentes

```
src/pages/Login3Capas/
├── Login3CapasPage.tsx               # Layout wizard + state machine
├── StepDept.tsx                       # Paso 1 obligatorio
├── StepEmpresa.tsx                    # Paso 2 opcional (Director, cross-dept)
├── StepGrupo.tsx                      # Paso 3 opcional (Director only)
├── services/login3capas.ts            # API calls
├── types/login3capas.types.ts         # TypeScript interfaces
└── styles/Login3Capas.module.css
```

## 3. State machine wizard

```typescript
type LoginStep = 'dept' | 'empresa' | 'grupo' | 'success';

interface Login3CapasState {
  step: LoginStep;
  email: string;
  deptToken?: string;        // JWT capa DEPT
  empresaToken?: string;     // JWT capa EMPRESA (cosign con DEPT)
  grupoToken?: string;       // JWT capa GRUPO (cosign con EMPRESA)
  effective_token_level: 'DEPT' | 'EMPRESA' | 'GRUPO';
  user: User;
}
```

Transiciones:
- `dept → empresa` (botón "Acceder cross-dept" visible si `user.security_level >= 5`)
- `empresa → grupo` (botón "Modo Director Grupo" visible si `user.security_level >= 7`)
- Cualquier paso → `success` (cerrar wizard, redirigir a `/dashboard`)

## 4. Endpoints backend involucrados (heredados Sprint 2.A)

| Paso | Endpoint | Body | Response |
|---|---|---|---|
| 1 | `POST /api/v1/auth/login` | `{email, password, department_id}` | `{dept_token, user, effective_token_level: 'DEPT'}` |
| 2 | `POST /api/v1/auth/escalate-empresa` | `{dept_token, totp_code}` | `{empresa_token, effective_token_level: 'EMPRESA'}` |
| 3 | `POST /api/v1/auth/escalate-grupo` | `{empresa_token, totp_code, biometric_proof}` | `{grupo_token, effective_token_level: 'GRUPO'}` |

`totp_code` desde authenticator app. `biometric_proof` desde fingerprint reader (paso 3 Director only).

## 5. UI components clave (Material-UI ya en uso)

### StepDept.tsx

```tsx
<Box>
  <Typography variant="h5">Acceso PaverOS</Typography>
  <TextField label="Email" type="email" value={email} onChange={...} />
  <TextField label="Contraseña" type="password" value={password} onChange={...} />
  <Select label="Departamento" value={department_id} onChange={...}>
    {/* options desde GET /api/v1/auth/departments-available?email=... */}
  </Select>
  <Button onClick={handleLoginDept}>Entrar</Button>
  {user?.security_level >= 5 && (
    <Button variant="outlined" onClick={() => setStep('empresa')}>
      Acceder cross-dept (Empresa)
    </Button>
  )}
</Box>
```

### StepEmpresa.tsx

```tsx
<Box>
  <Typography>Escalada cross-dept dentro de tu empresa</Typography>
  <Alert severity="warning">
    Tendrás visibilidad sobre TODOS los departamentos de <b>{user.company_name}</b>.
    Esta acción queda registrada en `audit_ledger`.
  </Alert>
  <TextField label="Código TOTP" value={totp} onChange={...} maxLength={6} />
  <Button onClick={handleEscalateEmpresa}>Confirmar escalada</Button>
  {user?.security_level >= 7 && (
    <Button variant="outlined" onClick={() => setStep('grupo')}>
      Modo Director Grupo
    </Button>
  )}
</Box>
```

### StepGrupo.tsx

```tsx
<Box>
  <Typography>Acceso GRUPO (cross-empresa)</Typography>
  <Alert severity="error">
    Tendrás visibilidad sobre las 3 empresas (Paver/Relem/Fontime).
    Requiere biometric verification.
  </Alert>
  <TextField label="Código TOTP" value={totp} ... />
  <BiometricFingerprintInput onCapture={setBiometric} />
  <Button onClick={handleEscalateGrupo} disabled={!biometric || !totp}>
    Confirmar Director Grupo
  </Button>
</Box>
```

## 6. Persistencia tokens

- `dept_token` en `sessionStorage` (NO localStorage — se borra al cerrar tab).
- `empresa_token` + `grupo_token` SOLO en memoria React state (NUNCA persistido).
- Refresh: `dept_token` puede refrescarse via `POST /api/v1/auth/refresh-dept` (TTL 8h).
- `empresa_token` + `grupo_token` TTL 30 min, NO refrescables (re-escalada necesaria).

## 7. i18n keys nuevas (~25)

```yaml
# locales/es.json
auth.login3capas.title: "Acceso PaverOS"
auth.login3capas.step_dept: "Paso 1 de 3 — Departamento"
auth.login3capas.step_empresa: "Paso 2 de 3 — Empresa"
auth.login3capas.step_grupo: "Paso 3 de 3 — Grupo"
auth.login3capas.btn_dept: "Entrar"
auth.login3capas.btn_empresa: "Acceder cross-dept"
auth.login3capas.btn_grupo: "Modo Director Grupo"
auth.login3capas.warn_empresa: "Tendrás visibilidad sobre TODOS los departamentos de {{company_name}}"
auth.login3capas.warn_grupo: "Tendrás visibilidad sobre las 3 empresas. Requiere biometric."
auth.login3capas.field_email: "Email"
auth.login3capas.field_password: "Contraseña"
auth.login3capas.field_dept: "Departamento"
auth.login3capas.field_totp: "Código TOTP"
# ... + catalan + portugues + ingles equivalents
```

## 8. Tests Cypress E2E

```typescript
// cypress/e2e/login3capas.cy.ts
describe('Login3Capas wizard', () => {
  it('operario normal accede solo paso 1', () => {
    cy.visit('/login');
    cy.get('[data-testid=email]').type('operario@paver.es');
    cy.get('[data-testid=password]').type('test123');
    cy.get('[data-testid=department]').select('Mantenimiento');
    cy.get('[data-testid=btn-dept]').click();
    cy.url().should('include', '/dashboard');
    cy.get('[data-testid=btn-empresa]').should('not.exist');
  });

  it('jefe dept ve botón Empresa pero no Grupo', () => {
    // login con security_level=5
    cy.get('[data-testid=btn-empresa]').should('be.visible');
    cy.get('[data-testid=btn-grupo]').should('not.exist');
  });

  it('Director cumplimenta 3 capas con biometric', () => {
    // login Director ROL47 level 7
    // paso 1 -> paso 2 (TOTP) -> paso 3 (biometric mock)
    // verify cookies/storage: solo dept_token persistido
  });

  it('audit_ledger registra cada escalada', () => {
    // ... mockear backend para asserting POST /api/v1/auth/escalate-*
  });
});
```

## 9. Estimación

| Tarea | Horas |
|---|---|
| 3 componentes Step + wizard parent | 5h |
| Services API (3 endpoints) | 1h |
| State machine + persistence | 1.5h |
| BiometricFingerprintInput (WebAuthn) | 3h |
| i18n keys × 4 idiomas | 1h |
| Cypress E2E (4 escenarios) | 3h |
| Documentación + screenshots | 0.5h |
| **Total** | **15h** |

## 10. Concilio firmas

6-0: Rol 3 (Cyber) + Rol 11 (Frontend) + Rol 18 (GDPR) + Rol 19 (QA) + Rol 38 (ISO 25010) + Rol 44 (Biometría).

## 11. Referencias

- ADR-043 reorganización GrupoPaver + auth 3 capas
- `audits/2026-06-02-sprint-2a-middleware-session-context-dept.md`
- `Normas/04-Seguridad-Compliance/claude_code_sin_admin_separation_of_duties.md`
