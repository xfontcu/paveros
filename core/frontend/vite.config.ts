/// <reference types="vitest" />
import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';
import path from 'path';

export default defineConfig({
  plugins: [react()],
  resolve: {
    alias: {
      '@': path.resolve(__dirname, './src'),
    },
  },
  test: {
    globals: true,
    environment: 'jsdom',
    setupFiles: ['./src/test/setup.ts'],
    css: true,
    include: ['src/**/*.{test,spec}.{ts,tsx}'],
  },
  build: {
    rollupOptions: {
      output: {
        manualChunks: (id) => {
          // NORMA CONSTITUCIONAL 2026-06-01 (feedback_frontend_lazy_chunks_manualchunks.md):
          // NO dividir node_modules manualmente. Vite/Rollup tiene dependency graph
          // automatico que respeta el orden de carga. Cualquier split manual de vendors
          // (vendor-react, vendor-charts, etc.) crea race conditions que rompen produccion.
          //
          // SOLO se separan modulos /src/ propios:

          // ── i18n translations → app-i18n ─────────────────────────────────────
          // Los 4 JSONs de traduccion (~1MB sin comprimir) estan en src/locales/.
          // Moverlos a app-i18n evita que inflen el chunk app-layout.
          // Se cargan junto con el resto del app src (no bloquean el login).
          if (id.includes('/src/locales/') || id.includes('/src/i18n')) {
            return 'app-i18n';
          }

          // ── api.ts barrel → app-data (post-login) ────────────────────────────
          // El barrel con 200+ endpoints (~84KB minificado) se carga solo despues
          // de que el usuario se autentica. Los modulos pre-login (api/core.ts,
          // api/auth.ts) van al chunk automatico de Vite.
          if (id.includes('/src/services/api.ts') || id.includes('/src/services/api.js')) {
            return 'app-data';
          }

          // ── App layout shell → app-layout (post-login) ───────────────────────
          // MainLayout importa api/core.ts en lugar del barrel completo.
          // Componentes header (NotificationBell, ThemeToggle, DeviceProfileSelector,
          // NexusAiWidgetsBar) son lazy; AiPanel ya era lazy.
          if (id.includes('/src/layouts/')) return 'app-layout';

          // Resto (node_modules + src): Vite decide el chunking optimo.
          return undefined;
        },
      },
    },
    // app-layout objetivo: <500 KB tras el split de api.ts + i18n
    chunkSizeWarningLimit: 600,
    target: 'es2020',
    minify: 'esbuild',
    sourcemap: false,
  },
  server: {
    port: parseInt(process.env.PORT || '3001'),
    host: '0.0.0.0',  // Accesible desde otros PCs en la red
    proxy: {
      '/api': {
        // V27 2026-05-13: parametrizado via .env (VITE_API_URL). El target anterior
        // estaba hardcodeado a :9999 (regresion historica) y el frontend no llegaba
        // al backend FastAPI corriendo en :8012. Fix detectado por smoke E2E.
        target: process.env.VITE_API_URL || 'http://127.0.0.1:8012',
        changeOrigin: true,
      },
    },
  },
});
