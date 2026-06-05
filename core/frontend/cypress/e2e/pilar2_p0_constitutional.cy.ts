/**
 * cypress/e2e/pilar2_p0_constitutional.cy.ts
 *
 * Sprint Sonnet Z05 — Pilar 2 Zero-Typing P0 Constitutional
 * Verifica que las 3 violaciones §1.1 staff↔caja↔cupula (Constitucion PaverOS)
 * + 1 P0 quality (ISO 45001) usan los componentes correctos en lugar de
 * text libre.
 *
 * Componentes esperados:
 *   - <StaffSelect>          (Z01) — staff_id/assignedTo
 *   - <MasterDataSelect>     (Z01) — phase_type_id, scope_id
 *   - <VoiceInputField>      (Z02) — description ISO 45001
 *
 * Estos tests usan data-testid asignado en el refactor + mocks API ligeros.
 *
 * Ejecutar:
 *   pnpm cypress run --spec cypress/e2e/pilar2_p0_constitutional.cy.ts
 *
 * Dependencias: StaffSelect, MasterDataSelect, VoiceInputField (paralelos
 * Z01/Z02). Si aun no existen, los tests fallaran con import error — esperado.
 */

describe('Pilar 2 Zero-Typing — P0 Constitutional violations', () => {
  beforeEach(() => {
    // Sesion valida estandar
    cy.intercept('GET', '/api/v1/auth/me', {
      statusCode: 200,
      body: {
        user_id: 'user-test',
        staff_id: 'staff-test',
        email: 'tester@paver.es',
        security_level: 5,
        roles: ['admin'],
        company_id: 'company-test',
        department_id: 'dept-test',
      },
    }).as('authMe')

    cy.intercept('GET', '/api/v1/auth/system-mode', {
      statusCode: 200,
      body: { mode: 'NORMAL' },
    }).as('systemMode')

    // Mocks master data (StaffSelect / MasterDataSelect)
    cy.intercept('GET', '/api/v1/staff*', {
      statusCode: 200,
      body: [
        { id: 'staff-uuid-1', name: 'Juan Tecnico', role: 'maintenance', department_id: 'dept-mnt' },
        { id: 'staff-uuid-2', name: 'Maria Operaria', role: 'operator', department_id: 'dept-prod' },
      ],
    }).as('staffList')

    cy.intercept('GET', '/api/v1/master-data/phase_types*', {
      statusCode: 200,
      body: [{ id: 'phase-1', name: 'Programacion Torno' }, { id: 'phase-2', name: 'Fresado CNC' }],
    }).as('phaseTypes')

    cy.intercept('GET', '/api/v1/master-data/work_cells*', {
      statusCode: 200,
      body: [{ id: 'wc-1', name: 'Celula A' }, { id: 'wc-2', name: 'Celula B' }],
    }).as('workCells')
  })

  it('gmao assigned to uses StaffSelect not text libre', () => {
    cy.intercept('GET', '/api/v2/maintenance-kanban/**', { statusCode: 200, body: [] }).as('gmaoBoard')
    cy.visit('/gmao')
    // Abrir formulario nueva programacion (boton Plus)
    cy.contains('button', /Nueva|New|Programa/i).first().click({ force: true })
    // Verifica que existe el data-testid del componente StaffSelect
    cy.get('[data-testid="gmao-assigned-to"]').should('exist')
    // Verifica que NO existe un <input> raw con placeholder de tecnico
    cy.get('[data-testid="gmao-assigned-to"]')
      .find('input[type="text"]')
      .should('not.have.attr', 'placeholder', 'Nombre del técnico')
  })

  it('rrhh assigning uses StaffSelect', () => {
    cy.intercept('GET', '/api/v1/rrhh/staff-assignments*', { statusCode: 200, body: [] }).as('assignList')
    cy.visit('/rrhh#asignaciones')
    cy.contains('button', /Nueva asignación|Plus/i).first().click({ force: true })
    cy.get('[data-testid="rrhh-staff-assign"]').should('exist')
    cy.get('[data-testid="rrhh-scope-id"]').should('exist')
  })

  it('rrhh phase type uses MasterDataSelect', () => {
    cy.intercept('GET', '/api/v1/rrhh/iluo-qualifications*', { statusCode: 200, body: [] }).as('iluoList')
    cy.intercept('GET', '/api/v1/staff/*', {
      statusCode: 200,
      body: { id: 'staff-uuid-1', first_name: 'Juan', last_name: 'Tecnico', nombre_completo: 'Juan Tecnico', email: 't@paver.es' },
    })
    cy.visit('/rrhh/operator/staff-uuid-1')
    cy.contains('button', /Certificar fase/i).click({ force: true })
    cy.get('[data-testid="rrhh-phase-type"]').should('exist')
    // No debe haber input text libre con "UUID del tipo de fase"
    cy.contains('UUID del tipo de fase').should('not.exist')
  })

  it('incident description uses VoiceInputField', () => {
    cy.intercept('GET', '/api/v1/manufacturing-orders*', { statusCode: 200, body: [] }).as('ofs')
    cy.visit('/incidents')
    cy.contains('button', /Nueva incidencia|Nuevo|Plus/i).first().click({ force: true })
    cy.get('[data-testid="incident-description"]').should('exist')
    // Operario ISO 45001 debe poder dictar — verificar boton mic existe dentro del wrapper
    cy.get('[data-testid="incident-description"]')
      .find('button[aria-label*="mic" i],[aria-label*="voz" i],[aria-label*="voice" i]')
      .should('exist')
  })
})
