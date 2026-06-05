/**
 * Tests para paveros/no-text-input-zero-typing.
 *
 * Usa el RuleTester oficial de ESLint v9 (flat config) para validar
 * casos valid / invalid documentados en la spec del Sprint Pilar 2 INFRA.
 *
 * Ejecucion:
 *   cd F:\PaverOS\GrupoPaver\core\frontend
 *   pnpm vitest run eslint-rules/__tests__/no-text-input-zero-typing.test.js
 *   # o:
 *   node --experimental-vm-modules node_modules/vitest/vitest.mjs run eslint-rules/__tests__
 *
 * Autor: Sonnet Z06, 2026-06-03.
 */
import { describe, it } from 'vitest';
import { RuleTester } from 'eslint';
import tsParser from '@typescript-eslint/parser';
import rule from '../no-text-input-zero-typing.js';

const ruleTester = new RuleTester({
  languageOptions: {
    ecmaVersion: 'latest',
    sourceType: 'module',
    parser: tsParser,
    parserOptions: {
      ecmaFeatures: { jsx: true },
    },
  },
});

describe('paveros/no-text-input-zero-typing', () => {
  it('valida casos invalid y valid', () => {
    ruleTester.run('no-text-input-zero-typing', rule, {
      valid: [
        // Caso: <Input type="password">
        {
          code: `function F(){ return <Input type="password" value={pwd} />; }`,
        },
        // Caso: <Input data-zerotyping-exempt="reason">
        {
          code: `function F(){ return <Input data-zerotyping-exempt="login-shadow" />; }`,
        },
        // Caso: <input type="number">
        {
          code: `function F(){ return <input type="number" />; }`,
        },
        // Caso: <input type="date">
        {
          code: `function F(){ return <input type="date" />; }`,
        },
        // Caso: <Form.Item name="search"><Input/></Form.Item>
        {
          code: `function F(){ return <Form.Item name="search"><Input /></Form.Item>; }`,
        },
        // Caso: Form.Item name="query"
        {
          code: `function F(){ return <Form.Item name="query"><Input placeholder="busca" /></Form.Item>; }`,
        },
        // Caso: <input> nativo sin type (ambiguo, no disparamos)
        {
          code: `function F(){ return <input value={v} onChange={h} />; }`,
        },
      ],
      invalid: [
        // Caso: <Input value type="text"> explicito
        {
          code: `function F(){ return <Input value={v} type="text" />; }`,
          errors: [{ messageId: 'violation' }],
        },
        // Caso: <Input> antd sin type (default es text)
        {
          code: `function F(){ return <Input value={v} onChange={h} placeholder="nombre" />; }`,
          errors: [{ messageId: 'violation' }],
        },
        // Caso: <input type="text">
        {
          code: `function F(){ return <input type="text" value={v} />; }`,
          errors: [{ messageId: 'violation' }],
        },
        // Caso: Form.Item name="email" (no es busqueda) con <Input>
        {
          code: `function F(){ return <Form.Item name="nombre"><Input /></Form.Item>; }`,
          errors: [{ messageId: 'violation' }],
        },
      ],
    });
  });
});
