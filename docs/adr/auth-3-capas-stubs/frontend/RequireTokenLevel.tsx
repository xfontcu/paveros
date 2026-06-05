/**
 * ADR-043 implementación — Routing guard cascade.
 *
 * SKELETON — NO APLICAR. Propuesta para Sprint 3.
 *
 * Uso:
 *   <Route element={<RequireTokenLevel level="EMPRESA" />}>
 *     <Route path="/dashboard" element={<Dashboard />} />
 *   </Route>
 *
 *   <Route element={<RequireTokenLevel level="GRUPO" />}>
 *     <Route path="/cross-empresa" element={<CrossEmpresaView />} />
 *   </Route>
 *
 * Si el nivel actual < required, redirige al wizard de upgrade
 * correspondiente sin obligar a re-login desde Step 1.
 */
import { useEffect, useState } from 'react'
import { Navigate, Outlet, useLocation } from 'react-router-dom'
import { authServiceCascade, hasMinimumLevel, type AuthLevel, type WhoAmIResponse } from '../services/authServiceCascade'
// import { useAuthCascadeStore } from '../stores/authCascadeStore'

interface RequireTokenLevelProps {
  level: AuthLevel
}

export default function RequireTokenLevel({ level }: RequireTokenLevelProps) {
  const location = useLocation()
  const [whoami, setWhoami] = useState<WhoAmIResponse | null>(null)
  const [loading, setLoading] = useState(true)

  useEffect(() => {
    let cancelled = false
    async function check() {
      try {
        const data = await authServiceCascade.whoami()
        if (!cancelled) {
          setWhoami(data)
          setLoading(false)
        }
      } catch (err) {
        if (!cancelled) {
          setWhoami(null)
          setLoading(false)
        }
      }
    }
    check()
    return () => { cancelled = true }
  }, [])

  if (loading) {
    return <div className="auth-checking">Verificando sesión cascade...</div>
  }

  // Sin sesión → /login-3-capas
  if (!whoami) {
    return <Navigate to="/login-3-capas" state={{ from: location }} replace />
  }

  // Nivel suficiente → render children
  if (hasMinimumLevel(whoami.level, level)) {
    return <Outlet />
  }

  // Nivel insuficiente → redirigir a upgrade correspondiente
  // Sin necesidad de re-login Step 1: ya tenemos token-dept válido.
  const upgradeRoute = level === 'EMPRESA'
    ? '/auth-cascade/upgrade-empresa'
    : '/auth-cascade/upgrade-grupo'

  return <Navigate to={upgradeRoute} state={{ from: location }} replace />
}
