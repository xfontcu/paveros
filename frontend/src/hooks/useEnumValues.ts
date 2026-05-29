/**
 * useEnumValues — single source of truth para enums BD CHECK constraints.
 *
 * Concilio normativas 2026-05-29 + F9 endpoint /masters/enum-values.
 * Evita drift entre pydantic regex / BD CK_* / frontend hardcoded
 * (bug detectado 2026-05-29 en product_type).
 *
 * Alineado arquitectura enjambre Hub-Cajas: la misma definición de enums
 * vive en BD del Hub y se replica RO a cada caja.
 *
 * Uso:
 *   const { values, isLoading } = useEnumValues('engineering.products', 'product_type')
 *   <select>{values.map(v => <option key={v} value={v}>{t(`enum.product_type.${v}`)}</option>)}</select>
 */
import { useQuery } from '@tanstack/react-query'
import api from '../services/api'

interface EnumResponse {
  table: string
  column: string
  values: string[]
  raw_definition: string
}

export function useEnumValues(table: string, column: string) {
  const query = useQuery<EnumResponse>({
    queryKey: ['enum-values', table, column],
    queryFn: () =>
      api
        .get('/masters/enum-values', { params: { table, column } })
        .then(r => r.data),
    staleTime: 30 * 60 * 1000, // 30 min — enums BD rara vez cambian
    gcTime: 60 * 60 * 1000,
    enabled: Boolean(table && column),
  })

  return {
    values: query.data?.values ?? [],
    rawDefinition: query.data?.raw_definition ?? '',
    isLoading: query.isLoading,
    error: query.error,
  }
}
