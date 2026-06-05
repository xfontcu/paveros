/**
 * CompanyContext - Carga dinámica de empresas y departamentos desde API
 *
 * Fuente backend: /api/v1/companies (mdm.v_companies_active)
 *                 /api/v1/departments (box00_adn.departments)
 *
 * Comportamiento:
 *  - Intenta fetch real al montar
 *  - Si falla (sin red, sin auth), cae a FALLBACK_* para no romper la UI
 *  - Ids son UUID strings (no INT) tras V263c migration
 */
import { createContext, useContext, useEffect, useState, type ReactNode } from 'react'
import api from '../services/api'
import { logger } from '../utils/logger'

// ---------- Tipos ----------
export interface Company {
  id: string
  code: string
  name: string
  short_name: string
  tax_id?: string
  is_headquarters?: boolean
  tier?: 'GROUP' | 'OPERATIVE' | 'SUBSIDIARY'
}

export interface Department {
  id: string
  code?: string
  name: string
  company_id: string
}

interface CompanyContextType {
  companies: Company[]
  departments: Department[]
  isLoading: boolean
  error: string | null
  refresh: () => Promise<void>
}

// ---------- Context ----------
const CompanyContext = createContext<CompanyContextType | undefined>(undefined)

// ---------- Fallback (red caída o usuario no autenticado) ----------
const FALLBACK_COMPANIES: Company[] = [
  { id: 'GRUPO', code: 'GP', name: 'Grupo Paver', short_name: 'Grupo', tier: 'GROUP', is_headquarters: true },
  { id: 'PAVER', code: 'PV', name: 'Paver', short_name: 'Paver', tier: 'OPERATIVE' },
  { id: 'RELEM', code: 'RL', name: 'Relem', short_name: 'Relem', tier: 'SUBSIDIARY' },
  { id: 'FONTIME', code: 'FT', name: 'Fontime', short_name: 'Fontime', tier: 'SUBSIDIARY' },
]

const FALLBACK_DEPARTMENTS: Department[] = []

// ---------- Provider ----------
export function CompanyProvider({ children }: { children: ReactNode }) {
  const [companies, setCompanies] = useState<Company[]>(FALLBACK_COMPANIES)
  const [departments, setDepartments] = useState<Department[]>(FALLBACK_DEPARTMENTS)
  const [isLoading, setIsLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)

  const fetchData = async () => {
    setIsLoading(true)
    setError(null)
    try {
      const [companiesRes, departmentsRes] = await Promise.all([
        api.get<Company[]>('/companies'),
        api.get<Department[]>('/departments'),
      ])
      if (Array.isArray(companiesRes.data) && companiesRes.data.length > 0) {
        setCompanies(companiesRes.data)
      }
      if (Array.isArray(departmentsRes.data)) {
        setDepartments(departmentsRes.data)
      }
    } catch (err) {
      logger.warn('CompanyContext: API fallback en uso:', err)
      setError(err instanceof Error ? err.message : 'Error desconocido')
      // Mantener FALLBACK_* — no romper UI
    } finally {
      setIsLoading(false)
    }
  }

  useEffect(() => {
    void fetchData()
     
  }, [])

  return (
    <CompanyContext.Provider value={{ companies, departments, isLoading, error, refresh: fetchData }}>
      {children}
    </CompanyContext.Provider>
  )
}

// ---------- Hooks ----------
export function useCompanies(): Company[] {
  const ctx = useContext(CompanyContext)
  if (!ctx) throw new Error('useCompanies debe usarse dentro de <CompanyProvider>')
  return ctx.companies
}

export function useDepartments(): Department[] {
  const ctx = useContext(CompanyContext)
  if (!ctx) throw new Error('useDepartments debe usarse dentro de <CompanyProvider>')
  return ctx.departments
}

export function useCompanyData(): CompanyContextType {
  const ctx = useContext(CompanyContext)
  if (!ctx) throw new Error('useCompanyData debe usarse dentro de <CompanyProvider>')
  return ctx
}
