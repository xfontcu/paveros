/**
 * useCategoryKPIs.ts
 * Hook TanStack Query para KPIs e ítems por categoría PaverOS Recambios.
 * ADR-004 Decisión 2: 4 categorías formales con ciclos de vida propios.
 * ADR-004 Decisión 3: cada categoría tiene su ciclo específico (utillaje vinculado a pieza).
 */

import { useQuery } from '@tanstack/react-query'
import { getKPIs, listItemsByCategory } from '../../api/paveros/categoriesApi'
import type { ListItemsParams } from '../../api/paveros/categoriesApi'
import type { CategoriaRecambio } from '../../mocks/paverosDashboardMocks'

/** Clave base para KPIs por categoría */
export const CATEGORY_KPIS_KEY = 'category-kpis'

/** Clave base para ítems por categoría */
export const CATEGORY_ITEMS_KEY = 'category-items'

/**
 * Hook: KPIs agregados para una categoría específica.
 * @param categoria - Una de las 4 categorías formales ADR-004 §2
 */
export function useCategoryKPIs(categoria: CategoriaRecambio) {
  return useQuery({
    queryKey: [CATEGORY_KPIS_KEY, categoria],
    queryFn: () => getKPIs(categoria),
    staleTime: 60_000,     // KPIs son menos volátiles, 1 min antes de refetch
    refetchOnWindowFocus: false,
  })
}

/**
 * Hook: lista de ítems filtrada para una categoría.
 * @param categoria - Categoría a listar
 * @param params - Filtros opcionales (estado, subtipo, search, paginación)
 */
export function useCategoryItems(
  categoria: CategoriaRecambio,
  params: ListItemsParams = {}
) {
  return useQuery({
    queryKey: [CATEGORY_ITEMS_KEY, categoria, params],
    queryFn: () => listItemsByCategory(categoria, params),
    staleTime: 30_000,
    enabled: categoria !== 'recambio',  // recambio usa el dashboard existente
  })
}

/**
 * Hook combinado: KPIs + ítems para componentes de categoría.
 * Devuelve ambas queries para uso en paneles de detalle.
 */
export function useCategoryData(
  categoria: CategoriaRecambio,
  itemParams: ListItemsParams = {}
) {
  const kpisQuery = useCategoryKPIs(categoria)
  const itemsQuery = useCategoryItems(categoria, itemParams)

  return {
    kpis: kpisQuery.data,
    items: itemsQuery.data,
    isLoadingKpis: kpisQuery.isLoading,
    isLoadingItems: itemsQuery.isLoading,
    errorKpis: kpisQuery.error,
    errorItems: itemsQuery.error,
    refetchKpis: kpisQuery.refetch,
    refetchItems: itemsQuery.refetch,
  }
}
