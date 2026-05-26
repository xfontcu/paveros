/**
 * playwright.config.ts — PaverBD E2E Tests (Sprint 4)
 * Configuración Playwright para tests end-to-end del kiosko de producción.
 *
 * Instalar: npm install --save-dev @playwright/test
 * Ejecutar: npx playwright test
 */
import { defineConfig, devices } from '@playwright/test'

const BASE_URL = process.env.E2E_BASE_URL ?? 'http://localhost:5173'
const API_URL = process.env.E2E_API_URL ?? 'http://localhost:8007/api/v1'

export default defineConfig({
  // Directorio de specs
  testDir: './specs',

  // Paralelismo: un trabajador en CI para evitar conflictos de estado
  workers: process.env.CI ? 1 : 2,

  // Reintentos en CI
  retries: process.env.CI ? 2 : 0,

  // Tiempo máximo por test
  timeout: 30_000,

  // Reporter
  reporter: [
    ['list'],
    ['html', { outputFolder: '../../test-results/playwright-report', open: 'never' }],
  ],

  // Variables globales para los tests
  use: {
    baseURL: BASE_URL,
    // Captura de video solo en fallo
    video: 'retain-on-failure',
    // Capturas de pantalla en fallo
    screenshot: 'only-on-failure',
    // Headers base para peticiones API
    extraHTTPHeaders: {
      'Accept': 'application/json',
    },
    // Timeout de actions
    actionTimeout: 10_000,
    navigationTimeout: 15_000,
  },

  // Variables de entorno accesibles desde los specs
  globalSetup: undefined,
  globalTeardown: undefined,

  // Proyectos (navegadores)
  projects: [
    {
      name: 'chromium-desktop',
      use: { ...devices['Desktop Chrome'] },
    },
    {
      name: 'firefox-desktop',
      use: { ...devices['Desktop Firefox'] },
    },
    // Kiosk: simular tablet touchscreen
    {
      name: 'tablet-kiosk',
      use: {
        ...devices['iPad Pro 11'],
        hasTouch: true,
      },
    },
  ],

  // Directorio de salida de artefactos
  outputDir: '../../test-results/playwright-artifacts',
})

// Exportar constantes para usar en specs
export { BASE_URL, API_URL }
