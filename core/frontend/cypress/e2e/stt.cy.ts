/**
 * cypress/e2e/stt.cy.ts — UI STT (Speech-to-Text) V710 E2E
 *
 * Mocks 100% — no requiere backend.
 * Cubre: render Upload tab, reject > 5MB, empty list, filter por DONE.
 *
 * Ejecutar (cuando backend up):
 *   pnpm cypress run --spec cypress/e2e/stt.cy.ts
 */

describe('STT page', () => {
  beforeEach(() => {
    // Sesion valida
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
  })

  // ---------------------------------------------------------------------------
  // Test 1: render STT page con tab Upload activo
  // ---------------------------------------------------------------------------
  it('should display STT page with upload tab', () => {
    cy.intercept('GET', '/api/v1/stt/*', { statusCode: 200, body: [] }).as('list')

    cy.visit('/stt')
    cy.get('[data-testid="stt-page"]').should('be.visible')
    cy.get('[data-testid="stt-tabs"]').should('be.visible')
    cy.get('[data-testid="stt-upload-dragger"]').should('be.visible')
    cy.get('[data-testid="stt-upload-button"]').should('be.visible')
  })

  // ---------------------------------------------------------------------------
  // Test 2: rechazo archivo > 5MB en cliente
  // ---------------------------------------------------------------------------
  it('should reject file > 5MB', () => {
    cy.intercept('GET', '/api/v1/stt/*', { statusCode: 200, body: [] }).as('list')
    cy.intercept('POST', '/api/v1/stt/upload', (req) => {
      // No deberia llegar aqui — validacion cliente debe bloquear.
      req.reply({ statusCode: 500, body: { detail: 'should not reach backend' } })
    }).as('upload')

    cy.visit('/stt')

    // Generar archivo 6MB (excede los 5MB)
    const bigFile = new Uint8Array(6 * 1024 * 1024)
    cy.get('input[type="file"]').selectFile(
      {
        contents: Cypress.Buffer.from(bigFile),
        fileName: 'big.wav',
        mimeType: 'audio/wav',
      },
      { force: true }
    )

    cy.get('[data-testid="stt-upload-error"]').should('be.visible')
    // El POST no se ejecuto (validacion cliente)
    cy.get('@upload.all').should('have.length', 0)
  })

  // ---------------------------------------------------------------------------
  // Test 3: lista vacia muestra empty state
  // ---------------------------------------------------------------------------
  it('should show recent list with empty state', () => {
    cy.intercept('GET', '/api/v1/stt/*', { statusCode: 200, body: [] }).as('list')

    cy.visit('/stt')

    // Click tab Recent
    cy.contains('.ant-tabs-tab', /Audios|Àudios|Áudios/).click()
    cy.wait('@list')

    // Empty state visible
    cy.get('[data-testid="stt-recent-table"]').should('be.visible')
    cy.get('.ant-empty').should('be.visible')
  })

  // ---------------------------------------------------------------------------
  // Test 4: filtra por status DONE -> backend recibe query con status=DONE
  // ---------------------------------------------------------------------------
  it('should filter list by status DONE', () => {
    const doneItem = {
      audio_id: 1,
      smart_code: 'STT-20260603-000001',
      recorded_at: '2026-06-03T10:00:00Z',
      transcript: 'hola test',
      confidence: 0.95,
      processing_status: 'DONE',
    }

    cy.intercept('GET', /\/api\/v1\/stt\/(\?.*)?$/, (req) => {
      const url = new URL(req.url, 'http://localhost')
      const status = url.searchParams.get('status')
      req.reply({
        statusCode: 200,
        body: status === 'DONE' ? [doneItem] : [],
      })
    }).as('list')

    cy.visit('/stt')
    cy.contains('.ant-tabs-tab', /Audios|Àudios|Áudios/).click()
    cy.wait('@list')

    cy.get('[data-testid="stt-status-filter"]').click()
    cy.get('.ant-select-item-option').contains(/Completado|Completat|Completed|Concluído/).click()
    cy.wait('@list')

    cy.contains('STT-20260603-000001').should('be.visible')
  })
})
