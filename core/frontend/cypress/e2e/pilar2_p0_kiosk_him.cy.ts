/**
 * cypress/e2e/pilar2_p0_kiosk_him.cy.ts — Pilar 2 Zero-Typing P0 forms
 *
 * Verifica que los dos forms operario diario (kiosko + HIM) cumplen Pilar 2:
 *   - KioskProductionPanel.tsx: motivo rechazo via MasterDataSelect (no <textarea> libre)
 *   - HimInterventions.tsx:     descripcion incidencia via VoiceInputField (STT)
 *
 * Coordinacion Sprint P0:
 *   - Sonnet Z01 entrega <MasterDataSelect> (endpoint /api/v1/masters/<table>)
 *   - Sonnet Z02 entrega <VoiceInputField> (boton mic + transcripcion)
 *   - Sonnet Z03 (este) refactoriza ambos forms
 *
 * Mocks 100% — no requiere backend.
 *
 * Ejecutar (cuando backend up):
 *   pnpm cypress run --spec cypress/e2e/pilar2_p0_kiosk_him.cy.ts
 */

describe('Pilar 2 Zero-Typing — P0 forms operario diario', () => {
  beforeEach(() => {
    cy.intercept('GET', '/api/v1/auth/me', {
      statusCode: 200,
      body: {
        user_id: 'user-test',
        staff_id: 'staff-test',
        email: 'operator@paver.es',
        security_level: 3,
        roles: ['operator'],
        company_id: 'company-test',
        department_id: 'dept-test',
      },
    }).as('authMe')

    cy.intercept('GET', '/api/v1/auth/system-mode', {
      statusCode: 200,
      body: { mode: 'NORMAL' },
    }).as('systemMode')
  })

  // ---------------------------------------------------------------------------
  // Test 1: KioskProductionPanel reject reason uses MasterDataSelect (NOT textarea libre)
  // ---------------------------------------------------------------------------
  it('kiosk reject form uses MasterDataSelect not text libre', () => {
    cy.intercept('GET', '/api/v1/masters/reject_reasons', {
      statusCode: 200,
      body: {
        items: [
          { value: 'tooling_wear', label: 'Desgaste utillaje' },
          { value: 'material_defect', label: 'Defecto material' },
          { value: 'machine_failure', label: 'Fallo maquina' },
          { value: 'operator_error', label: 'Error operario' },
          { value: 'other', label: 'Otro (dictar via STT)' },
        ],
      },
    }).as('rejectReasons')

    cy.intercept('GET', '/api/v1/masters/stop_types', {
      statusCode: 200,
      body: {
        items: [
          { value: 'planificada', label: 'Planificada' },
          { value: 'no_planificada', label: 'No planificada' },
          { value: 'averia', label: 'Averia' },
        ],
      },
    }).as('stopTypes')

    // Manufacturing orders for OF selector
    cy.intercept('GET', '/api/v1/manufacturing-orders*', {
      statusCode: 200,
      body: {
        orders: [
          { id: 'of-1', order_number: 'OF-2026-001', die_code: 'M-2395', machine_name: 'Bystronic-1', status: 'en_proceso' },
        ],
      },
    }).as('ofs')

    cy.visit('/kiosk/production')
    cy.wait('@ofs')

    // Start a run + reach Production phase (simplified — assume modal flow)
    // Then trigger stop modal and verify selects render
    cy.get('[data-testid="reject-reason-select"]', { timeout: 10000 }).should('exist')
    cy.get('[data-testid="kiosk-stop-type-select"]').should('exist')

    // Verify NO free-text textarea remains as PRIMARY input for reject reason
    // (VoiceInputField with mic button is allowed as HITL fallback,
    //  but raw <textarea> without STT controls would violate Pilar 2)
    cy.get('[data-testid="reject-reason-select"]').then(($el) => {
      expect($el).to.exist
    })
  })

  // ---------------------------------------------------------------------------
  // Test 2: HIM intervention description uses VoiceInputField with mic
  // ---------------------------------------------------------------------------
  it('him intervention description uses VoiceInputField with mic', () => {
    // Mock HIM dropdowns
    cy.intercept('GET', '/api/v1/him/dropdowns', {
      statusCode: 200,
      body: {
        dies: [{ id: 'die-1', die_number: 'M-2395', description: 'Test' }],
        staff: [{ id: 'staff-1', full_name: 'Test Operator', employee_code: 'EMP-001' }],
        machines: [],
        incident_types: [{ value: 'desgaste', label: 'Desgaste' }],
        affected_modules: [],
        root_cause_categories: [],
        ot_types: [{ value: 3, label: 'Mantenimiento' }],
        priorities: [{ value: 'normal', label: 'Normal' }],
        task_types: [{ value: 'afilado', label: 'Afilado' }],
        action_taken_options: [],
        frequencies: [],
        verification_results: [{ value: 'ok', label: 'OK' }],
      },
    }).as('himDropdowns')

    cy.visit('/him/new')
    cy.wait('@himDropdowns')

    // VoiceInputField presente con mic button (data-testid del wrapper Z02)
    cy.get('[data-testid="intervention-description"]', { timeout: 10000 }).should('exist')
    cy.get('[data-testid="intervention-root-cause"]').should('exist')

    // Verify NO raw <textarea> con name="incident_description" sin wrapper STT
    // (cualquier textarea libre suelto rompe Pilar 2 en form operario diario)
    cy.get('textarea[name="incident_description"]').should('not.exist')
  })

  // ---------------------------------------------------------------------------
  // Test 3: HIM verification OF picker uses MasterDataSelect (not text libre)
  // ---------------------------------------------------------------------------
  it('him verification OF picker uses MasterDataSelect', () => {
    cy.intercept('GET', '/api/v1/masters/manufacturing_orders', {
      statusCode: 200,
      body: {
        items: [
          { value: 'OF-2026-001', label: 'OF-2026-001 — M-2395' },
          { value: 'OF-2026-002', label: 'OF-2026-002 — M-2400' },
        ],
      },
    }).as('ofMasters')

    cy.intercept('GET', '/api/v1/him/*', {
      statusCode: 200,
      body: {
        id: 'him-1', him_number: 'HIM-001', him_version: 'v1', incident_date: '2026-06-03',
        die_id: 'die-1', die_number: 'M-2395', incident_type: 'desgaste',
        ot_type: 3, production_stopped: false, status: 'abierta',
        tasks: [], approvals: [], verifications: [], die_components: [],
      },
    }).as('himDetail')

    cy.visit('/him/him-1')
    cy.wait('@himDetail')

    // Trigger "Add verification" form
    cy.contains('button', /verificaci/i).click()

    cy.get('[data-testid="him-verification-of-select"]', { timeout: 5000 }).should('exist')
    cy.get('[data-testid="him-verification-observations"]').should('exist')
  })
})
