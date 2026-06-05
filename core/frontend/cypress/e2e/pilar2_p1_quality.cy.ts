/**
 * cypress/e2e/pilar2_p1_quality.cy.ts — Pilar 2 Zero-Typing P1 Quality forms
 *
 * Sprint P1-B — Sonnet (2026-06-03)
 * Verifica que los campos de texto libre en AmfeList y ApprovalDashboard
 * han sido reemplazados (o marcados EXEMPT) segun audit Pilar 2:
 *
 *   - AmfeList.tsx searchQuery -> EXEMPT (buscador, marca data-zero-typing-exempt)
 *   - ApprovalDashboard.tsx rejectReason -> MasterDataSelect(approval_reject_reasons)
 *                                          + VoiceInputField (detalle)
 *   - ApprovalDashboard.tsx modifyNotes  -> VoiceInputField
 *   - ApprovalDashboard.tsx commentText  -> VoiceInputField
 *
 * Constitucional: feedback_zero_typing_constitutional (Director 2026-05-16).
 */

describe('Pilar 2 Zero-Typing — P1 Quality / Approval forms', () => {
  beforeEach(() => {
    cy.intercept('GET', '/api/v1/auth/me', {
      statusCode: 200,
      body: {
        user_id: 'user-test',
        staff_id: 'staff-test',
        email: 'tester@paver.es',
        security_level: 5,
        roles: ['admin', 'quality', 'management'],
        company_id: 'company-test',
        department_id: 'dept-quality',
      },
    }).as('authMe')

    cy.intercept('GET', '/api/v1/auth/system-mode', {
      statusCode: 200,
      body: { mode: 'NORMAL' },
    }).as('systemMode')

    // ---- AmfeList list endpoint ----
    cy.intercept('GET', '/api/v1/quality/amfe*', {
      statusCode: 200,
      body: {
        items: [
          {
            id: 'amfe-1',
            amfe_code: 'AMFE-2026-001',
            title: 'FMEA Troquel T-1234',
            amfe_type: 'proceso',
            status: 'borrador',
            revisión: 1,
            die_number: 'D-1234',
            product_code: 'P-001',
            total_lines: 3,
            max_rpn: 120,
            created_at: '2026-06-01T10:00:00Z',
          },
        ],
      },
    }).as('amfeList')

    // ---- Approval dashboard endpoints ----
    cy.intercept('GET', '/api/v1/approvals/pending*', {
      statusCode: 200,
      body: {
        items: [
          {
            id: 'prop-1',
            proposal_code: 'PRP-2026-001',
            proposal_type: 'ot_mantenimiento',
            source_type: 'auto_check_troquel',
            source_of_id: null,
            source_of_number: null,
            target_die_id: 'D-1',
            target_die_number: 'D-1234',
            target_machine_id: null,
            target_machine_name: null,
            target_component_def_id: null,
            target_material_id: null,
            title: 'OT preventiva troquel',
            description: 'Auto-propuesta tras check',
            reason: 'Revision recomendada por uso',
            priority: 2,
            urgency_color: 'yellow',
            estimated_cost_eur: 350,
            estimated_hours: 4,
            estimated_quantity: null,
            deadline_date: null,
            check_data: null,
            status: 'pending',
            approver_name: null,
            approved_at: null,
            rejection_reason: null,
            modified_notes: null,
            result_wo_number: null,
            created_at: '2026-06-03T08:00:00Z',
            creator_name: 'System',
            comment_count: 0,
          },
        ],
      },
    }).as('approvalsPending')

    cy.intercept('GET', '/api/v1/approvals/dashboard', {
      statusCode: 200,
      body: {
        pending: 1,
        approved_today: 0,
        rejected: 0,
        total: 1,
        critical_pending: 0,
        by_type: { ot_mantenimiento: 1 },
        by_urgency: { yellow: 1 },
      },
    }).as('approvalsDashboard')

    // ---- Master tables Pilar 2 ----
    cy.intercept('GET', '/api/v1/masters/approval_reject_reasons*', {
      statusCode: 200,
      body: {
        items: [
          { id: 'rr-1', name: 'Coste excesivo' },
          { id: 'rr-2', name: 'Recurso no disponible' },
          { id: 'rr-3', name: 'Otra prioridad' },
        ],
      },
    }).as('rejectReasons')

    // STT mocks (para VoiceInputField; nunca llamados si no clicas mic)
    cy.intercept('POST', '/api/v1/stt/upload', {
      statusCode: 202,
      body: { audio_id: 999, processing_status: 'PENDING' },
    }).as('sttUpload')
  })

  // ---------------------------------------------------------------------------
  // Test 1: AmfeList search input is EXEMPT (marcado con data-zero-typing-exempt)
  // ---------------------------------------------------------------------------
  it('AmfeList: search input marcado data-zero-typing-exempt="search"', () => {
    cy.visit('/quality/amfe')
    cy.wait('@amfeList')

    cy.get('[data-testid="amfe-list-search"]')
      .should('exist')
      .and('have.attr', 'data-zero-typing-exempt', 'search')

    // No deben existir otros inputs type=text en AmfeList
    cy.get('main, .space-y-6').first().within(() => {
      cy.get('input[type="text"]:not([data-zero-typing-exempt])')
        .should('have.length', 0)
    })
  })

  // ---------------------------------------------------------------------------
  // Test 2: ApprovalDashboard reject form usa MasterDataSelect + VoiceInputField
  // ---------------------------------------------------------------------------
  it('ApprovalDashboard: form Rechazar usa MasterDataSelect + VoiceInputField', () => {
    cy.visit('/approvals')
    cy.wait(['@approvalsPending', '@approvalsDashboard'])

    // Abrir form Rechazar
    cy.contains('button', /Rechazar|Reject/i).first().click()

    // MasterDataSelect (codigo) presente — no <input type="text"> libre
    cy.get('[data-testid="approval-reject-reason-code-prop-1"]').should('exist')

    // VoiceInputField (detalle) presente — textarea + boton mic
    cy.get('[data-testid="approval-reject-reason-prop-1"]')
      .should('exist')
      .find('[data-testid$="-mic"]')
      .should('exist')
  })

  // ---------------------------------------------------------------------------
  // Test 3: ApprovalDashboard modify form usa VoiceInputField
  // ---------------------------------------------------------------------------
  it('ApprovalDashboard: form Modificar usa VoiceInputField (no input text libre)', () => {
    cy.visit('/approvals')
    cy.wait(['@approvalsPending', '@approvalsDashboard'])

    cy.contains('button', /Modificar|Modify/i).first().click()

    cy.get('[data-testid="approval-modify-notes-prop-1"]')
      .should('exist')
      .find('[data-testid$="-mic"]')
      .should('exist')

    // No debe quedar <input type="text"> libre en el form Modificar
    cy.get('[data-testid="approval-modify-notes-prop-1"]')
      .find('input[type="text"]')
      .should('not.exist')
  })

  // ---------------------------------------------------------------------------
  // Test 4: ApprovalDashboard comment input usa VoiceInputField
  // ---------------------------------------------------------------------------
  it('ApprovalDashboard: comment input usa VoiceInputField', () => {
    cy.intercept('GET', '/api/v1/approvals/*/comments*', {
      statusCode: 200,
      body: { items: [] },
    }).as('comments')

    cy.visit('/approvals')
    cy.wait(['@approvalsPending', '@approvalsDashboard'])

    // Expandir card
    cy.get('button').filter(':has(svg)').then(($buttons) => {
      // El boton expand es el ultimo del header (ChevronDown/Up)
      cy.wrap($buttons.toArray().find((b) => b.querySelector('svg')))
    })
    cy.contains('PRP-2026-001').parents('.border').first().find('button').last().click({ force: true })

    cy.get('[data-testid="approval-comment-text-prop-1"]', { timeout: 5000 })
      .should('exist')
      .find('[data-testid$="-mic"]')
      .should('exist')
  })
})
