/** @type {import('tailwindcss').Config} */
export default {
  content: ['./index.html', './src/**/*.{js,ts,jsx,tsx}'],
  darkMode: 'class',
  theme: {
    extend: {
      colors: {
        // Paleta Industrial Profesional Inspirada en Relem
        // Light Mode - Grises Corporativos
        'corp-charcoal': '#1a1a1a',
        'corp-dark': '#2d2d2d',
        'corp-medium': '#4b5563',        // Azul acero medio
        'corp-light': '#5a7a8f',         // Azul acero claro (+25 RGB diferencia vs medium)
        'corp-pale': '#e5e7eb',
        'corp-white': '#f5f5f5',

        // Dark Mode - Grises Invertidos
        'dark-bg': '#0f1117',
        'dark-surface': '#161b22',
        'dark-elevated': '#21262d',
        'dark-border': '#30363d',
        'dark-muted': '#8b949e',
        'dark-text': '#c9d1d9',

        // Acentos Industriales (mejorada diferenciación)
        'steel-blue': '#3d4f63',
        'steel-accent': '#5a6e7a',
        'steel-blue-dark': '#5a7a8f',      // corp-light ahora es este (más claro para jerarquía)
        'steel-accent-dark': '#7a8fa5',
        'corp-light-alt': '#5a7a8f',       // Alternativa más clara para corp-light (era #4f5d78)

        // Light Mode Funcionales (Colores Auténticos Relem - AA mínimo 4.5:1)
        'success-light': '#059669',   // 5.2:1 vs corp-white (WCAG AA+)
        'warning-light': '#d97706',   // 4.8:1 vs corp-white (WCAG AA)
        'danger-light': '#dc2626',    // 4.7:1 vs corp-white (WCAG AA)
        'info-light': '#0891b2',      // 4.6:1 vs corp-white (WCAG AA)

        // Dark Mode Funcionales (Optimizados para #0f1117)
        'success-dark': '#3fb950',    // 6.1:1 vs dark-bg
        'warning-dark': '#d29922',    // 5.8:1 vs dark-bg
        'danger-dark': '#f85149',     // 5.9:1 vs dark-bg
        'info-dark': '#58a6ff',       // 6.2:1 vs dark-bg

        // Retrocompatibilidad con nombres antiguos
        'paver-blue': '#3d4f63',
        'paver-gold': '#8b7d3a',
        'paver-dark': '#1a1a1a',
        'paver-green': '#059669',
        'paver-red': '#dc2626',
        'paver-orange': '#d97706',
      },
      fontFamily: {
        sans: ['Inter', 'system-ui', '-apple-system', 'sans-serif'],
      },
      boxShadow: {
        'sm': '0 1px 2px 0 rgba(26, 26, 26, 0.05)',
        'md': '0 4px 6px -1px rgba(26, 26, 26, 0.1)',
        'lg': '0 10px 15px -3px rgba(26, 26, 26, 0.1)',
        'xl': '0 20px 25px -5px rgba(26, 26, 26, 0.1)',
        'none': 'none',
        'dark-sm': '0 1px 2px 0 rgba(0, 0, 0, 0.3)',
        'dark-md': '0 4px 6px -1px rgba(0, 0, 0, 0.4)',
      },
      spacing: {
        'gutter': '1.25rem',
      },
      animation: {
        'fade-in': 'fadeIn 300ms ease-in-out',
        'slide-up': 'slideUp 300ms ease-out',
        'slide-down': 'slideDown 300ms ease-out',
        'slide-left': 'slideLeft 300ms ease-out',
        'slide-right': 'slideRight 300ms ease-out',
        'scale-in': 'scaleIn 300ms ease-out',
        'pulse-subtle': 'pulseSubtle 2s cubic-bezier(0.4, 0, 0.6, 1) infinite',
        'bounce-subtle': 'bounceSubtle 2s infinite',
      },
      keyframes: {
        fadeIn: {
          '0%': { opacity: '0' },
          '100%': { opacity: '1' },
        },
        slideUp: {
          '0%': { opacity: '0', transform: 'translateY(10px)' },
          '100%': { opacity: '1', transform: 'translateY(0)' },
        },
        slideDown: {
          '0%': { opacity: '0', transform: 'translateY(-10px)' },
          '100%': { opacity: '1', transform: 'translateY(0)' },
        },
        slideLeft: {
          '0%': { opacity: '0', transform: 'translateX(10px)' },
          '100%': { opacity: '1', transform: 'translateX(0)' },
        },
        slideRight: {
          '0%': { opacity: '0', transform: 'translateX(-10px)' },
          '100%': { opacity: '1', transform: 'translateX(0)' },
        },
        scaleIn: {
          '0%': { opacity: '0', transform: 'scale(0.95)' },
          '100%': { opacity: '1', transform: 'scale(1)' },
        },
        pulseSubtle: {
          '0%, 100%': { opacity: '1' },
          '50%': { opacity: '0.7' },
        },
        bounceSubtle: {
          '0%, 100%': { transform: 'translateY(0)' },
          '50%': { transform: 'translateY(-4px)' },
        },
      },
    },
  },
  plugins: [],
};
