/**
 * Hook: useValidateComponentBatch
 * Valida múltiples componentes en paralelo contra POST /api/v1/recambios/validate-component
 * Maneja timeouts y retorna estado detallado de validación por componente
 */

import { useState, useCallback } from 'react';
import { useApi } from './useApi';
import { RecanviComponentData, ValidationError } from '../types/recanvi';

// ─────────────────────────────────────────────────────────────────────────────
// TYPES
// ─────────────────────────────────────────────────────────────────────────────

export interface ComponentValidationResult {
  id: string; // articulo o posicion (ID único del componente)
  status: 'pending' | 'valid' | 'error' | 'warning';
  errors: ValidationError[];
  warnings: ValidationError[];
  message?: string;
}

export interface ValidationBatchResult {
  allValid: boolean;
  hasWarnings: boolean;
  hasCriticalErrors: boolean;
  results: Record<string, ComponentValidationResult>;
  summary: {
    total: number;
    valid: number;
    error: number;
    warning: number;
  };
}

// ─────────────────────────────────────────────────────────────────────────────
// HOOK IMPLEMENTATION
// ─────────────────────────────────────────────────────────────────────────────

export const useValidateComponentBatch = () => {
  const { apiClient } = useApi();

  // Estado
  const [validating, setValidating] = useState(false);
  const [validationResults, setValidationResults] = useState<Record<string, ComponentValidationResult>>({});

  /**
   * Valida un componente individual (con timeout)
   */
  const validateSingleComponent = useCallback(
    async (component: RecanviComponentData, timeoutMs: number = 5000): Promise<ComponentValidationResult> => {
      const componentId = component.articulo || component.posicion;

      try {
        // Crear promise de timeout
        const timeoutPromise = new Promise((_, reject) =>
          setTimeout(
            () => reject(new Error(`Timeout validando ${componentId} (>${timeoutMs}ms)`)),
            timeoutMs
          )
        );

        // Llamar API
        const response = await Promise.race([
          apiClient.post<{
            valid: boolean;
            errors?: ValidationError[];
            warnings?: ValidationError[];
            data?: any;
          }>('/api/v1/recambios/validate-component', component),
          timeoutPromise,
        ]);

        const { valid, errors = [], warnings = [] } = response.data;

        return {
          id: componentId,
          status: valid ? (warnings.length > 0 ? 'warning' : 'valid') : 'error',
          errors: errors || [],
          warnings: warnings || [],
          message: valid ? 'Válido' : 'Errores detectados',
        };
      } catch (error: any) {
        const errorMessage = error.message || 'Error durante validación';

        return {
          id: componentId,
          status: 'error',
          errors: [
            {
              field: 'articulo' as any,
              message: errorMessage,
              severity: 'error',
            },
          ],
          warnings: [],
          message: errorMessage,
        };
      }
    },
    [apiClient]
  );

  /**
   * Valida batch de componentes en paralelo
   */
  const validateBatch = useCallback(
    async (components: RecanviComponentData[]): Promise<ValidationBatchResult> => {
      if (!components || components.length === 0) {
        return {
          allValid: true,
          hasWarnings: false,
          hasCriticalErrors: false,
          results: {},
          summary: {
            total: 0,
            valid: 0,
            error: 0,
            warning: 0,
          },
        };
      }

      setValidating(true);
      setValidationResults({});

      try {
        // Validar en paralelo (Promise.all)
        const validationPromises = components.map((comp) =>
          validateSingleComponent(comp)
        );

        const results = await Promise.allSettled(validationPromises);

        // Consolidar resultados
        const resultsMap: Record<string, ComponentValidationResult> = {};
        let validCount = 0;
        let errorCount = 0;
        let warningCount = 0;

        results.forEach((result, index) => {
          const component = components[index];
          const componentId = component.articulo || component.posicion;

          if (result.status === 'fulfilled') {
            resultsMap[componentId] = result.value;

            if (result.value.status === 'valid') {
              validCount++;
            } else if (result.value.status === 'error') {
              errorCount++;
            } else if (result.value.status === 'warning') {
              warningCount++;
            }
          } else {
            // Error en la promesa
            resultsMap[componentId] = {
              id: componentId,
              status: 'error',
              errors: [
                {
                  field: 'articulo' as any,
                  message: result.reason?.message || 'Error desconocido',
                  severity: 'error',
                },
              ],
              warnings: [],
              message: result.reason?.message || 'Error desconocido',
            };
            errorCount++;
          }
        });

        const batchResult: ValidationBatchResult = {
          allValid: errorCount === 0,
          hasWarnings: warningCount > 0,
          hasCriticalErrors: errorCount > 0,
          results: resultsMap,
          summary: {
            total: components.length,
            valid: validCount,
            error: errorCount,
            warning: warningCount,
          },
        };

        setValidationResults(resultsMap);
        return batchResult;
      } finally {
        setValidating(false);
      }
    },
    [validateSingleComponent]
  );

  /**
   * Obtener estado de validación de un componente específico
   */
  const getComponentStatus = useCallback(
    (componentId: string): ComponentValidationResult | undefined => {
      return validationResults[componentId];
    },
    [validationResults]
  );

  /**
   * Limpiar resultados
   */
  const clearResults = useCallback(() => {
    setValidationResults({});
  }, []);

  return {
    // Estado
    validating,
    validationResults,

    // Métodos
    validateBatch,
    validateSingleComponent,
    getComponentStatus,
    clearResults,
  };
};

export default useValidateComponentBatch;
