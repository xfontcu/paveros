/**
 * cypress/e2e/pilar2_p0_quality.cy.ts — Pilar 2 Zero-Typing P0 Quality forms
 *
 * Sprint P0 — Sonnet Z04 (2026-06-03)
 * Verifica que los 4 campos de texto libre identificados en audit Pilar 2
 * (Sonnet YY) han sido reemplazados por wrappers Zero-Typing:
 *   - OrderInspectionModal.tsx:183 dimension_name -> <MasterDataSelect endpoint="quality_dimensions">
 *   - IncomingQuality.tsx:291 material_type -> <MasterDataSelect endpoint="material_types">
 *   - IncomingQuality.tsx:292 lot_number -> <QRScanField allowManualInput={false}>
 *   - IncomingQuality.tsx:307 notes -> <VoiceInputField language="es" rows={4}>
 *
 * Constitucional: feedback_zero_typing_constitutional (Director 2026-05-16)
 *
 * NOTA coordinacion: Wrappers MasterDataSelect/QRScanField/VoiceInputField
 * son creados en paralelo por Sonnet Z01/Z02. Si los data-testid no existen
 * todavia, los tests fallaran con expected behaviour hasta que Z01/Z02 mergen.
 */

describe('Pilar 2 Zero-Typing — P0 Quality forms', () => {
  beforeEach(() => {
    // Sesion valida
    cy.intercept('GET', '/api/v1/auth/me', {
      statusCode: 200,
      body: {
        user_id: 'user-test',
        staff_id: 'staff-test',
        email: 'tester@paver.es',
        security_level: 5,
        roles: ['admin', 'quality'],
        company_id: 'company-test',
        department_id: 'dept-quality',
      },
    }).as('authMe')

    cy.intercept('GET', '/api/v1/auth/system-mode', {
      statusCode: 200,
      body: { mode: 'NORMAL' },
    }).as('systemMode')

    // Mock master tables (Pilar 2)
    cy.intercept('GET', '/api/v1/master-data/quality_dimensions*', {
      statusCode: 200,
      body: {
        items: [
          { id: 'qd-1', value: 'Diametro exterior', label: 'Diametro exterior' },
          { id: 'qd-2', value: 'Altura troquel', label: 'Altura troquel' },
          { id: 'qd-3', value: 'Planitud cara A', label: 'Planitud cara A' },
        ],
      },
    }).as('qualityDimensions')

    cy.intercept('GET', '/api/v1/master-data/material_types*', {
      statusCode: 200,
      body: {
        items: [
          { id: 'mt-1', value: 'Acero 1.2363', label: 'Acero 1.2363 (A2)' },
          { id: 'mt-2', value: 'Acero K340', label: 'Acero K340' },
          { id: 'mt-3', value: 'Bronce CuSn8', label: 'Bronce CuSn8' },
        ],
      },
    }).as('materialTypes')

    // Mock KPIs / list IncomingQuality
    cy.intercept('GET', '/api/v1/quality/incoming/dashboard', {
      statusCode: 200,
      body: { kpis: { total: 0, accepted: 0, rejected: 0, conditional: 0, acceptance_rate_pct: 0 } },
    }).as('iqDashboard')

    cy.intercept('GET', '/api/v1/quality/incoming/*', {
      statusCode: 200,
      body: { items: [] },
    }).as('iqList')

    // Mock QR decode endpoint
    cy.intercept('POST', '/api/v1/qr/decode', {
      statusCode: 200,
      body: { value: 'LOT-2026-06-03-0001', type: 'lot' },
    }).as('qrDecode')
  })

  // ---------------------------------------------------------------------------
  // Test 1: IncomingQuality form has Zero-Typing wrappers (no text libre)
  // ---------------------------------------------------------------------------
  it('IncomingQuality create modal uses MasterDataSelect + QRScanField + VoiceInputField', () => {
    cy.visit('/quality/incoming')
    cy.wait(['@iqDashboard', '@iqList'])

    // Abrir modal "Nueva Inspeccion"
    cy.contains('button', /Nueva|Inspeccion|New/i).first().click()

    // material_type debe ser dropdown (MasterDataSelect) — NO un <input type="text">
    cy.get('[data-testid="incoming-quality-material-type"]').should('exist')
    cy.get('[data-testid="incoming-quality-material-type"] input[type="text"]').should('not.exist')

    // lot_number debe ser QRScanField — sin manual input
    cy.get('[data-testid="incoming-quality-lot-number"]').should('exist')
    cy.get('[data-testid="incoming-quality-lot-number"] input[type="text"]').should('not.exist')

    // notes debe ser VoiceInputField (textarea readonly + mic) — operario no teclea
    cy.get('[data-testid="incoming-quality-notes"]').should('exist')
    cy.get('[data-testid="incoming-quality-notes"] textarea:not([readonly])').should('not.exist')
  })

  // ---------------------------------------------------------------------------
  // Test 2: OrderInspectionModal dimension_name usa MasterDataSelect
  // ---------------------------------------------------------------------------
  it('OrderInspectionModal new measurement row uses MasterDataSelect for dimension_name', () => {
    // Mock OF + linea con inspeccion creada
    cy.intercept('GET', '/api/v1/manufacturing-orders/*/lines/*/inspection*', {
      statusCode: 200,
      body: {
        id: 'rep-1',
        report_number: 'REP-2026-001',
        status: 'open',
        measurements: [],
      },
    }).as('inspection')

    cy.visit('/manufacturing/of-1/lines/line-1/inspection')
    cy.wait('@inspection')

    // Anadir nueva fila de medicion
    cy.contains('button', /Anadir|Add|dimension/i).first().click()

    // dimension_name debe ser MasterDataSelect (no <input type="text">)
    cy.get('[data-testid="inspection-dimension-name-0"]').should('exist')
    cy.get('[data-testid="inspection-dimension-name-0"] input[type="text"]').should('not.exist')

    // Endpoint quality_dimensions debe haber sido invocado
    cy.wait('@qualityDimensions')
  })

  // ---------------------------------------------------------------------------
  // Test 3: grep negativo — no quedan inputs text-libre en estos forms
  // ---------------------------------------------------------------------------
  it('IncomingQuality form has zero <input type="text"> in create modal', () => {
    cy.visit('/quality/incoming')
    cy.wait(['@iqDashboard', '@iqList'])
    cy.contains('button', /Nueva|Inspeccion|New/i).first().click()

    // Modal abierto: contar inputs text libre dentro del modal
    cy.get('.bg-gray-900.rounded-2xl').within(() => {
      // Solo deben quedar inputs type="number" (cantidades) y selects (inspection_type/result)
      cy.get('input[type="text"]').should('have.length', 0)
      cy.get('input:not([type="number"]):not([type])').should('have.length', 0)
    })
  })
})
