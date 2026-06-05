/**
 * useActiveSidebarRoutes — Hook ligero para filtrar el sidebar hardcoded
 * ══════════════════════════════════════════════════════════════════════
 *
 * Lee `/api/v1/sidebar/tree` y devuelve un Set con las rutas que están
 * activas en BD (`nexus.sidebar_items.is_active = 1`).
 *
 * MainLayout usa este Set para ocultar items hardcoded cuya ruta NO está
 * en BD activa. Esto permite al L6 desactivar "items inventados" desde
 * /sidebar-editor sin tocar código, y los cambios se propagan a todos
 * los usuarios en la próxima carga.
 *
 * Failsafe (ADR-010 A4.1, 2026-05-20):
 * - Antes: si BD fallaba devolvía `null` → MainLayout mostraba TODO
 *   (operario L1 podía ver items de admin si BD estaba vacía).
 * - Ahora: si BD falla / vacía → devolvemos `CORE_FALLBACK_ROUTES` con
 *   sólo las rutas esenciales que cualquier usuario autenticado necesita.
 *   Seguridad sobre comodidad: nadie ve más de lo que debería en caso de
 *   error de red.
 */
const CORE_FALLBACK_ROUTES = new Set<string>([
  '/',                  // home
  '/portal',            // landing operarios L1-L2
  '/dashboard',         // dashboard L3+
  '/change-password',   // siempre accesible para cumplir politicas
  '/settings/mfa',      // siempre accesible para enrolar 2FA
])
import { useEffect, useState } from 'react'
import api from '../services/api/core'

interface SidebarItemMinimal {
  route: string | null
  is_active: boolean
}

// Cache global: no refetch en cada re-render / route change
let cachedSet: Set<string> | null = null
let cachePromise: Promise<Set<string> | null> | null = null

async function fetchActiveRoutes(): Promise<Set<string> | null> {
  if (cachedSet) return cachedSet
  if (cachePromise) return cachePromise

  cachePromise = (async () => {
    try {
      const { data } = await api.get<{ items: SidebarItemMinimal[] }>('/sidebar/tree', {
        params: { include_inactive: false },
      })
      const items = data.items ?? []
      if (items.length === 0) {
        // BD vacía → fallback core mínimo (ADR-010 A4.1). NO cacheamos:
        // próxima carga reintentará leer BD por si fue un estado transitorio.
        return CORE_FALLBACK_ROUTES
      }
      const set = new Set<string>()
      items.forEach((it) => {
        if (it.route && it.is_active) set.add(it.route)
      })
      cachedSet = set
      return set
    } catch {
      // Error red / BD inaccesible → fallback core mínimo (ADR-010 A4.1).
      // NO cacheamos: próxima carga reintentará leer BD.
      return CORE_FALLBACK_ROUTES
    } finally {
      cachePromise = null
    }
  })()

  return cachePromise
}

/** Invalidar caché (llamar desde SidebarEditorPage tras cada mutación) */
export function invalidateActiveRoutesCache() {
  cachedSet = null
  cachePromise = null
}

/**
 * @returns `null` mientras carga / en error / BD vacía (fallback: mostrar todo).
 *          `Set<string>` con rutas activas cuando BD responde con datos.
 */
export function useActiveSidebarRoutes(): Set<string> | null {
  const [routes, setRoutes] = useState<Set<string> | null>(cachedSet)

  useEffect(() => {
    let cancelled = false
    void fetchActiveRoutes().then((s) => {
      if (!cancelled) setRoutes(s)
    })
    return () => {
      cancelled = true
    }
  }, [])

  return routes
}
