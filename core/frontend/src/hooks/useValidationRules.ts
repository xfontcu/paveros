/**
 * useValidationRules — Hook para reglas validación coherencia física UI
 * ════════════════════════════════════════════════════════════════════
 *
 * ADR-015 Frontend Adaptive Architecture (sección bloqueos duros UI).
 * Consulta `/api/v1/ui/validation-rules` con cache TanStack Query y
 * devuelve helper `validate(value)` que evalúa según rule_type.
 *
 * Severity:
 *   - 'red'   = bloqueo duro (botón disabled, doble confirm)
 *   - 'amber' = warning (parpadeo, continúa permitido con confirm)
 *
 * Defense in depth: backend revalida idéntica regla antes de UPDATE.
 */
import { useQuery } from '@tanstack/react-query'
import { useCallback, useMemo } from 'react'
import api from '../services/api'

export interface ValidationRule {
  id: string
  target_schema: string
  target_table: string
  field_name: string
  rule_type: 'range' | 'regex' | 'crossfield' | 'enum' | 'custom'
  rule_payload: string  // JSON string
  error_message_i18n_key: string
  severity: 'amber' | 'red'
  is_active: boolean
}

export interface ValidationResult {
  valid: boolean
  severity: 'amber' | 'red' | null
  errorMessageKey: string | null
  ruleId: string | null
}

interface RangePayload { min?: number; max?: number }
interface RegexPayload { pattern: string; flags?: string }
interface EnumPayload { values: (string | number)[] }
interface CrossfieldPayload { compareField: string; operator: '=='|'!='|'<'|'<='|'>'|'>=' }

function parseRulePayload<T>(payload: string): T | null {
  try {
    return JSON.parse(payload) as T
  } catch {
    return null
  }
}

function evalRangeRule(value: unknown, payload: RangePayload): boolean {
  const n = typeof value === 'number' ? value : parseFloat(String(value))
  if (Number.isNaN(n)) return false
  if (payload.min !== undefined && n < payload.min) return false
  if (payload.max !== undefined && n > payload.max) return false
  return true
}

function evalRegexRule(value: unknown, payload: RegexPayload): boolean {
  if (value === null || value === undefined) return false
  try {
    const re = new RegExp(payload.pattern, payload.flags || '')
    return re.test(String(value))
  } catch {
    return true  // si el regex es inválido, no bloqueamos
  }
}

function evalEnumRule(value: unknown, payload: EnumPayload): boolean {
  return payload.values.some((v) => v === value)
}

function evalCrossfieldRule(
  value: unknown,
  payload: CrossfieldPayload,
  formValues: Record<string, unknown>
): boolean {
  const other = formValues[payload.compareField]
  switch (payload.operator) {
    case '==': return value === other
    case '!=': return value !== other
    case '<':  return Number(value) < Number(other)
    case '<=': return Number(value) <= Number(other)
    case '>':  return Number(value) > Number(other)
    case '>=': return Number(value) >= Number(other)
    default:   return true
  }
}

/**
 * Hook principal: obtiene reglas activas + provee función validate.
 *
 * @param targetSchema  Ej 'engineering'
 * @param targetTable   Ej 'dies'
 * @param fieldName     Opcional. Si se omite, devuelve todas las reglas de la tabla.
 */
export function useValidationRules(
  targetSchema: string,
  targetTable: string,
  fieldName?: string
) {
  const { data: rules = [], isLoading } = useQuery<ValidationRule[]>({
    queryKey: ['ui', 'validation-rules', targetSchema, targetTable, fieldName ?? '*'],
    queryFn: async () => {
      const { data } = await api.get<{ items: ValidationRule[] } | ValidationRule[]>(
        '/ui/validation-rules',
        { params: { target_schema: targetSchema, target_table: targetTable, field_name: fieldName } }
      )
      return Array.isArray(data) ? data : data.items
    },
    staleTime: 1000 * 60 * 5,
  })

  const rulesByField = useMemo(() => {
    const map = new Map<string, ValidationRule[]>()
    rules.forEach((r) => {
      const list = map.get(r.field_name) ?? []
      list.push(r)
      map.set(r.field_name, list)
    })
    return map
  }, [rules])

  const validate = useCallback(
    (field: string, value: unknown, formValues: Record<string, unknown> = {}): ValidationResult => {
      const fieldRules = rulesByField.get(field) ?? []
      // Evaluar reglas en orden de severity: red primero (bloqueante), luego amber
      const sorted = [...fieldRules].sort((a, b) =>
        a.severity === 'red' && b.severity !== 'red' ? -1 : 1
      )
      for (const rule of sorted) {
        let passed = true
        switch (rule.rule_type) {
          case 'range':
            passed = evalRangeRule(value, parseRulePayload<RangePayload>(rule.rule_payload) ?? {})
            break
          case 'regex':
            passed = evalRegexRule(value, parseRulePayload<RegexPayload>(rule.rule_payload) ?? { pattern: '.*' })
            break
          case 'enum':
            passed = evalEnumRule(value, parseRulePayload<EnumPayload>(rule.rule_payload) ?? { values: [] })
            break
          case 'crossfield':
            passed = evalCrossfieldRule(
              value,
              parseRulePayload<CrossfieldPayload>(rule.rule_payload) ?? { compareField: '', operator: '==' },
              formValues
            )
            break
          case 'custom':
            // custom rules requieren evaluación servidor; cliente las pasa por
            passed = true
            break
        }
        if (!passed) {
          return {
            valid: false,
            severity: rule.severity,
            errorMessageKey: rule.error_message_i18n_key,
            ruleId: rule.id,
          }
        }
      }
      return { valid: true, severity: null, errorMessageKey: null, ruleId: null }
    },
    [rulesByField]
  )

  return { rules, rulesByField, validate, loading: isLoading }
}
