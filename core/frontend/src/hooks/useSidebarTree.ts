/**
 * useSidebarTree — Hook para consumir /api/v1/sidebar/tree
 * ════════════════════════════════════════════════════════
 *
 * Carga el árbol del sidebar desde BD, construye la estructura padre→hijo
 * y expone helpers para reordenar/editar. Reemplaza el navGroups hardcoded.
 */
import { useState, useEffect, useCallback, useMemo } from 'react'
import api, { getErrorMessage } from '../services/api'
import { invalidateActiveRoutesCache } from './useActiveSidebarRoutes'

export interface SidebarItemFlat {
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
}

export interface SidebarItemTree extends SidebarItemFlat {
  children: SidebarItemTree[]
  depth: number
}

function buildTree(flat: SidebarItemFlat[]): SidebarItemTree[] {
  const byId = new Map<string, SidebarItemTree>()
  flat.forEach((it) => byId.set(it.id, { ...it, children: [], depth: 0 }))

  const roots: SidebarItemTree[] = []
  byId.forEach((node) => {
    if (node.parent_id && byId.has(node.parent_id)) {
      const parent = byId.get(node.parent_id)!
      node.depth = parent.depth + 1
      parent.children.push(node)
    } else {
      roots.push(node)
    }
  })

  const sortRec = (nodes: SidebarItemTree[]) => {
    nodes.sort((a, b) => a.order_index - b.order_index)
    nodes.forEach((n) => sortRec(n.children))
  }
  sortRec(roots)

  return roots
}

export function useSidebarTree(includeInactive = false) {
  const [flat, setFlat] = useState<SidebarItemFlat[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)

  const fetchTree = useCallback(async () => {
    setLoading(true)
    setError(null)
    try {
      const { data } = await api.get<{ items: SidebarItemFlat[] }>('/sidebar/tree', {
        params: { include_inactive: includeInactive },
      })
      setFlat(data.items ?? [])
    } catch (err) {
      setError(getErrorMessage(err))
    } finally {
      setLoading(false)
    }
  }, [includeInactive])

  useEffect(() => {
    void fetchTree()
  }, [fetchTree])

  const tree = useMemo(() => buildTree(flat), [flat])

  const reorder = useCallback(
    async (items: { id: string; parent_id: string | null; order_index: number }[]) => {
      await api.put('/sidebar/reorder', items)
      invalidateActiveRoutesCache()
      await fetchTree()
    },
    [fetchTree]
  )

  const updateItem = useCallback(
    async (id: string, patch: Partial<SidebarItemFlat>) => {
      await api.patch(`/sidebar/items/${id}`, patch)
      invalidateActiveRoutesCache()
      await fetchTree()
    },
    [fetchTree]
  )

  const createItem = useCallback(
    async (payload: Partial<SidebarItemFlat> & { label_i18n_key: string; default_label_es: string }) => {
      await api.post('/sidebar/items', payload)
      invalidateActiveRoutesCache()
      await fetchTree()
    },
    [fetchTree]
  )

  const deleteItem = useCallback(
    async (id: string) => {
      await api.delete(`/sidebar/items/${id}`)
      invalidateActiveRoutesCache()
      await fetchTree()
    },
    [fetchTree]
  )

  return { tree, flat, loading, error, refresh: fetchTree, reorder, updateItem, createItem, deleteItem }
}
