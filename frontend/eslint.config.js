// ESLint v9 flat config — PaverBD frontend
// Foco: bugs reales (no estilo). React + TypeScript + Hooks.
import js from '@eslint/js'
import tsParser from '@typescript-eslint/parser'
import tsPlugin from '@typescript-eslint/eslint-plugin'
import reactPlugin from 'eslint-plugin-react'
import hooksPlugin from 'eslint-plugin-react-hooks'

export default [
  { ignores: ['dist/**', 'node_modules/**', 'public/**', '*.config.*', '*.cjs', 'scripts/**'] },

  js.configs.recommended,

  {
    files: ['src/**/*.{ts,tsx}'],
    languageOptions: {
      ecmaVersion: 'latest',
      sourceType: 'module',
      parser: tsParser,
      parserOptions: {
        ecmaFeatures: { jsx: true },
      },
      globals: {
        window: 'readonly',
        document: 'readonly',
        navigator: 'readonly',
        console: 'readonly',
        localStorage: 'readonly',
        sessionStorage: 'readonly',
        fetch: 'readonly',
        URL: 'readonly',
        URLSearchParams: 'readonly',
        setTimeout: 'readonly',
        clearTimeout: 'readonly',
        setInterval: 'readonly',
        clearInterval: 'readonly',
        Promise: 'readonly',
        process: 'readonly',
        global: 'readonly',
        Buffer: 'readonly',
      },
    },
    plugins: {
      '@typescript-eslint': tsPlugin,
      react: reactPlugin,
      'react-hooks': hooksPlugin,
    },
    settings: { react: { version: 'detect' } },
    rules: {
      // React 17+ JSX runtime
      'react/react-in-jsx-scope': 'off',
      'react/prop-types': 'off',
      'react/no-unescaped-entities': 'off',
      // TS — bugs reales, no estilo
      '@typescript-eslint/no-explicit-any': 'off',
      '@typescript-eslint/no-unused-vars': ['warn', { argsIgnorePattern: '^_', varsIgnorePattern: '^_' }],
      'no-unused-vars': 'off',
      // Hooks
      'react-hooks/rules-of-hooks': 'error',
      // exhaustive-deps en 'warn' — los 18 restantes son potential stale closures pero
      // arreglarlos sin tests E2E puede causar infinite re-renders. Reactivar tras
      // cobertura Playwright >80%. La t() de i18next se ignora (es estable por contrato).
      'react-hooks/exhaustive-deps': ['warn', { additionalHooks: '(useMemoComputed|useDataLoader)' }],
      // Bugs
      'no-debugger': 'error',
      // 'no-alert': decisión consciente — los confirm/alert se usan en flujos kiosko
      // donde Modal es overkill y el confirm nativo del navegador es la UX correcta.
      // Si en el futuro se migra todo a Modal, reactivar.
      'no-alert': 'off',
      'eqeqeq': ['warn', 'smart'],
      'no-empty': ['warn', { allowEmptyCatch: true }],
      'no-undef': 'off',  // TS lo cubre
    },
  },
]
