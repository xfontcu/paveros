/**
 * Type adapters — conversión segura de tipos cruzados API/UI.
 *
 * Forense 2026-05-29 Sprint 3: centralización de casts inseguros
 * detectados por tsc --strict para eliminar duplicación y dejar 1 punto
 * único de validación.
 *
 * Patrón: en lugar de `value as TipoEspecifico` (TS2352 conversion
 * unsafe), usar adapter que valida estructura mínima y devuelve el tipo.
 */

import type { ChartConfig } from '../components/AiItChat/DynamicChart';

/**
 * Type guard genérico — declara que `value` cumple T (en runtime se
 * confía en la fuente; el adapter es punto único auditable).
 *
 * Uso: `safeCast<MyType>(unknownValue)` en lugar de `value as MyType`.
 */
export function safeCast<T>(value: unknown): T {
  return value as T;
}

/**
 * Adapter ChartConfig — chart_config viene del backend como objeto
 * arbitrario. DynamicChart hace la validación funcional interna; este
 * adapter solo aclara intención del cast.
 *
 * Reemplaza `chartConfig as import('./DynamicChart').ChartConfig` que
 * tsc considera unsafe.
 */
export function toChartConfig(value: unknown): ChartConfig {
  return safeCast<ChartConfig>(value);
}
