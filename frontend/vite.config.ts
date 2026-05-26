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
          // Antd tree-shaking por módulo individual: cada antd/es/<comp> en su chunk
          if (id.includes('node_modules/antd/es/') || id.includes('node_modules/antd/lib/')) {
            const match = id.match(/antd\/(?:es|lib)\/([^/]+)/);
            return match ? `antd-${match[1]}` : 'antd-common';
          }
          if (id.includes('node_modules/@ant-design/icons')) return 'antd-icons';
          if (id.includes('node_modules/react-dom')) return 'vendor-react';
          if (id.includes('node_modules/react-router')) return 'vendor-react';
          if (id.includes('node_modules/react/')) return 'vendor-react';
          if (id.includes('node_modules/@tanstack/react-query')) return 'vendor-query';
          if (id.includes('node_modules/recharts')) return 'vendor-charts';
          if (id.includes('node_modules/lucide-react')) return 'vendor-icons';
          if (id.includes('node_modules/i18next') || id.includes('node_modules/react-i18next')) return 'vendor-i18n';
          if (id.includes('node_modules/dayjs') || id.includes('node_modules/date-fns')) return 'vendor-date';
          if (id.includes('node_modules/axios') || id.includes('node_modules/follow-redirects')) return 'vendor-http';
          if (id.includes('node_modules/clsx') || id.includes('node_modules/classnames')) return 'vendor-utils';
          if (id.includes('node_modules/rc-')) return 'vendor-rc';                  // dependencias internas de antd
          if (id.includes('node_modules/@rc-component')) return 'vendor-rc';
          if (id.includes('node_modules/scheduler') || id.includes('node_modules/use-sync-external-store')) return 'vendor-react';
          if (id.includes('node_modules/@floating-ui')) return 'vendor-floating';
          if (id.includes('node_modules/@babel') || id.includes('node_modules/@swc')) return 'vendor-runtime';
          if (id.includes('node_modules/lodash')) return 'vendor-lodash';
          if (id.includes('node_modules/react-is')) return 'vendor-react';
          if (id.includes('node_modules/d3-')) return 'vendor-d3';                  // recharts depende de d3
          if (id.includes('node_modules/css-')) return 'vendor-css';
          if (id.includes('node_modules/style-')) return 'vendor-css';
          if (id.includes('node_modules/@emotion')) return 'vendor-emotion';
          // Resto: agrupar por primera letra para evitar un solo super-chunk
          if (id.includes('node_modules/')) {
            const m = id.match(/node_modules\/(?:@[^/]+\/)?([a-z0-9])/i);
            return m ? `vendor-misc-${m[1].toLowerCase()}` : 'vendor-misc';
          }
          return undefined;
        },
      },
    },
    chunkSizeWarningLimit: 1200,  // index principal ~1180KB (gzip ~377KB) por MainLayout estático; lazy split pendiente
    target: 'es2020',
    minify: 'esbuild',
    sourcemap: false,
  },
  server: {
    port: parseInt(process.env.PORT || '3001'),
    host: '0.0.0.0',  // Accesible desde otros PCs en la red
    proxy: {
      '/api': {
        // V27 2026-05-13: parametrizado vía .env (VITE_API_URL). El target anterior
        // estaba hardcodeado a :9999 (regresión histórica) y el frontend no llegaba
        // al backend FastAPI corriendo en :8012. Fix detectado por smoke E2E.
        target: process.env.VITE_API_URL || 'http://127.0.0.1:8012',
        changeOrigin: true,
      },
    },
  },
});


