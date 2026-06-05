/**
 * paveros/no-text-input-zero-typing
 *
 * ESLint rule constitucional Pilar 2 Zero-Typing (feedback_zero_typing_constitutional).
 * Director 2026-05-16: empleados NUNCA escriben texto libre, solo seleccionan
 * desde tablas maestras / dropdown / QR / biometria / IoT.
 *
 * Bloquea:
 *   - <Input ...> antd (sin type explicito o type="text")
 *   - <input type="text" ...> HTML nativo
 *
 * Excepciones permitidas (NO error):
 *   1. type EN {password, number, date, datetime-local, email, file,
 *      checkbox, radio, search, hidden, color, range, time, tel, url, month, week}
 *   2. data-zerotyping-exempt="<razon explicita>"  (override consciente con razon)
 *   3. Form.Item padre con name IN {search, searchTerm, query, filter, q}
 *      (campos busqueda son legitimos texto libre)
 *   4. Comentario estandar "eslint-disable-next-line paveros/no-text-input-zero-typing"
 *      inmediatamente antes (mecanismo ESLint nativo, no requiere logica custom)
 *
 * Severidad: error
 *
 * Autor: Sonnet Z06 (Sprint Pilar 2 Zero-Typing INFRA - guardarrail)
 * Fecha: 2026-06-03
 */
'use strict';

/** @type {import('eslint').Rule.RuleModule} */
const rule = {
  meta: {
    type: 'problem',
    docs: {
      description:
        'Prohibe <Input> antd o <input type="text"> sin justificacion. Norma constitucional Zero-Typing.',
      recommended: true,
    },
    schema: [],
    messages: {
      violation:
        'Zero-Typing violation: usa MasterDataSelect, VoiceInputField, QRScanField, StaffSelect. ' +
        'Si excepcion justificada, anade data-zerotyping-exempt="<razon>" (ej. data-zerotyping-exempt="login-password-shadow").',
    },
  },

  create(context) {
    // Lista whitelisted de tipos de input que NO son texto libre
    const ALLOWED_TYPES = new Set([
      'password',
      'number',
      'date',
      'datetime-local',
      'email',
      'file',
      'checkbox',
      'radio',
      'search',
      'hidden',
      'color',
      'range',
      'time',
      'tel',
      'url',
      'month',
      'week',
    ]);

    // Nombres legitimos de campos busqueda (la busqueda libre esta permitida)
    const SEARCH_FIELD_NAMES = new Set([
      'search',
      'searchTerm',
      'searchterm',
      'search_term',
      'query',
      'filter',
      'q',
      'busqueda',
    ]);

    /**
     * Obtiene el valor literal de un atributo JSX si es string-literal sencillo.
     * Retorna undefined si es expresion o valor dinamico.
     */
    function getAttrLiteralValue(node, attrName) {
      if (!node || !node.attributes) return undefined;
      for (const attr of node.attributes) {
        if (
          attr.type === 'JSXAttribute' &&
          attr.name &&
          attr.name.name === attrName
        ) {
          if (attr.value == null) return true; // boolean atributo sin valor
          if (attr.value.type === 'Literal') return attr.value.value;
          if (
            attr.value.type === 'JSXExpressionContainer' &&
            attr.value.expression &&
            attr.value.expression.type === 'Literal'
          ) {
            return attr.value.expression.value;
          }
          return undefined; // expresion dinamica, no podemos resolver
        }
      }
      return undefined;
    }

    /**
     * True si el ancestro mas cercano es <Form.Item name="<search-like>">.
     */
    function isInsideSearchFormItem(node) {
      let parent = node.parent;
      while (parent) {
        if (
          parent.type === 'JSXElement' &&
          parent.openingElement &&
          parent.openingElement.name
        ) {
          const tag = parent.openingElement.name;
          // Form.Item es JSXMemberExpression: {object: Form, property: Item}
          if (
            tag.type === 'JSXMemberExpression' &&
            tag.object &&
            tag.object.name === 'Form' &&
            tag.property &&
            tag.property.name === 'Item'
          ) {
            const name = getAttrLiteralValue(parent.openingElement, 'name');
            if (typeof name === 'string' && SEARCH_FIELD_NAMES.has(name)) {
              return true;
            }
            // si llegamos a Form.Item no-search, no buscamos mas arriba
            return false;
          }
        }
        parent = parent.parent;
      }
      return false;
    }

    /**
     * Logica comun: decide si emitir error para un opening element.
     */
    function checkInput(openingNode, tagDisplayName) {
      // 1) Excepcion: type allowed
      const typeVal = getAttrLiteralValue(openingNode, 'type');
      if (typeof typeVal === 'string' && ALLOWED_TYPES.has(typeVal)) {
        return;
      }

      // 2) Excepcion: data-zerotyping-exempt presente
      const exempt = getAttrLiteralValue(openingNode, 'data-zerotyping-exempt');
      if (exempt !== undefined) {
        return;
      }

      // 3) Excepcion: ancestro Form.Item con name de busqueda
      if (isInsideSearchFormItem(openingNode)) {
        return;
      }

      // 4) Excepcion: comentario disable es manejado por ESLint nativamente
      //    via "// eslint-disable-next-line paveros/no-text-input-zero-typing"
      //    (no requiere logica custom aqui).

      // Para <input> HTML nativo: si NO tiene type, no asumimos texto (puede
      // ser cualquiera). Solo violamos si type === "text" explicito o falta type
      // en <Input> antd (default antd Input es type="text").
      if (tagDisplayName === 'input') {
        // <input> nativo SIN type es ambiguo; solo error si type="text"
        if (typeof typeVal !== 'string') return;
        if (typeVal !== 'text') return;
      }
      // Para <Input> antd: default es text, asi que SIN type explicito es violation
      // Para <Input type="text">: violation explicito

      context.report({
        node: openingNode,
        messageId: 'violation',
      });
    }

    return {
      JSXOpeningElement(node) {
        if (!node.name) return;

        // <Input> antd (mayuscula)
        if (node.name.type === 'JSXIdentifier' && node.name.name === 'Input') {
          checkInput(node, 'Input');
          return;
        }

        // <input> HTML nativo (minuscula)
        if (node.name.type === 'JSXIdentifier' && node.name.name === 'input') {
          checkInput(node, 'input');
          return;
        }
      },
    };
  },
};

export default rule;
