/**
 * Dies module validation rules.
 * Poka-Yoke (error-proofing) strategy: prevent users from making errors.
 *
 * Validation layers:
 * 1. Client-side (Instant) — Form field validation, real-time feedback
 * 2. Server-side (Authoritative) — Backend Pydantic schemas + database constraints
 * 3. Sync — Validation rules mirrored in both (DRY principle)
 */

import type { ValidationRule } from '../../api/dies/types';

// ============================================================================
// VALIDATION RULES ARRAY
// ============================================================================

export const DIES_VALIDATION_RULES: ValidationRule[] = [
  // =========================================================================
  // DIE NUMBER (smart_code) — [M|C]-NNNN[N]
  // =========================================================================
  {
    field: 'die_number',
    rule: (value: string) => {
      if (!value || value.trim() === '') return false;
      return true;
    },
    errorMessage: 'validation.required',
    level: 'error',
  },
  {
    field: 'die_number',
    rule: (value: string) => {
      if (!value) return true;  // Already checked by required rule
      const pattern = /^[MC]-\d{4,5}$/;
      return pattern.test(value);
    },
    errorMessage: 'validation.diesDieNumberFormat',
    level: 'error',
  },
  {
    field: 'die_number',
    rule: async (value: string) => {
      if (!value || !/^[MC]-\d{4,5}$/.test(value)) return true;
      // AJAX check uniqueness (per company)
      return await checkDieNumberUniqueness(value);
    },
    errorMessage: 'validation.diesDieNumberDuplicate',
    async: true,
    debounceMs: 500,
    level: 'error',
  },

  // =========================================================================
  // DESCRIPTION
  // =========================================================================
  {
    field: 'description',
    rule: (value: string) => {
      if (!value || value.trim() === '') return false;
      return true;
    },
    errorMessage: 'validation.required',
    level: 'error',
  },
  {
    field: 'description',
    rule: (value: string) => {
      if (!value) return true;
      return value.length <= 500;
    },
    errorMessage: 'validation.maxLength500',
    level: 'error',
  },

  // =========================================================================
  // PROCESS TYPE (required)
  // =========================================================================
  {
    field: 'process_type_id',
    rule: (value: any) => {
      return value !== null && value !== undefined && value !== '';
    },
    errorMessage: 'validation.required',
    level: 'error',
  },

  // =========================================================================
  // PRESS LINE (optional)
  // =========================================================================
  {
    field: 'press_line_id',
    rule: (value: any) => {
      // Optional field: always valid if empty
      if (!value) return true;
      return typeof value === 'string';  // UUID format
    },
    errorMessage: 'validation.invalidUuid',
    level: 'error',
  },

  // =========================================================================
  // SHUT HEIGHT (mm) — 10-500 range
  // =========================================================================
  {
    field: 'shut_height_mm',
    rule: (value: any) => {
      // Optional field
      if (value === null || value === undefined || value === '') return true;
      const num = Number(value);
      return !isNaN(num) && num >= 10 && num <= 500;
    },
    errorMessage: 'validation.diesShutHeightRange',
    level: 'error',
  },
  {
    field: 'shut_height_mm',
    rule: (value: any) => {
      if (value === null || value === undefined || value === '') return true;
      const num = Number(value);
      if (num > 300) {
        return true;  // Warning only (not error)
      }
      return true;
    },
    errorMessage: 'validation.diesShutHeightUnusuallyHigh',
    level: 'warning',
  },

  // =========================================================================
  // STRIP WIDTH (mm) — 5-2000 range
  // =========================================================================
  {
    field: 'strip_width_mm',
    rule: (value: any) => {
      // Optional field
      if (value === null || value === undefined || value === '') return true;
      const num = Number(value);
      return !isNaN(num) && num >= 5 && num <= 2000;
    },
    errorMessage: 'validation.diesStripWidthRange',
    level: 'error',
  },

  // =========================================================================
  // PROGRESSION (mm) — > 0
  // =========================================================================
  {
    field: 'progression_mm',
    rule: (value: any) => {
      // Optional field
      if (value === null || value === undefined || value === '') return true;
      const num = Number(value);
      return !isNaN(num) && num > 0;
    },
    errorMessage: 'validation.diesProgressionPositive',
    level: 'error',
  },

  // =========================================================================
  // NUM STAGES — 1-20 range
  // =========================================================================
  {
    field: 'num_stages',
    rule: (value: any) => {
      // Optional field
      if (value === null || value === undefined || value === '') return true;
      const num = Number(value);
      return !isNaN(num) && num >= 1 && num <= 20;
    },
    errorMessage: 'validation.diesNumStagesRange',
    level: 'error',
  },

  // =========================================================================
  // MAINTENANCE INTERVAL DAYS (required, > 0)
  // =========================================================================
  {
    field: 'maintenance_interval_days',
    rule: (value: any) => {
      if (value === null || value === undefined || value === '') return false;
      return true;
    },
    errorMessage: 'validation.required',
    level: 'error',
  },
  {
    field: 'maintenance_interval_days',
    rule: (value: any) => {
      if (!value) return true;
      const num = Number(value);
      return !isNaN(num) && num > 0 && num <= 365 * 10;  // Max 10 years
    },
    errorMessage: 'validation.diesMaintenanceIntervalRange',
    level: 'error',
  },

  // =========================================================================
  // SHARPEN LIMIT (strokes, optional, > 0)
  // =========================================================================
  {
    field: 'sharpen_limit_strokes',
    rule: (value: any) => {
      // Optional field
      if (value === null || value === undefined || value === '') return true;
      const num = Number(value);
      return !isNaN(num) && num > 0;
    },
    errorMessage: 'validation.diesSharpenLimitPositive',
    level: 'error',
  },

  // =========================================================================
  // STATUS (state machine transitions)
  // =========================================================================
  {
    field: 'status',
    rule: (value: any, context?: any) => {
      // context = { currentStatus, validTransitions }
      if (!value || !context) return true;

      const { currentStatus, validTransitions } = context;
      if (!currentStatus) return true;  // Creating new die

      return validTransitions[currentStatus]?.includes(value) ?? true;
    },
    errorMessage: 'validation.invalidStatusTransition',
    level: 'error',
  },

  // =========================================================================
  // NOTES (optional, max 2000)
  // =========================================================================
  {
    field: 'notes',
    rule: (value: any) => {
      // Optional field
      if (!value) return true;
      return value.length <= 2000;
    },
    errorMessage: 'validation.maxLength2000',
    level: 'error',
  },
];

// ============================================================================
// VALIDATION HELPER FUNCTIONS
// ============================================================================

/**
 * Validate a single field against all matching rules.
 * Returns first error found, or null if valid.
 */
export const validateField = async (
  field: string,
  value: any,
  context?: any
): Promise<string | null> => {
  const matchingRules = DIES_VALIDATION_RULES.filter(r => r.field === field);

  for (const rule of matchingRules) {
    try {
      const result = rule.async
        ? await rule.rule(value, context)
        : rule.rule(value, context);

      if (!result) {
        return rule.errorMessage;
      }
    } catch (err) {
      console.error(`Validation error for field "${field}":`, err);
      return 'validation.unexpectedError';
    }
  }

  return null;
};

/**
 * Validate all fields in a form.
 * Returns object: { field: errorMessage | null }
 */
export const validateForm = async (
  formData: Record<string, any>,
  context?: any
): Promise<Record<string, string | null>> => {
  const results: Record<string, string | null> = {};
  const uniqueFields = new Set(DIES_VALIDATION_RULES.map(r => r.field));

  for (const field of uniqueFields) {
    results[field] = await validateField(field, formData[field], context);
  }

  return results;
};

/**
 * Check die number uniqueness via AJAX.
 * Endpoint: GET /api/v1/dies/check-number?die_number={number}
 */
export const checkDieNumberUniqueness = async (
  dieNumber: string
): Promise<boolean> => {
  try {
    const response = await fetch(
      `/api/v1/dies/check-number?die_number=${encodeURIComponent(dieNumber)}`,
      {
        credentials: 'include',
      }
    );

    if (!response.ok) return true;  // Assume unique on error

    const data = await response.json();
    return !data.exists;  // Returns true if unique
  } catch (err) {
    console.error('Uniqueness check failed:', err);
    return true;  // Assume unique on error
  }
};

// ============================================================================
// REAL-TIME VALIDATION WITH DEBOUNCE
// ============================================================================

/**
 * Debounced validation for async rules (e.g., uniqueness check).
 * Prevents hammering the server with requests.
 */
export const createDebouncedValidator = (field: string, delayMs = 500) => {
  let timeoutId: ReturnType<typeof setTimeout> | null = null;

  return (value: any) => {
    return new Promise<string | null>((resolve) => {
      if (timeoutId) clearTimeout(timeoutId);

      timeoutId = setTimeout(async () => {
        const error = await validateField(field, value);
        resolve(error);
      }, delayMs);
    });
  };
};

// ============================================================================
// CONSTRAINT CONSTANTS (mirrored from backend)
// ============================================================================

export const DIES_CONSTRAINTS = {
  die_number: {
    pattern: /^[MC]-\d{4,5}$/,
    minLength: 6,  // "M-1234"
    maxLength: 7,  // "C-12345"
    description: 'Format: [M|C]-NNNN or [M|C]-NNNNN',
  },
  description: {
    maxLength: 500,
  },
  shut_height_mm: {
    min: 10,
    max: 500,
  },
  strip_width_mm: {
    min: 5,
    max: 2000,
  },
  num_stages: {
    min: 1,
    max: 20,
  },
  maintenance_interval_days: {
    min: 1,
    max: 365 * 10,  // 10 years
  },
  notes: {
    maxLength: 2000,
  },
};

// ============================================================================
// ASYNC VALIDATION BATCH (for form submission)
// ============================================================================

interface AsyncValidationBatch {
  fields: string[];
  timeout?: number;
}

/**
 * Run all async validations in parallel.
 * Useful for form submission validation.
 */
export const validateBatch = async (
  formData: Record<string, any>,
  batch: AsyncValidationBatch
): Promise<Record<string, string | null>> => {
  const promises = batch.fields.map(field =>
    validateField(field, formData[field]).then(error => ({
      field,
      error,
    }))
  );

  const results = await Promise.all(promises);
  const errors: Record<string, string | null> = {};

  results.forEach(({ field, error }) => {
    errors[field] = error;
  });

  return errors;
};

// ============================================================================
// VALIDATION LEVELS
// ============================================================================

export type ValidationLevel = 'error' | 'warning' | 'info';

export const getValidationLevel = (field: string): ValidationLevel | null => {
  const rule = DIES_VALIDATION_RULES.find(r => r.field === field);
  return rule?.level || null;
};

export const filterRulesByLevel = (
  field: string,
  level: ValidationLevel
): ValidationRule[] => {
  return DIES_VALIDATION_RULES.filter(r => r.field === field && r.level === level);
};
