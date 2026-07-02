import {
  validateField,
  validateForm,
  validateBatch,
} from './validations';

describe('Dies Validations', () => {
  describe('validateField', () => {
    it('validates die_number with correct regex format', () => {
      const validResults = [
        { field: 'die_number', value: 'D001', valid: true },
        { field: 'die_number', value: 'D12345', valid: true },
        { field: 'die_number', value: 'DIES001', valid: true },
      ];

      validResults.forEach(({ field, value, valid }) => {
        const result = validateField(field, value);
        expect(result.valid).toBe(valid);
      });
    });

    it('rejects invalid die_number formats', () => {
      const invalidValues = [
        'INVALID@#$',
        '123!@#',
        'D@D@D@',
        '',
      ];

      invalidValues.forEach((value) => {
        const result = validateField('die_number', value);
        expect(result.valid).toBe(false);
      });
    });

    it('validates dureza field (60-62 only)', () => {
      const result60 = validateField('dureza', '60');
      const result61 = validateField('dureza', '61');
      const result62 = validateField('dureza', '62');
      const result63 = validateField('dureza', '63');
      const result59 = validateField('dureza', '59');

      expect(result60.valid).toBe(true);
      expect(result61.valid).toBe(true);
      expect(result62.valid).toBe(true);
      expect(result63.valid).toBe(false);
      expect(result59.valid).toBe(false);
    });

    it('validates shut_height range (10-500)', () => {
      const result5 = validateField('shut_height', '5');
      const result10 = validateField('shut_height', '10');
      const result250 = validateField('shut_height', '250');
      const result500 = validateField('shut_height', '500');
      const result600 = validateField('shut_height', '600');

      expect(result5.valid).toBe(false);
      expect(result10.valid).toBe(true);
      expect(result250.valid).toBe(true);
      expect(result500.valid).toBe(true);
      expect(result600.valid).toBe(false);
    });

    it('validates strip_width range (5-2000)', () => {
      const result4 = validateField('strip_width', '4');
      const result5 = validateField('strip_width', '5');
      const result1000 = validateField('strip_width', '1000');
      const result2000 = validateField('strip_width', '2000');
      const result2500 = validateField('strip_width', '2500');

      expect(result4.valid).toBe(false);
      expect(result5.valid).toBe(true);
      expect(result1000.valid).toBe(true);
      expect(result2000.valid).toBe(true);
      expect(result2500.valid).toBe(false);
    });

    it('validates required field constraint', () => {
      const resultEmpty = validateField('die_number', '');
      const resultValid = validateField('die_number', 'D001');

      expect(resultEmpty.valid).toBe(false);
      expect(resultEmpty.errors).toContain('required');
      expect(resultValid.valid).toBe(true);
    });

    it('validates minimum length constraint', () => {
      const resultShort = validateField('description', 'x');
      const resultValid = validateField('description', 'Valid description');

      expect(resultShort.valid).toBe(false);
      expect(resultValid.valid).toBe(true);
    });

    it('validates maximum length constraint', () => {
      const resultLong = validateField(
        'description',
        'a'.repeat(501)
      );
      const resultValid = validateField('description', 'a'.repeat(500));

      expect(resultLong.valid).toBe(false);
      expect(resultValid.valid).toBe(true);
    });
  });

  describe('validateForm', () => {
    it('validates all required fields in form', () => {
      const formData = {
        die_number: '',
        description: 'Test',
        dureza: '61',
        shut_height: '100',
        strip_width: '500',
      };

      const result = validateForm(formData);
      expect(result.valid).toBe(false);
      expect(result.fieldErrors.die_number).toBeDefined();
    });

    it('returns valid result when all fields are correct', () => {
      const formData = {
        die_number: 'D001',
        description: 'Test Die',
        dureza: '61',
        shut_height: '250',
        strip_width: '1000',
      };

      const result = validateForm(formData);
      expect(result.valid).toBe(true);
      expect(Object.keys(result.fieldErrors).length).toBe(0);
    });

    it('accumulates multiple field errors', () => {
      const formData = {
        die_number: 'INVALID@#$',
        description: '',
        dureza: '65',
        shut_height: '5',
        strip_width: '2500',
      };

      const result = validateForm(formData);
      expect(result.valid).toBe(false);
      expect(result.fieldErrors.die_number).toBeDefined();
      expect(result.fieldErrors.description).toBeDefined();
      expect(result.fieldErrors.dureza).toBeDefined();
      expect(result.fieldErrors.shut_height).toBeDefined();
      expect(result.fieldErrors.strip_width).toBeDefined();
    });
  });

  describe('validateBatch', () => {
    it('validates array of items', () => {
      const batch = [
        { die_number: 'D001', description: 'Die 1', dureza: '61' },
        { die_number: 'D002', description: 'Die 2', dureza: '60' },
      ];

      const result = validateBatch(batch);
      expect(result.valid).toBe(true);
      expect(result.itemErrors.length).toBe(0);
    });

    it('identifies errors in specific batch items', () => {
      const batch = [
        { die_number: 'D001', description: 'Die 1', dureza: '61' },
        { die_number: 'INVALID@', description: '', dureza: '65' },
        { die_number: 'D003', description: 'Die 3', dureza: '62' },
      ];

      const result = validateBatch(batch);
      expect(result.valid).toBe(false);
      expect(result.itemErrors[1]).toBeDefined();
      expect(result.itemErrors[0]).toBeUndefined();
      expect(result.itemErrors[2]).toBeUndefined();
    });

    it('validates all items regardless of individual failures', () => {
      const batch = Array.from({ length: 10 }, (_, i) => ({
        die_number: i % 2 === 0 ? `D${i}` : 'INVALID@',
        description: 'Test',
        dureza: '61',
      }));

      const result = validateBatch(batch);
      expect(result.itemErrors.length).toBe(10);
      expect(result.itemErrors.filter((e) => e).length).toBe(5);
    });
  });
});
