/**
 * cypress/support/e2e.ts
 * Setup global Cypress para tests del wizard Login3Capas.
 */
// Asegurar que sessionStorage esta limpio entre tests (dept_token)
beforeEach(() => {
  cy.window().then(win => {
    win.sessionStorage.clear()
    // localStorage NO se limpia: el AuthContext lo usa para datos de display,
    // pero el dept_token brief lo prohibe en localStorage.
  })
})
