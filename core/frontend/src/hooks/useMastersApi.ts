/**
 * Masters API Hooks - useMastersApi
 *
 * React Query wrappers para datos de referencia (maestros).
 * Maneja materiales, recubrimientos, proveedores, ubicaciones, tipos de proceso, líneas de prensa.
 */
import { useQuery } from '@tanstack/react-query'
import { mastersApi, QUERY_KEYS } from '../api'

/**
 * Hook para obtener lista de materiales
 */
export function useMaterials() {
  return useQuery({
    queryKey: QUERY_KEYS.masters.materials(),
    queryFn: () => mastersApi.getMaterials(),
    staleTime: 24 * 60 * 60 * 1000,
  })
}

/**
 * Hook para obtener lista de recubrimientos
 */
export function useCoatings() {
  return useQuery({
    queryKey: QUERY_KEYS.masters.coatings(),
    queryFn: () => mastersApi.getCoatings(),
    staleTime: 24 * 60 * 60 * 1000,
  })
}

/**
 * Hook para obtener lista de proveedores
 */
export function useSuppliers() {
  return useQuery({
    queryKey: QUERY_KEYS.masters.suppliers(),
    queryFn: () => mastersApi.getSuppliers(),
    staleTime: 24 * 60 * 60 * 1000,
  })
}

/**
 * Hook para obtener lista de ubicaciones
 */
export function useLocations() {
  return useQuery({
    queryKey: QUERY_KEYS.masters.locations(),
    queryFn: () => mastersApi.getLocations(),
    staleTime: 24 * 60 * 60 * 1000,
  })
}

/**
 * Hook para obtener tipos de proceso
 */
export function useProcessTypes() {
  return useQuery({
    queryKey: QUERY_KEYS.masters.processTypes(),
    queryFn: () => mastersApi.getProcessTypes(),
    staleTime: 24 * 60 * 60 * 1000,
  })
}

/**
 * Hook para obtener líneas de prensa
 */
export function usePressLines() {
  return useQuery({
    queryKey: QUERY_KEYS.masters.pressLines(),
    queryFn: () => mastersApi.getPressLines(),
    staleTime: 24 * 60 * 60 * 1000,
  })
}
