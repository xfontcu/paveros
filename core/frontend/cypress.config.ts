/**
 * cypress.config.ts - Sprint 3 UI Login3Capas
 *
 * Configuracion minima Cypress para los tests del wizard. Cypress no esta en
 * package.json todavia (el codebase usa Playwright para E2E general); este
 * sprint introduce Cypress especificamente para los tests del brief.
 *
 * Para ejecutar: npx cypress run --spec "cypress/e2e/login3capas.cy.ts"
 *
 * Requisito: instalar Cypress como devDependency cuando se ejecute por primera vez:
 *   npm install --save-dev cypress
 */
import { defineConfig } from 'cypress'

export default defineConfig({
  e2e: {
    baseUrl: 'http://localhost:3001',
    specPattern: 'cypress/e2e/**/*.cy.{ts,tsx}',
    supportFile: 'cypress/support/e2e.ts',
    fixturesFolder: 'cypress/fixtures',
    video: false,
    screenshotOnRunFailure: false,
    viewportWidth: 1280,
    viewportHeight: 800,
  },
})
