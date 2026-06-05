/**
 * cypress/e2e/login3capas.cy.ts — Sprint 3 UI Login3Capas E2E
 *
 * Cubre los 4 escenarios del brief:
 *   1. Operario normal (L1): solo paso 1, sin botones de escalada.
 *   2. Jefe dept (L5): boton EMPRESA visible, GRUPO oculto.
 *   3. Director (L7): wizard completo DEPT -> EMPRESA -> GRUPO con biometric mock.
 *   4. Audit ledger: cada escalada hace POST a su endpoint /escalate-*.
 *
 * Backend mockeado con cy.intercept(); NO se requiere backend real ni BD.
 *
 * NOTA: el codebase original usa Playwright (tests/e2e/). Este sprint introduce
 * Cypress segun el brief (parte de la migracion gradual). Para ejecutar:
 *   npm install --save-dev cypress
 *   npx cypress run --spec "cypress/e2e/login3capas.cy.ts"
 */

interface UsersFixture {
  operario: { email: string; password: string; department_id: string; user: Record<string, unknown> }
  jefeDept: { email: string; password: string; department_id: string; user: Record<string, unknown> }
  director: { email: string; password: string; department_id: string; user: Record<string, unknown> }
  departments: Array<{ id: string; code: string; name: string; is_primary: boolean }>
}

describe('Login3Capas wizard', () => {
  let fixtures: UsersFixture

  before(() => {
    cy.fixture<UsersFixture>('users.json').then(data => {
      fixtures = data
    })
  })

  beforeEach(() => {
    // Mock comun: /auth/me devuelve 401 (no hay sesion previa)
    cy.intercept('GET', '/api/v1/auth/me', { statusCode: 401, body: { detail: 'No session' } }).as('authMe')
    // Mock system-mode (algunos componentes lo consultan)
    cy.intercept('GET', '/api/v1/auth/system-mode', { statusCode: 200, body: { mode: 'NORMAL' } }).as('systemMode')
  })

  // ---------------------------------------------------------------------------
  // Test 1: operario normal accede solo paso 1, sin botones de escalada
  // ---------------------------------------------------------------------------
  it('operario normal (L1) accede solo paso 1 sin botones de escalada', () => {
    // Mock departments-available para operario
    cy.intercept('GET', '/api/v1/auth/departments-available*', {
      statusCode: 200,
      body: {
        email: fixtures.operario.email,
        departments: [fixtures.departments[0]],
      },
    }).as('depts')

    // Mock login con user L1
    cy.intercept('POST', '/api/v1/auth/login', {
      statusCode: 200,
      body: {
        dept_token: 'mock.dept.jwt.l1',
        user: fixtures.operario.user,
        effective_token_level: 'DEPT',
        expires_in: 28800,
      },
    }).as('loginDept')

    cy.visit('/login3capas')

    cy.get('[data-testid=step-dept]').should('be.visible')
    cy.get('[data-testid=email]').type(fixtures.operario.email)
    cy.wait('@depts')
    cy.get('[data-testid=password]').type(fixtures.operario.password)
    cy.get('[data-testid=department]').should('not.be.disabled')
    cy.get('[data-testid=department]').select(fixtures.operario.department_id)

    cy.get('[data-testid=btn-dept]').click()
    cy.wait('@loginDept').its('request.body').should('deep.include', {
      email: fixtures.operario.email,
      password: fixtures.operario.password,
      department_id: fixtures.operario.department_id,
    })

    // Tras login: NO debe verse boton EMPRESA ni GRUPO (security_level=1)
    cy.get('[data-testid=dept-success-actions]').should('be.visible')
    cy.get('[data-testid=btn-continue-dept]').should('be.visible')
    cy.get('[data-testid=btn-empresa]').should('not.exist')
    cy.get('[data-testid=btn-grupo-from-dept]').should('not.exist')

    // dept_token debe estar en sessionStorage (NUNCA localStorage)
    cy.window().then(win => {
      expect(win.sessionStorage.getItem('paver_dept_token')).to.eq('mock.dept.jwt.l1')
      expect(win.localStorage.getItem('paver_dept_token')).to.be.null
    })
  })

  // ---------------------------------------------------------------------------
  // Test 2: jefe dept (L5) ve boton Empresa pero NO Grupo
  // ---------------------------------------------------------------------------
  it('jefe dept (L5) ve boton EMPRESA pero NO GRUPO', () => {
    cy.intercept('GET', '/api/v1/auth/departments-available*', {
      statusCode: 200,
      body: { email: fixtures.jefeDept.email, departments: fixtures.departments },
    }).as('depts')

    cy.intercept('POST', '/api/v1/auth/login', {
      statusCode: 200,
      body: {
        dept_token: 'mock.dept.jwt.l5',
        user: fixtures.jefeDept.user,
        effective_token_level: 'DEPT',
        expires_in: 28800,
      },
    }).as('loginDept')

    cy.visit('/login3capas')

    cy.get('[data-testid=email]').type(fixtures.jefeDept.email)
    cy.wait('@depts')
    cy.get('[data-testid=password]').type(fixtures.jefeDept.password)
    cy.get('[data-testid=department]').select(fixtures.jefeDept.department_id)
    cy.get('[data-testid=btn-dept]').click()
    cy.wait('@loginDept')

    cy.get('[data-testid=btn-empresa]').should('be.visible')
    cy.get('[data-testid=btn-grupo-from-dept]').should('not.exist')
  })

  // ---------------------------------------------------------------------------
  // Test 3: Director (L7) cumplimenta 3 capas con biometric mock
  // ---------------------------------------------------------------------------
  it('Director (L7) completa wizard DEPT -> EMPRESA -> GRUPO con biometric', () => {
    cy.intercept('GET', '/api/v1/auth/departments-available*', {
      statusCode: 200,
      body: { email: fixtures.director.email, departments: fixtures.departments },
    }).as('depts')

    cy.intercept('POST', '/api/v1/auth/login', {
      statusCode: 200,
      body: {
        dept_token: 'mock.dept.jwt.director',
        user: fixtures.director.user,
        effective_token_level: 'DEPT',
        expires_in: 28800,
      },
    }).as('loginDept')

    cy.intercept('POST', '/api/v1/auth/escalate-empresa', {
      statusCode: 200,
      body: {
        empresa_token: 'mock.empresa.jwt.director',
        effective_token_level: 'EMPRESA',
        expires_in: 1800,
      },
    }).as('escalateEmpresa')

    cy.intercept('POST', '/api/v1/auth/escalate-grupo', {
      statusCode: 200,
      body: {
        grupo_token: 'mock.grupo.jwt.director',
        effective_token_level: 'GRUPO',
        expires_in: 1800,
      },
    }).as('escalateGrupo')

    cy.visit('/login3capas')

    // ---- Paso 1: DEPT ----
    cy.get('[data-testid=email]').type(fixtures.director.email)
    cy.wait('@depts')
    cy.get('[data-testid=password]').type(fixtures.director.password)
    cy.get('[data-testid=department]').select(fixtures.director.department_id)
    cy.get('[data-testid=btn-dept]').click()
    cy.wait('@loginDept')

    cy.get('[data-testid=btn-empresa]').should('be.visible').click()

    // ---- Paso 2: EMPRESA ----
    cy.get('[data-testid=step-empresa]').should('be.visible')
    cy.get('[data-testid=warn-empresa]').should('contain', fixtures.director.user.company_name as string)
    cy.get('[data-testid=totp-empresa]').type('123456')
    cy.get('[data-testid=btn-confirm-empresa]').click()
    cy.wait('@escalateEmpresa').its('request.body').should('deep.include', {
      dept_token: 'mock.dept.jwt.director',
      totp_code: '123456',
    })

    cy.get('[data-testid=empresa-escalated-banner]').should('be.visible')
    cy.get('[data-testid=btn-grupo]').should('be.visible').click()

    // ---- Paso 3: GRUPO ----
    cy.get('[data-testid=step-grupo]').should('be.visible')
    cy.get('[data-testid=warn-grupo]').should('be.visible')
    cy.get('[data-testid=totp-grupo]').type('654321')

    // Biometric: usar dev-mock (WebAuthn no esta disponible en Cypress headless reliably)
    cy.get('[data-testid=biometric-grupo-dev-mock]').click()
    cy.get('[data-testid=biometric-grupo-captured]').should('be.visible')

    cy.get('[data-testid=btn-confirm-grupo]').click()
    cy.wait('@escalateGrupo').then(interception => {
      expect(interception.request.body).to.have.property('empresa_token', 'mock.empresa.jwt.director')
      expect(interception.request.body).to.have.property('totp_code', '654321')
      expect(interception.request.body.biometric_proof).to.have.property('method', 'fallback-mock')
    })

    cy.get('[data-testid=grupo-escalated-banner]').should('be.visible')

    // Verify storage: solo dept_token en sessionStorage. empresa/grupo SOLO en memoria React.
    cy.window().then(win => {
      expect(win.sessionStorage.getItem('paver_dept_token')).to.eq('mock.dept.jwt.director')
      // empresa/grupo NUNCA persistidos
      const allSession = Object.keys(win.sessionStorage)
      expect(allSession.some(k => k.toLowerCase().includes('empresa'))).to.be.false
      expect(allSession.some(k => k.toLowerCase().includes('grupo'))).to.be.false
      const allLocal = Object.keys(win.localStorage)
      expect(allLocal.some(k => k.toLowerCase().includes('empresa'))).to.be.false
      expect(allLocal.some(k => k.toLowerCase().includes('grupo'))).to.be.false
    })
  })

  // ---------------------------------------------------------------------------
  // Test 4: audit_ledger - cada escalada hace POST a su endpoint
  // ---------------------------------------------------------------------------
  it('audit_ledger registra cada escalada (intercepts on escalate-* endpoints)', () => {
    cy.intercept('GET', '/api/v1/auth/departments-available*', {
      statusCode: 200,
      body: { email: fixtures.director.email, departments: fixtures.departments },
    }).as('depts')
    cy.intercept('POST', '/api/v1/auth/login', {
      statusCode: 200,
      body: {
        dept_token: 'mock.dept.audit',
        user: fixtures.director.user,
        effective_token_level: 'DEPT',
        expires_in: 28800,
      },
    }).as('loginDept')
    cy.intercept('POST', '/api/v1/auth/escalate-empresa', req => {
      // Assert: cada peticion contiene dept_token + totp_code (auditable)
      expect(req.body).to.have.property('dept_token')
      expect(req.body).to.have.property('totp_code')
      req.reply({
        statusCode: 200,
        body: {
          empresa_token: 'mock.empresa.audit',
          effective_token_level: 'EMPRESA',
          expires_in: 1800,
        },
      })
    }).as('escalateEmpresa')

    cy.visit('/login3capas')
    cy.get('[data-testid=email]').type(fixtures.director.email)
    cy.wait('@depts')
    cy.get('[data-testid=password]').type(fixtures.director.password)
    cy.get('[data-testid=department]').select(fixtures.director.department_id)
    cy.get('[data-testid=btn-dept]').click()
    cy.wait('@loginDept')
    cy.get('[data-testid=btn-empresa]').click()
    cy.get('[data-testid=totp-empresa]').type('111222')
    cy.get('[data-testid=btn-confirm-empresa]').click()

    // El intercept ya verifico el shape. Aqui simplemente confirmamos que se llamo.
    cy.wait('@escalateEmpresa').its('response.statusCode').should('eq', 200)
  })
})
