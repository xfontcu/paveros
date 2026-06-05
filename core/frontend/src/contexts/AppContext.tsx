/**
 * AppContext - Contexto de aplicación: empresa y departamento activos
 * PaverBD
 *
 * Permite cambiar empresa/departamento sin re-login.
 * Persiste en sessionStorage (RLS security). Se usa en header y filtros de datos.
 * Usa CompanyContext para empresas/departamentos dinámicos.
 */
import { createContext, useContext, useState, useEffect, useCallback, type ReactNode } from 'react'
import { useAuth } from './AuthContext'
import { useCompanies, useDepartments, type Company, type Department } from './CompanyContext'

interface AppState {
  /** Empresa activa (null = todas / Grupo Paver) */
  activeCompany: Company | null
  /** Departamento activo (null = todos) */
  activeDepartment: Department | null
  /** Lista de empresas del grupo */
  companies: Company[]
  /** Departamentos de la empresa activa */
  departments: Department[]
  /** Panel IA abierto */
  aiPanelOpen: boolean
  /** Sidebar colapsado */
  sidebarCollapsed: boolean
  setActiveCompany: (c: Company | null) => void
  setActiveDepartment: (d: Department | null) => void
  setAiPanelOpen: (open: boolean) => void
  setSidebarCollapsed: (collapsed: boolean) => void
}


const STORAGE_COMPANY_KEY = 'paver_active_company'
const STORAGE_DEPARTMENT_KEY = 'paver_active_department'
const STORAGE_AI_PANEL_KEY = 'paver_ai_panel_open'
const STORAGE_SIDEBAR_KEY = 'paver_sidebar_collapsed'

// ---------- Context ----------
const AppContext = createContext<AppState | undefined>(undefined)

export function AppProvider({ children }: { children: ReactNode }) {
  const { user } = useAuth()
  const companiesAvailable = useCompanies()
  const departmentsAvailable = useDepartments()

  const [activeCompany, setActiveCompanyState] = useState<Company | null>(() => {
    try {
      const stored = sessionStorage.getItem(STORAGE_COMPANY_KEY)
      if (stored) return JSON.parse(stored)
    } catch { /* noop */ }
    return null
  })

  const [activeDepartment, setActiveDepartmentState] = useState<Department | null>(() => {
    try {
      const stored = sessionStorage.getItem(STORAGE_DEPARTMENT_KEY)
      if (stored) return JSON.parse(stored)
    } catch { /* noop */ }
    return null
  })

  const [aiPanelOpen, setAiPanelOpenState] = useState(() => {
    // Default abierto en pantallas grandes (lg+ 1024px+) ignorando storage stale.
    // En pantallas pequenas (<1024px) cerrado por default para no comprimir el contenido.
    try {
      if (typeof window !== 'undefined' && window.innerWidth >= 1024) return true
      const stored = sessionStorage.getItem(STORAGE_AI_PANEL_KEY)
      return stored !== 'false'
    } catch { return true }
  })

  const [sidebarCollapsed, setSidebarCollapsedState] = useState(() => {
    // Default expandido en pantallas grandes (lg+ 1024px+).
    // En pantallas pequenas el sidebar se muestra como drawer (sidebarOpen) y este flag no aplica.
    try {
      // En lg+ ignoramos cualquier valor stale de storage que diga "collapsed" -
      // el user debe ver el menu completo en pantalla grande por default.
      // El usuario puede colapsar manualmente con el chevron y el toggle del hamburger.
      if (typeof window !== 'undefined' && window.innerWidth >= 1024) return false
      const stored = sessionStorage.getItem(STORAGE_SIDEBAR_KEY)
      if (stored === null) return false
      return stored === 'true'
    } catch { return false }
  })

  // Departamentos filtrados por empresa activa (desde CompanyContext)
  // 'GRUPO' (anteriormente id=10) = grupo holding, ve todos los departamentos
  const departments = activeCompany && activeCompany.id !== 'GRUPO' && activeCompany.code !== 'GP'
    ? departmentsAvailable.filter(d => d.company_id === activeCompany.id)
    : departmentsAvailable

  const setActiveCompany = useCallback((c: Company | null) => {
    setActiveCompanyState(c)
    setActiveDepartmentState(null) // Reset departamento al cambiar empresa
    try {
      if (c) sessionStorage.setItem(STORAGE_COMPANY_KEY, JSON.stringify(c))
      else sessionStorage.removeItem(STORAGE_COMPANY_KEY)
      sessionStorage.removeItem(STORAGE_DEPARTMENT_KEY)
    } catch { /* noop */ }
  }, [])

  const setActiveDepartment = useCallback((d: Department | null) => {
    setActiveDepartmentState(d)
    try {
      if (d) sessionStorage.setItem(STORAGE_DEPARTMENT_KEY, JSON.stringify(d))
      else sessionStorage.removeItem(STORAGE_DEPARTMENT_KEY)
    } catch { /* noop */ }
  }, [])

  const setAiPanelOpen = useCallback((open: boolean) => {
    setAiPanelOpenState(open)
    try { sessionStorage.setItem(STORAGE_AI_PANEL_KEY, String(open)) } catch { /* noop */ }
  }, [])

  const setSidebarCollapsed = useCallback((collapsed: boolean) => {
    setSidebarCollapsedState(collapsed)
    try { sessionStorage.setItem(STORAGE_SIDEBAR_KEY, String(collapsed)) } catch { /* noop */ }
  }, [])

  // Inicializar empresa del usuario si no tiene selección (desde CompanyContext dinámico)
  useEffect(() => {
    if (user && !activeCompany) {
      const userCompany = companiesAvailable.find(c => String(c.id) === String(user.company_id))
      if (userCompany) setActiveCompany(userCompany)
    }
  }, [user, activeCompany, setActiveCompany, companiesAvailable])

  return (
    <AppContext.Provider value={{
      activeCompany,
      activeDepartment,
      companies: companiesAvailable,
      departments,
      aiPanelOpen,
      sidebarCollapsed,
      setActiveCompany,
      setActiveDepartment,
      setAiPanelOpen,
      setSidebarCollapsed,
    }}>
      {children}
    </AppContext.Provider>
  )
}

export function useApp(): AppState {
  const ctx = useContext(AppContext)
  if (!ctx) throw new Error('useApp debe usarse dentro de <AppProvider>')
  return ctx
}
