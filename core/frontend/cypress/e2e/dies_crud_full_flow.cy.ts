describe('Dies CRUD Full Flow', () => {
  beforeEach(() => {
    cy.login();
    cy.visit('/dies');
  });

  it('completes full CRUD workflow: create, edit, view audit, delete', () => {
    // Create a new die
    cy.contains('button', /create|new/i).click();
    cy.get('input[name="die_number"]').type('E2E-TEST-D001');
    cy.get('input[name="description"]').type('E2E Test Die');
    cy.get('input[name="dureza"]').type('61');
    cy.get('input[name="shut_height"]').type('250');
    cy.get('input[name="strip_width"]').type('1000');

    // Submit form
    cy.contains('button', /create|submit/i).click();

    // Verify creation success
    cy.contains('E2E-TEST-D001').should('be.visible');
    cy.contains(/success|created/i).should('be.visible');

    // Edit the created die
    cy.contains('E2E-TEST-D001')
      .closest('tr')
      .contains('button', /edit/i)
      .click();

    cy.get('input[name="description"]').clear().type('E2E Test Die - Updated');
    cy.contains('button', /update|submit/i).click();

    // Verify update success
    cy.contains(/updated|success/i).should('be.visible');
    cy.contains('E2E Test Die - Updated').should('be.visible');

    // View audit trail
    cy.contains('E2E-TEST-D001')
      .closest('tr')
      .contains('button', /audit/i)
      .click();

    // Verify audit events exist
    cy.contains(/create|update/i).should('be.visible');
    cy.contains(/user|audit/i).should('be.visible');

    // Return to list and delete
    cy.contains('button', /back|close/i).click();
    cy.contains('E2E-TEST-D001')
      .closest('tr')
      .contains('button', /delete/i)
      .click();

    // Confirm deletion
    cy.contains('button', /confirm|yes|delete/i).click();

    // Verify deletion
    cy.contains(/deleted|success/i).should('be.visible');
    cy.contains('E2E-TEST-D001').should('not.exist');
  });

  it('creates multiple dies in sequence', () => {
    const dies = [
      { number: 'E2E-MULTI-01', desc: 'Multi Die 01' },
      { number: 'E2E-MULTI-02', desc: 'Multi Die 02' },
      { number: 'E2E-MULTI-03', desc: 'Multi Die 03' },
    ];

    dies.forEach((die) => {
      cy.contains('button', /create|new/i).click();
      cy.get('input[name="die_number"]').type(die.number);
      cy.get('input[name="description"]').type(die.desc);
      cy.get('input[name="dureza"]').type('61');
      cy.get('input[name="shut_height"]').type('250');
      cy.get('input[name="strip_width"]').type('1000');

      cy.contains('button', /create|submit/i).click();
      cy.contains(die.number).should('be.visible');
      cy.contains(/success|created/i).should('be.visible');
    });

    // Verify all dies exist in list
    dies.forEach((die) => {
      cy.contains(die.number).should('be.visible');
    });
  });

  it('verifies RLS isolation: user A cannot see user B dies', () => {
    // This test assumes multi-user setup
    // Create a die as User A
    cy.login('userA@example.com');
    cy.visit('/dies');
    cy.contains('button', /create|new/i).click();
    cy.get('input[name="die_number"]').type('USER-A-DIE-001');
    cy.get('input[name="description"]').type('User A Private Die');
    cy.get('input[name="dureza"]').type('61');
    cy.get('input[name="shut_height"]').type('250');
    cy.get('input[name="strip_width"]').type('1000');
    cy.contains('button', /create|submit/i).click();

    // Verify User A can see the die
    cy.contains('USER-A-DIE-001').should('be.visible');

    // Logout and login as User B
    cy.logout();
    cy.login('userB@example.com');
    cy.visit('/dies');

    // User B should NOT see User A's die
    cy.contains('USER-A-DIE-001').should('not.exist');
  });

  it('handles concurrent edits gracefully', () => {
    // Create a die
    cy.contains('button', /create|new/i).click();
    cy.get('input[name="die_number"]').type('CONCURRENT-TEST');
    cy.get('input[name="description"]').type('Concurrent Test Die');
    cy.get('input[name="dureza"]').type('61');
    cy.get('input[name="shut_height"]').type('250');
    cy.get('input[name="strip_width"]').type('1000');
    cy.contains('button', /create|submit/i).click();

    // Open edit in new tab (simulating concurrent edit)
    cy.contains('CONCURRENT-TEST')
      .closest('tr')
      .contains('button', /edit/i)
      .should('have.attr', 'data-testid', 'edit-button')
      .click();

    // Get the current etag/version
    cy.get('input[name="die_number"]')
      .parent()
      .invoke('attr', 'data-etag')
      .then((etag) => {
        // Simulate another user modifying the same die
        cy.request('PUT', '/api/v1/dies/CONCURRENT-TEST', {
          description: 'Modified by another user',
          etag: etag,
        });

        // Attempt to save our changes with stale etag
        cy.get('input[name="description"]').clear().type('Our Change');
        cy.contains('button', /update|submit/i).click();

        // Should show conflict error
        cy.contains(/conflict|outdated|version/i).should('be.visible');
      });
  });

  it('shows proper error handling for invalid submissions', () => {
    cy.contains('button', /create|new/i).click();

    // Try submitting with invalid die_number
    cy.get('input[name="die_number"]').type('INVALID@#$');
    cy.get('input[name="description"]').type('Test');
    cy.get('input[name="dureza"]').type('61');

    cy.contains('button', /create|submit/i).click();

    // Should show validation error
    cy.contains(/invalid|format|error/i).should('be.visible');
    cy.contains('button', /create|submit/i).should('not.be.disabled');
  });

  it('maintains form state on validation error', () => {
    cy.contains('button', /create|new/i).click();

    cy.get('input[name="die_number"]').type('VALID-NUM');
    cy.get('input[name="description"]').type('Test Description');
    cy.get('input[name="dureza"]').type('65'); // Invalid

    cy.contains('button', /create|submit/i).click();

    // Form should still contain entered data
    cy.get('input[name="die_number"]').should('have.value', 'VALID-NUM');
    cy.get('input[name="description"]').should('have.value', 'Test Description');
    cy.get('input[name="dureza"]').should('have.value', '65');
  });
});
