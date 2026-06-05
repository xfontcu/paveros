/**
 * usePanelLayout — V513 panels redimensionables persistentes (2026-05-27).
 *
 * Director: ventanas de la pantalla deben poder redimensionarse por el usuario
 * y la configuración persiste para futuras sesiones.
 *
 * Estrategia:
 *   1. localStorage caché (sin latencia de carga).
 *   2. Background fetch GET /ui/layouts al mount → si difiere, override local.
 *   3. setLayout(partial) → merge → localStorage → debounce 2s → PUT BD.
 *
 * Layout JSON ejemplo:
 *   {
 *     "sidebarLeftWidth": 224,
 *     "aiPanelWidth": 288,
 *     "sidebarCollapsed": false,
 *     "aiPanelOpen": false
 *   }
 */
import { useCallback, useEffect, useRef, useState } from 'react'
import api from '../services/api/core'

const LS_KEY = 'paveros.panel_layout.v1'

export interface PanelLayout {
  sidebarLeftWidth?: number
  aiPanelWidth?: number
  sidebarCollapsed?: boolean
  aiPanelOpen?: boolean
  // extensible: cualquier otro panel/ventana
  [key: string]: number | boolean | string | undefined
}

const defaultLayout: PanelLayout = {
  sidebarLeftWidth: 224,
  aiPanelWidth: 288,
  sidebarCollapsed: false,
  aiPanelOpen: false,
}

function readLocalStorage(): PanelLayout {
  try {
    const raw = localStorage.getItem(LS_KEY)
    if (raw) return { ...defaultLayout, ...JSON.parse(raw) }
  } catch {
    // localStorage no disponible / JSON corrupto → defaults
  }
  return { ...defaultLayout }
}

function writeLocalStorage(layout: PanelLayout): void {
  try {
    localStorage.setItem(LS_KEY, JSON.stringify(layout))
  } catch {
    // localStorage full / privacy mode → ignorar
  }
}

export default function usePanelLayout() {
  const [layout, setLayoutState] = useState<PanelLayout>(readLocalStorage)
  const debounceRef = useRef<ReturnType<typeof setTimeout> | null>(null)
  const initialFetchDoneRef = useRef(false)

  // Background fetch BD on mount (override local si difiere)
  useEffect(() => {
    if (initialFetchDoneRef.current) return
    initialFetchDoneRef.current = true
    ;(async () => {
      try {
        const resp = await api.get<{ layout: PanelLayout }>('/api/v1/ui/layouts')
        const fromDb = resp.data?.layout ?? {}
        if (Object.keys(fromDb).length > 0) {
          const merged = { ...defaultLayout, ...fromDb }
          setLayoutState(merged)
          writeLocalStorage(merged)
        }
      } catch {
        // si BD falla → seguir con localStorage (sin bloquear UX)
      }
    })()
  }, [])

  // Persiste cambios → localStorage instant + BD debounce 2s
  const setLayout = useCallback((partial: Partial<PanelLayout>) => {
    setLayoutState((prev) => {
      const next = { ...prev, ...partial }
      writeLocalStorage(next)
      if (debounceRef.current) clearTimeout(debounceRef.current)
      debounceRef.current = setTimeout(() => {
        api.put('/api/v1/ui/layouts', { layout: next }).catch(() => {
          // sync BD failed → mantener local OK
        })
      }, 2000)
      return next
    })
  }, [])

  // Cleanup debounce on unmount
  useEffect(() => () => {
    if (debounceRef.current) clearTimeout(debounceRef.current)
  }, [])

  return { layout, setLayout }
}
