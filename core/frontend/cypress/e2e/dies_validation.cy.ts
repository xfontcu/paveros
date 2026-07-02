describe('Dies Validation E2E', () => {
  beforeEach(() => {
    cy.login();
    cy.visit('/dies');
    cy.contains('button', /create|new/i).click();
  });

  describe('Smart Code Validation', () => {
    it('validates smart code format in real-time', () => {
      const smartCodeInput = cy.get('input[name="smart_code"]');

      // Valid format
      smartCodeInput.type('SC-2026-001');
      cy.contains(/valid|success/i).should('exist');

      // Invalid format
      smartCodeInput.clear().type('INVALID@#$');
      cy.contains(/invalid|format/i).should('be.visible');
    });

    it('checks smart code uniqueness via AJAX', () => {
      const smartCodeInput = cy.get('input[name="smart_code"]');

      // Type a code that might exist
      smartCodeInput.type('EXISTING-CODE');

      // Wait for AJAX validation (debounced ~300-500ms)
      cy.wait(600);

      // Should show "already in use" message
      cy.contains(/already in use|exists|duplicate/i).should('be.visible');
    });

    it('debounces smart code checks to avoid excessive requests', () => {
      const smartCodeInput = cy.get('input[name="smart_code"]');

      // Type fast (should trigger debounce)
      smartCodeInput.type('T');
      cy.wait(100);
      smartCodeInput.type('E');
      cy.wait(100);
      smartCodeInput.type('S');
      cy.wait(100);
      smartCodeInput.type('T');

      // Only one API call should be made (debounced)
      cy.intercept('GET', '**/check-code**').as('codeCheck');
      cy.wait(700);
      cy.get('@codeCheck.all').should('have.length', 1);
    });
  });

  describe('Range Validation', () => {
    it('validates shut_height between 10-500', () => {
      const shutHeightInput = cy.get('input[name="shut_height"]');

      // Below range
      shutHeightInput.type('5');
      cy.get('input[name="die_number"]').click(); // Trigger blur
      cy.contains(/must be between 10 and 500/i).should('be.visible');

      // Within range
      shutHeightInput.clear().type('250');
      cy.get('input[name="die_number"]').click();
      cy.contains(/must be between 10 and 500/i).should('not.exist');

      // Above range
      shutHeightInput.clear().type('600');
      cy.get('input[name="die_number"]').click();
      cy.contains(/must be between 10 and 500/i).should('be.visible');
    });

    it('validates strip_width between 5-2000', () => {
      const stripWidthInput = cy.get('input[name="strip_width"]');

      // Below range
      stripWidthInput.type('3');
      cy.get('input[name="die_number"]').click();
      cy.contains(/must be between 5 and 2000/i).should('be.visible');

      // Within range
      stripWidthInput.clear().type('1000');
      cy.get('input[name="die_number"]').click();
      cy.contains(/must be between 5 and 2000/i).should('not.exist');

      // Above range
      stripWidthInput.clear().type('3000');
      cy.get('input[name="die_number"]').click();
      cy.contains(/must be between 5 and 2000/i).should('be.visible');
    });

    it('validates dureza restricted to 60, 61, 62 only', () => {
      const durezaInput = cy.get('input[name="dureza"]');

      // Valid values
      ['60', '61', '62'].forEach((value) => {
        durezaInput.clear().type(value);
        cy.get('input[name="die_number"]').click();
        cy.contains(/invalid|out of range|error/i).should('not.exist');
      });

      // Invalid values
      ['59', '63', '65', '70'].forEach((value) => {
        durezaInput.clear().type(value);
        cy.get('input[name="die_number"]').click();
        cy.contains(/must be 60, 61, or 62|invalid/i).should('be.visible');
      });
    });
  });

  describe('Status Transitions', () => {
    it('allows valid status transitions only', () => {
      // Create a die in DESIGN status
      cy.get('input[name="die_number"]').type('STATUS-TEST');
      cy.get('input[name="description"]').type('Test');
      cy.get('input[name="dureza"]').type('61');
      cy.get('input[name="shut_height"]').type('250');
      cy.get('input[name="strip_width"]').type('1000');
      cy.get('select[name="status"]').select('design');

      cy.contains('button', /create|submit/i).click();
      cy.contains(/success|created/i).should('be.visible');

      // Edit and attempt transitions
      cy.contains('STATUS-TEST')
        .closest('tr')
        .contains('button', /edit/i)
        .click();

      const statusSelect = cy.get('select[name="status"]');

      // From DESIGN, should allow MANUFACTURING
      statusSelect.select('manufacturing');
      cy.contains('button', /update|submit/i).click();
      cy.contains(/success|updated/i).should('be.visible');

      // Edit again
      cy.contains('STATUS-TEST')
        .closest('tr')
        .contains('button', /edit/i)
        .click();

      // From MANUFACTURING, should allow ACTIVE
      cy.get('select[name="status"]').select('active');
      cy.contains('button', /update|submit/i).click();
      cy.contains(/success|updated/i).should('be.visible');
    });

    it('blocks invalid status transitions', () => {
      // Create a die in ACTIVE status
      cy.get('input[name="die_number"]').type('TRANSITION-TEST');
      cy.get('input[name="description"]').type('Test');
      cy.get('input[name="dureza"]').type('61');
      cy.get('input[name="shut_height"]').type('250');
      cy.get('input[name="strip_width"]').type('1000');
      cy.get('select[name="status"]').select('active');

      cy.contains('button', /create|submit/i).click();
      cy.contains(/success|created/i).should('be.visible');

      // Edit and attempt invalid transition
      cy.contains('TRANSITION-TEST')
        .closest('tr')
        .contains('button', /edit/i)
        .click();

      // Try to go back to DESIGN (should be disabled or blocked)
      cy.get('select[name="status"]')
        .should('contain', 'active')
        .should('not.contain', 'design');

      // Try to submit anyway (if option exists, should error)
      cy.contains('button', /update|submit/i).click();
      cy.contains(/invalid transition|not allowed/i).should('be.visible');
    });
  });

  describe('ETag Conflict Handling (409)', () => {
    it('shows conflict dialog when version is outdated', () => {
      // Create initial die
      cy.get('input[name="die_number"]').type('ETAG-TEST');
      cy.get('input[name="description"]').type('Test');
      cy.get('input[name="dureza"]').type('61');
      cy.get('input[name="shut_height"]').type('250');
      cy.get('input[name="strip_width"]').type('1000');

      cy.contains('button', /create|submit/i).click();
      cy.contains(/success|created/i).should('be.visible');

      // Intercept and modify response to simulate concurrent edit
      cy.intercept('PUT', '**/dies/**', {
        statusCode: 409,
        body: {
          error: 'Conflict',
          message: 'Resource was modified by another user',
        },
      });

      // Edit the die
      cy.contains('ETAG-TEST')
        .closest('tr')
        .contains('button', /edit/i)
        .click();

      cy.get('input[name="description"]').clear().type('Updated description');
      cy.contains('button', /update|submit/i).click();

      // Should show conflict dialog
      cy.contains(/conflict|outdated|modified/i).should('be.visible');
      cy.contains(/reload|refresh|re-fetch/i).should('be.visible');
    });

    it('allows user to reload and retry after conflict', () => {
      // Create die, trigger 409, then allow success on retry
      cy.get('input[name="die_number"]').type('CONFLICT-RETRY');
      cy.get('input[name="description"]').type('Test');
      cy.get('input[name="dureza"]').type('61');
      cy.get('input[name="shut_height"]').type('250');
      cy.get('input[name="strip_width"]').type('1000');

      cy.contains('button', /create|submit/i).click();
      cy.contains(/success|created/i).should('be.visible');

      // First intercept: return 409
      cy.intercept('PUT', '**/dies/**', (req) => {
        req.reply({
          statusCode: 409,
          body: { error: 'Conflict' },
        });
      }).as('conflictRequest');

      cy.contains('CONFLICT-RETRY')
        .closest('tr')
        .contains('button', /edit/i)
        .click();

      cy.get('input[name="description"]').clear().type('First attempt');
      cy.contains('button', /update|submit/i).click();

      cy.wait('@conflictRequest');
      cy.contains(/conflict|outdated/i).should('be.visible');

      // Click reload/refresh
      cy.contains('button', /reload|refresh|try again/i).click();

      // Second intercept: allow success
      cy.intercept('PUT', '**/dies/**', {
        statusCode: 200,
        body: { id: 'test', die_number: 'CONFLICT-RETRY' },
      }).as('successRequest');

      cy.contains('button', /update|submit/i).click();
      cy.wait('@successRequest');
      cy.contains(/success|updated/i).should('be.visible');
    });
  });

  describe('Real-time Validation Feedback', () => {
    it('shows validation errors as user types', () => {
      const dieNumberInput = cy.get('input[name="die_number"]');

      // Type invalid format character by character
      dieNumberInput.type('A');
      cy.contains(/error|invalid/i).should('not.exist');

      dieNumberInput.type('@');
      cy.contains(/invalid|format/i).should('be.visible');

      // Remove invalid character
      dieNumberInput.type('{backspace}');
      cy.contains(/invalid|format/i).should('not.exist');
    });

    it('clears errors when field becomes valid', () => {
      const durezaInput = cy.get('input[name="dureza"]');

      durezaInput.type('65'); // Invalid
      cy.get('input[name="die_number"]').click();
      cy.contains(/invalid|must be 60|error/i).should('be.visible');

      durezaInput.clear().type('61'); // Valid
      cy.get('input[name="die_number"]').click();
      cy.contains(/invalid|must be 60|error/i).should('not.exist');
    });
  });
});
