/**
 * useSidebarAccessMap — Hook para sidebar adaptativo per empresa + device
 * ═══════════════════════════════════════════════════════════════════════
 *
 * ADR-015 F4: consume `/api/v1/ui/sidebar-extended?current_company_id=...`
 * y devuelve un Map<route, AccessInfo> que `MainLayout` consulta por cada
 * item del `navGroups` para decidir visible/readonly/hidden.
 *
 * Reactivo a:
 *   - `activeCompany.id` (TanStack Query rerun automático en cambio)
 *   - `deviceProfile.profile_code`
 *
 * Comportamiento:
 *   - access_mode = 'editable' → render normal
 *   - access_mode = 'readonly' → render gris no clickable (custodia Pàver)
 *   - access_mode = 'hidden'   → no render
 *   - device_match = 0          → no render (perfil dispositivo incompatible)
 */
import { useQuery } from '@tanstack/react-query'
import { useMemo } from 'react'
import api from '../services/api/core'
import { useApp } from '../contexts/AppContext'
import { useDeviceProfile } from './useDeviceProfile'

export type AccessMode = 'editable' | 'readonly' | 'hidden'

export interface SidebarExtendedItem {
  id: string
  parent_id: string | null
  label_i18n_key: string
  default_label_es: string
  icon: string | null
  route: string | null
  order_index: number
  min_security_level: number
  required_permission: string | null
  company_id: string | null
  is_active: boolean
  is_separator: boolean
  badge_type: string | null
  readonly_for_other_companies: boolean
  required_device_profile: string | null
  feature_flag: string | null
  access_mode: AccessMode
  device_match: number
}

export interface RouteAccessInfo {
  accessMode: AccessMode
  deviceMatch: boolean
  itemId: string
  readonlyForOtherCompanies: boolean
}

/** Hook principal: Map<route, RouteAccessInfo> reactivo a empresa activa */
export function useSidebarAccessMap() {
  const { activeCompany } = useApp()
  const { currentProfile } = useDeviceProfile()

  const currentCompanyId = activeCompany?.id ?? null
  const deviceProfileCode = currentProfile?.profile_code ?? null

  const { data: items = [], isLoading } = useQuery<SidebarExtendedItem[]>({
    queryKey: ['ui', 'sidebar-extended', currentCompanyId, deviceProfileCode],
    queryFn: async () => {
      const { data } = await api.get<{ items: SidebarExtendedItem[] } | SidebarExtendedItem[]>(
        '/ui/sidebar-extended',
        {
          params: {
            current_company_id: currentCompanyId,
            device_profile: deviceProfileCode,
          },
        }
      )
      return Array.isArray(data) ? data : data.items
    },
    staleTime: 1000 * 30,
  })

  // Map por route (las hardcoded en MainLayout matchean por route string)
  const accessByRoute = useMemo(() => {
    const map = new Map<string, RouteAccessInfo>()
    items.forEach((it) => {
      if (!it.route) return
      map.set(it.route, {
        accessMode: it.access_mode,
        deviceMatch: it.device_match === 1,
        itemId: it.id,
        readonlyForOtherCompanies: it.readonly_for_other_companies,
      })
    })
    return map
  }, [items])

  // Map por label_i18n_key (para grupos/headers sin route propia, ej 'sections.engineering')
  // Permite ocultar GRUPO entero del sidebar hardcoded cuando su titleKey esta hidden.
  const accessByLabelKey = useMemo(() => {
    const map = new Map<string, RouteAccessInfo>()
    items.forEach((it) => {
      map.set(it.label_i18n_key, {
        accessMode: it.access_mode,
        deviceMatch: it.device_match === 1,
        itemId: it.id,
        readonlyForOtherCompanies: it.readonly_for_other_companies,
      })
    })
    return map
  }, [items])

  // Set de rutas visibles (access_mode != 'hidden' && device_match)
  const visibleRoutes = useMemo(() => {
    const set = new Set<string>()
    items.forEach((it) => {
      if (!it.route) return
      if (it.access_mode === 'hidden') return
      if (it.device_match !== 1) return
      set.add(it.route)
    })
    return set
  }, [items])

  return {
    items,
    accessByRoute,
    accessByLabelKey,
    visibleRoutes,
    loading: isLoading,
  }
}

/** Helper conveniente para preguntar por una ruta específica */
export function useRouteAccess(route: string | null | undefined): RouteAccessInfo | null {
  const { accessByRoute } = useSidebarAccessMap()
  if (!route) return null
  return accessByRoute.get(route) ?? null
}
