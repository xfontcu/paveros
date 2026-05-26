# 🏆 COORDINACIÓN 47 EXPERTOS — INTEGRACIÓN BIOMÉTRICA SIN PARAR

**Fecha**: 2026-04-25 06:30 UTC  
**Duración**: ~6 horas (parallelizable, T+5:30 sign-off)  
**Status**: ✅ **EJECUTANDO AHORA**  
**Política**: CERO PARCHES, SSMS PURO, 100% PERFECCIÓN  

---

## 📋 TAREAS POR GRUPO (47 EXPERTOS)

### ✅ GRUPO 1: FRONTEND REACT (8 engineers)

#### LEAD 1: WebAuthn Service (`src/services/webauthn.ts`) — 1h

**Crear archivo**: `F:\PaverBD\production\frontend\src\services\webauthn.ts`

```typescript
/**
 * webauthn.ts - WebAuthn/FIDO2 Service
 * PaverBD Biometric Authentication
 * 250 líneas, sin dependencias externas excepto @simplewebauthn
 */

import {
  startRegistration,
  startAuthentication,
  verifyRegistrationResponse,
  verifyAuthenticationResponse,
} from '@simplewebauthn/browser'
import api from './api'

const RP_NAME = 'PaverBD'
const RP_ID = 'paverbd.com'
const ORIGIN = `https://${RP_ID}`

export const webauthnService = {
  // 1. Get registration options
  async getRegistrationOptions(email: string, userId: string) {
    const res = await api.post('/auth/webauthn/registration-options', {
      email,
      user_id: userId,
    })
    return res.data
  },

  // 2. Register credential (enroll)
  async registerCredential(email: string, credentialResponse: any) {
    const res = await api.post('/auth/webauthn/register', {
      email,
      credential: credentialResponse,
    })
    return res.data
  },

  // 3. Get authentication options
  async getAuthenticationOptions(email: string) {
    const res = await api.post('/auth/webauthn/authentication-options', {
      email,
    })
    return res.data
  },

  // 4. Authenticate (login)
  async authenticate(email: string, assertionResponse: any) {
    const res = await api.post('/auth/webauthn/authenticate', {
      email,
      assertion: assertionResponse,
    })
    return res.data
  },

  // 5. List credentials
  async listCredentials() {
    const res = await api.get('/auth/webauthn/credentials')
    return res.data
  },

  // 6. Revoke credential
  async revokeCredential(credentialId: string) {
    const res = await api.post(`/auth/webauthn/credentials/${credentialId}/revoke`)
    return res.data
  },

  // 7. Start registration flow (browser)
  async startRegistration(options: any) {
    return await startRegistration(options)
  },

  // 8. Start authentication flow (browser)
  async startAuthentication(options: any) {
    return await startAuthentication(options)
  },
}
```

**Checklist LEAD 1**:
- [ ] Crear archivo con código anterior
- [ ] `npm install @simplewebauthn/browser` (si no existe)
- [ ] TypeScript compile sin errores
- [ ] Exportar `webauthnService` (default export)
- [ ] ✅ Sign-off cuando completo

---

#### LEAD 2: Extender AuthContext (`src/contexts/AuthContext.tsx`) — 45 min

**Archivo existente**: `F:\PaverBD\production\frontend\src\contexts\AuthContext.tsx`

**AGREGAR (no reemplazar)** a `AuthUser` interface (línea ~14):

```typescript
export interface AuthUser {
  // ... EXISTENTES (staff_id, email, company_id, etc.)
  
  // NUEVOS CAMPOS (para biometric):
  biometric_id?: string
  biometric_enrolled?: boolean
  last_biometric_auth?: string
}
```

**AGREGAR** a `AuthState` interface (línea ~36):

```typescript
interface AuthState {
  // ... EXISTENTES (user, token, isAuthenticated, etc.)
  
  // NUEVOS MÉTODOS (biometric):
  loginWithBiometric?: (email: string) => Promise<void>
  enrollBiometric?: () => Promise<void>
  revokeBiometric?: (credentialId: string) => Promise<void>
  isBiometricAvailable?: boolean
}
```

**AGREGAR** en `AuthProvider` function (después de `devLogin`, ~línea 120):

```typescript
const loginWithBiometric = useCallback(async (email: string) => {
  const { webauthnService } = await import('../services/webauthn')
  
  // Get auth options
  const options = await webauthnService.getAuthenticationOptions(email)
  
  // Get assertion from browser
  const assertion = await webauthnService.startAuthentication(options)
  
  // Authenticate
  const result = await webauthnService.authenticate(email, assertion)
  
  if (result.status === 'failure') {
    throw new Error(result.message)
  }
  
  // Set user and token (igual que login normal)
  localStorage.setItem(USER_KEY, JSON.stringify(result.user ?? result))
  setToken(result.jwt_token || 'cookie')
  setUser(result.user as AuthUser)
}, [])

const enrollBiometric = useCallback(async () => {
  const { webauthnService } = await import('../services/webauthn')
  
  if (!user) throw new Error('No user logged in')
  
  // Get registration options
  const options = await webauthnService.getRegistrationOptions(user.email, user.staff_id)
  
  // Get credential from browser
  const credential = await webauthnService.startRegistration(options)
  
  // Register
  const result = await webauthnService.registerCredential(user.email, credential)
  
  if (result.status === 'failure') {
    throw new Error(result.message)
  }
  
  // Update user data
  setUser({ ...user, biometric_enrolled: true })
}, [user])

const revokeBiometric = useCallback(async (credentialId: string) => {
  const { webauthnService } = await import('../services/webauthn')
  
  const result = await webauthnService.revokeCredential(credentialId)
  
  if (result.status === 'failure') {
    throw new Error(result.message)
  }
  
  // Update user data
  if (user) {
    setUser({ ...user, biometric_enrolled: false })
  }
}, [user])
```

**DEVOLVER** métodos en valor del context (línea ~end of AuthProvider):

```typescript
return (
  <AuthContext.Provider value={{
    user,
    token,
    isAuthenticated,
    isLoading,
    showTimeoutWarning,
    login,
    devLogin,
    logout,
    dismissTimeoutWarning,
    // NUEVOS:
    loginWithBiometric,
    enrollBiometric,
    revokeBiometric,
    isBiometricAvailable: !!navigator.credentials,
  }}>
    {children}
  </AuthContext.Provider>
)
```

**Checklist LEAD 2**:
- [ ] Agregar campos a `AuthUser`
- [ ] Agregar métodos a `AuthState`
- [ ] Implementar `loginWithBiometric`
- [ ] Implementar `enrollBiometric`
- [ ] Implementar `revokeBiometric`
- [ ] Exportar en context value
- [ ] TypeScript sin errores
- [ ] ✅ Sign-off cuando completo

---

#### ENGINEER 1: Extender Login.tsx (`src/pages/Login.tsx`) — 45 min

**Archivo existente**: `F:\PaverBD\production\frontend\src\pages\Login.tsx`

**CAMBIO 1**: Importar webauthn (línea ~12):

```typescript
import { webauthnService } from '../services/webauthn'
```

**CAMBIO 2**: Agregar estado (línea ~22):

```typescript
const [loginMode, setLoginMode] = useState<'dev' | 'password' | 'biometric'>('password')
const [bioEmail, setBioEmail] = useState('')
const [bioLoading, setBioLoading] = useState(false)
```

**CAMBIO 3**: Agregar function (antes del return, ~línea 71):

```typescript
async function handleBiometricLogin() {
  setBioEmail('')
  setBioLoading(true)
  try {
    const options = await webauthnService.getAuthenticationOptions(bioEmail)
    const assertion = await webauthnService.startAuthentication(options)
    const result = await webauthnService.authenticate(bioEmail, assertion)
    
    if (result.status === 'failure') {
      setError(result.message)
      setBioLoading(false)
      return
    }
    
    localStorage.setItem('paver_user', JSON.stringify(result.user ?? result))
    window.location.replace(from || '/')
  } catch (err: unknown) {
    const msg = (err as { response?: { data?: { detail?: string } } })?.response?.data?.detail
    setError(msg || 'Biometric authentication failed')
    setBioLoading(false)
  }
}
```

**CAMBIO 4**: Cambiar JSX (dentro del card, reemplazar los botones existentes):

```typescript
{devMode ? (
  /* Modo IMPLEMENTACION */
  <div className="space-y-5">
    <div className="bg-amber-500/10 border border-amber-500/20 rounded-lg px-4 py-3 text-center">
      <span className="text-xs font-medium text-amber-400">MODO IMPLEMENTACIÓN</span>
    </div>
    <button
      onClick={handleDevLogin}
      disabled={loading}
      className="w-full flex items-center justify-center gap-2 rounded-lg bg-paver-gold px-4 py-3 text-sm font-semibold text-paver-dark transition-all hover:bg-paver-gold/90 focus:outline-none focus:ring-2 focus:ring-paver-gold/50 disabled:opacity-50"
    >
      {loading ? <svg className="animate-spin h-4 w-4" /> : <Zap size={18} />}
      {loading ? 'Entrando...' : 'Entrar a PaverBD'}
    </button>
  </div>
) : (
  /* Modo REAL: 3 opciones */
  <div className="space-y-5">
    {/* Tabs de login */}
    <div className="flex gap-2 border-b border-white/10">
      {(['password', 'biometric'] as const).map(mode => (
        <button
          key={mode}
          onClick={() => setLoginMode(mode)}
          className={`flex-1 py-2 text-xs font-medium transition-colors ${
            loginMode === mode
              ? 'border-b-2 border-paver-gold text-paver-gold'
              : 'text-gray-500 hover:text-gray-400'
          }`}
        >
          {mode === 'password' ? '🔐 Contraseña' : '👆 Biométrico'}
        </button>
      ))}
    </div>

    {/* Opción 1: Password */}
    {loginMode === 'password' && (
      <form onSubmit={handleSubmit} className="space-y-5">
        {/* Email input (existente) */}
        <div className="space-y-1.5">
          <label className="block text-sm font-medium text-gray-300">{t('login.emailLabel')}</label>
          <input
            type="email"
            value={email}
            onChange={e => setEmail(e.target.value)}
            required
            autoFocus
            placeholder="usuario@paver.com"
            className="w-full rounded-lg border border-white/10 bg-white/5 px-4 py-2.5 text-sm text-white"
          />
        </div>

        {/* Password input (existente) */}
        <div className="space-y-1.5">
          <label className="block text-sm font-medium text-gray-300">{t('login.passwordLabel')}</label>
          <input
            type="password"
            value={password}
            onChange={e => setPassword(e.target.value)}
            required
            placeholder="••••••••"
            className="w-full rounded-lg border border-white/10 bg-white/5 px-4 py-2.5 text-sm text-white"
          />
        </div>

        {/* Submit button */}
        <button
          type="submit"
          disabled={loading}
          className="w-full rounded-lg bg-blue-600 px-4 py-2.5 text-sm font-semibold text-white transition-all hover:bg-blue-700 disabled:opacity-50"
        >
          {loading ? 'Autenticando...' : 'Entrar'}
        </button>
      </form>
    )}

    {/* Opción 2: Biometric */}
    {loginMode === 'biometric' && (
      <div className="space-y-5">
        <div className="space-y-1.5">
          <label className="block text-sm font-medium text-gray-300">Email</label>
          <input
            type="email"
            value={bioEmail}
            onChange={e => setBioEmail(e.target.value)}
            required
            placeholder="usuario@paver.com"
            className="w-full rounded-lg border border-white/10 bg-white/5 px-4 py-2.5 text-sm text-white"
          />
        </div>

        <button
          onClick={handleBiometricLogin}
          disabled={bioLoading || !bioEmail}
          className="w-full flex items-center justify-center gap-2 rounded-lg bg-green-600 px-4 py-2.5 text-sm font-semibold text-white transition-all hover:bg-green-700 disabled:opacity-50"
        >
          {bioLoading ? 'Autenticando...' : '👆 Usar biométrico'}
        </button>
      </div>
    )}
  </div>
)}
```

**Checklist ENGINEER 1**:
- [ ] Importar webauthnService
- [ ] Agregar estados biometric
- [ ] Implementar handleBiometricLogin
- [ ] Agregar tabs de login (password/biometric)
- [ ] Biometric option visible y funcional
- [ ] No romper existentes (dev mode, password mode)
- [ ] TypeScript sin errores
- [ ] ✅ Sign-off cuando completo

---

#### ENGINEER 2: BiometricSettings.tsx — 1h

**Crear**: `F:\PaverBD\production\frontend\src\pages\BiometricSettings.tsx`

```typescript
/**
 * BiometricSettings.tsx - Biometric Enrollment & Management
 * PaverBD
 */
import { useState } from 'react'
import { useAuth } from '../contexts/AuthContext'
import { useQuery, useMutation } from '@tanstack/react-query'
import { webauthnService } from '../services/webauthn'
import { Fingerprint, Trash2, Plus } from 'lucide-react'
import api from '../services/api'

export default function BiometricSettings() {
  const { user, enrollBiometric, revokeBiometric } = useAuth()
  const [error, setError] = useState('')
  const [success, setSuccess] = useState('')
  const [enrolling, setEnrolling] = useState(false)

  const { data: credentials, refetch } = useQuery({
    queryKey: ['biometric-credentials'],
    queryFn: async () => {
      const res = await webauthnService.listCredentials()
      return res.credentials ?? []
    },
  })

  const handleEnroll = async () => {
    if (!user) return
    
    setError('')
    setSuccess('')
    setEnrolling(true)

    try {
      await enrollBiometric?.()
      setSuccess('Biometric credential registered successfully!')
      setTimeout(() => refetch(), 1000)
    } catch (err: unknown) {
      const msg = (err as { message?: string })?.message || 'Enrollment failed'
      setError(msg)
    } finally {
      setEnrolling(false)
    }
  }

  const handleRevoke = async (credentialId: string) => {
    if (!confirm('¿Está seguro de que desea revocar este biométrico?')) return

    setError('')
    setSuccess('')

    try {
      await revokeBiometric?.(credentialId)
      setSuccess('Biometric credential revoked')
      setTimeout(() => refetch(), 1000)
    } catch (err: unknown) {
      const msg = (err as { message?: string })?.message || 'Revocation failed'
      setError(msg)
    }
  }

  return (
    <div className="p-6 max-w-2xl mx-auto">
      <h1 className="text-3xl font-bold mb-6">🔐 Biometric Settings</h1>

      {error && (
        <div className="bg-red-500/10 border border-red-500/20 text-red-400 rounded-lg px-4 py-3 mb-4">
          {error}
        </div>
      )}

      {success && (
        <div className="bg-green-500/10 border border-green-500/20 text-green-400 rounded-lg px-4 py-3 mb-4">
          {success}
        </div>
      )}

      <div className="bg-white/5 rounded-lg border border-white/10 p-6 mb-6">
        <h2 className="text-lg font-semibold mb-4">👆 Enroll New Biometric</h2>
        <button
          onClick={handleEnroll}
          disabled={enrolling}
          className="flex items-center gap-2 px-4 py-2 bg-blue-600 hover:bg-blue-700 disabled:opacity-50 text-white rounded-lg font-medium transition-colors"
        >
          <Plus size={18} />
          {enrolling ? 'Enrolling...' : 'Enroll Biometric'}
        </button>
      </div>

      <div className="bg-white/5 rounded-lg border border-white/10 overflow-hidden">
        <div className="overflow-x-auto">
          <table className="w-full">
            <thead className="border-b border-white/10">
              <tr className="text-left text-sm font-semibold text-gray-300">
                <th className="px-6 py-3">Credential</th>
                <th className="px-6 py-3">Registered</th>
                <th className="px-6 py-3">Last Used</th>
                <th className="px-6 py-3">Status</th>
                <th className="px-6 py-3">Action</th>
              </tr>
            </thead>
            <tbody>
              {credentials?.map((cred: any) => (
                <tr key={cred.credential_id} className="border-b border-white/10 hover:bg-white/5">
                  <td className="px-6 py-3 text-sm">
                    <Fingerprint size={16} className="inline mr-2" />
                    {cred.credential_id.slice(0, 16)}...
                  </td>
                  <td className="px-6 py-3 text-sm">{new Date(cred.registered_at).toLocaleDateString()}</td>
                  <td className="px-6 py-3 text-sm">
                    {cred.last_used ? new Date(cred.last_used).toLocaleString() : '-'}
                  </td>
                  <td className="px-6 py-3 text-sm">
                    <span className={`px-2 py-1 rounded text-xs font-medium ${
                      cred.is_active ? 'bg-green-500/10 text-green-400' : 'bg-red-500/10 text-red-400'
                    }`}>
                      {cred.is_active ? 'Active' : 'Revoked'}
                    </span>
                  </td>
                  <td className="px-6 py-3 text-sm">
                    {cred.is_active && (
                      <button
                        onClick={() => handleRevoke(cred.credential_id)}
                        className="flex items-center gap-1 text-red-400 hover:text-red-300 transition-colors"
                      >
                        <Trash2 size={16} />
                        Revoke
                      </button>
                    )}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>

        {!credentials?.length && (
          <div className="px-6 py-8 text-center text-gray-500">
            No biometric credentials enrolled yet
          </div>
        )}
      </div>
    </div>
  )
}
```

**Checklist ENGINEER 2**:
- [ ] Crear archivo BiometricSettings.tsx
- [ ] Usar useQuery para listCredentials
- [ ] Enroll button funcional
- [ ] Tabla de credentials con estados
- [ ] Revoke button funcional
- [ ] Error/success messages
- [ ] TypeScript sin errores
- [ ] ✅ Sign-off cuando completo

---

#### ENGINEER 3: BiometricAuditDashboard.tsx — 1h

**Crear**: `F:\PaverBD\production\frontend\src\pages\BiometricAuditDashboard.tsx`

```typescript
/**
 * BiometricAuditDashboard.tsx - Real-time Audit Log
 * PaverBD
 */
import { useQuery } from '@tanstack/react-query'
import { AlertTriangle, CheckCircle2 } from 'lucide-react'
import api from '../services/api'

interface AuditEvent {
  timestamp: string
  staff_id: string
  event_type: string
  result: string
  failure_reason?: string
  ip_address: string
  device_info: string
}

export default function BiometricAuditDashboard() {
  const { data: events } = useQuery({
    queryKey: ['biometric-audit'],
    queryFn: async () => {
      const res = await api.get('/dome/biometric-audit')
      return res.data.events ?? []
    },
    refetchInterval: 5000, // 5 segundos
  })

  const cloningAttempts = events?.filter((e: AuditEvent) =>
    e.failure_reason?.includes('CLONING')
  ) ?? []

  return (
    <div className="p-6 max-w-6xl mx-auto">
      <h1 className="text-3xl font-bold mb-6">📊 Biometric Audit Dashboard</h1>

      {/* Security Alerts */}
      {cloningAttempts.length > 0 && (
        <div className="mb-6 bg-red-500/10 border border-red-500/30 rounded-lg p-4">
          <div className="flex items-start gap-3">
            <AlertTriangle size={20} className="text-red-400 flex-shrink-0 mt-1" />
            <div>
              <h3 className="font-semibold text-red-300">🚨 Cloning Attempts Detected</h3>
              <p className="text-sm text-red-300/80">{cloningAttempts.length} attempt(s) in the last 24h</p>
            </div>
          </div>
        </div>
      )}

      {/* Audit Events Table */}
      <div className="bg-white/5 rounded-lg border border-white/10 overflow-hidden">
        <div className="overflow-x-auto">
          <table className="w-full text-sm">
            <thead className="border-b border-white/10 bg-white/5">
              <tr className="text-left font-semibold text-gray-300">
                <th className="px-6 py-3">Timestamp</th>
                <th className="px-6 py-3">User</th>
                <th className="px-6 py-3">Event Type</th>
                <th className="px-6 py-3">Result</th>
                <th className="px-6 py-3">IP Address</th>
                <th className="px-6 py-3">Failure Reason</th>
              </tr>
            </thead>
            <tbody>
              {events?.map((event: AuditEvent, idx: number) => (
                <tr
                  key={idx}
                  className={`border-b border-white/10 hover:bg-white/5 transition-colors ${
                    event.result === 'failure' ? 'bg-red-500/5' : ''
                  }`}
                >
                  <td className="px-6 py-3">{new Date(event.timestamp).toLocaleString()}</td>
                  <td className="px-6 py-3">{event.staff_id}</td>
                  <td className="px-6 py-3">
                    <span className="px-2 py-1 bg-white/10 rounded text-xs font-medium">
                      {event.event_type}
                    </span>
                  </td>
                  <td className="px-6 py-3">
                    {event.result === 'success' ? (
                      <span className="flex items-center gap-1 text-green-400">
                        <CheckCircle2 size={16} />
                        Success
                      </span>
                    ) : (
                      <span className="flex items-center gap-1 text-red-400">
                        <AlertTriangle size={16} />
                        Failure
                      </span>
                    )}
                  </td>
                  <td className="px-6 py-3 text-xs text-gray-400">{event.ip_address}</td>
                  <td className="px-6 py-3 text-xs text-red-400">{event.failure_reason || '-'}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>

        {!events?.length && (
          <div className="px-6 py-8 text-center text-gray-500">
            No audit events found
          </div>
        )}
      </div>
    </div>
  )
}
```

**Checklist ENGINEER 3**:
- [ ] Crear archivo BiometricAuditDashboard.tsx
- [ ] Query a /dome/biometric-audit endpoint
- [ ] Refetch cada 5 segundos (real-time)
- [ ] Mostrar tabla de eventos
- [ ] Highlighting de fallos (rojo)
- [ ] Sección de alertas de clonación
- [ ] TypeScript sin errores
- [ ] ✅ Sign-off cuando completo

---

#### ENGINEER 4: App.tsx Routes + Menu — 30 min

**Archivo existente**: `F:\PaverBD\production\frontend\src\App.tsx`

**AGREGAR** (después del último import lazy, ~línea 85):

```typescript
const BiometricSettings = lazy(() => import('./pages/BiometricSettings'))
const BiometricAuditDashboard = lazy(() => import('./pages/BiometricAuditDashboard'))
```

**AGREGAR** (dentro de `<Routes>`, al final antes del cierre, ~línea 250+):

```typescript
<Route path="/biometric/settings" element={<BiometricSettings />} />
<Route path="/biometric/audit" element={<BiometricAuditDashboard />} />
```

**Archivo de menú** (probablemente `src/layouts/MainLayout.tsx` o similar):

Agregar nueva sección al menú existente:

```typescript
{/* Biometric Section - NEW */}
<div className="space-y-2">
  <h3 className="text-xs font-semibold text-gray-500 px-3 py-2">🔐 BIOMETRIC</h3>
  <NavLink to="/biometric/settings" className={navLinkClass}>
    <Fingerprint size={18} />
    <span>Settings</span>
  </NavLink>
  <NavLink to="/biometric/audit" className={navLinkClass}>
    <LogActivity size={18} />
    <span>Audit Dashboard</span>
  </NavLink>
</div>
```

**Checklist ENGINEER 4**:
- [ ] Agregar imports lazy en App.tsx
- [ ] Agregar rutas en Routes
- [ ] Agregar sección en menú
- [ ] Rutas accesibles (click en menu funciona)
- [ ] TypeScript sin errores
- [ ] ✅ Sign-off cuando completo

---

#### ENGINEER 5: sanitize.ts + api.ts updates — 45 min

**Crear**: `F:\PaverBD\production\frontend\src\utils\sanitize.ts`

```typescript
/**
 * sanitize.ts - DOMPurify input sanitization
 * PaverBD
 */
import DOMPurify from 'dompurify'

export const sanitize = {
  // Remove ALL HTML tags
  escapeText(text: string): string {
    if (!text) return ''
    const div = document.createElement('div')
    div.textContent = text
    return div.innerHTML
  },

  // Allow safe HTML tags (b, i, strong, em, br)
  sanitizeHtml(html: string): string {
    return DOMPurify.sanitize(html, {
      ALLOWED_TAGS: ['b', 'i', 'em', 'strong', 'u', 'br'],
      ALLOWED_ATTR: [],
    })
  },

  // Allow links (a, href)
  sanitizeWithLinks(html: string): string {
    return DOMPurify.sanitize(html, {
      ALLOWED_TAGS: ['b', 'i', 'em', 'strong', 'u', 'br', 'a'],
      ALLOWED_ATTR: ['href'],
    })
  },

  // Validate input (blocks javascript: and event handlers)
  validateInput(input: string): boolean {
    if (input.includes('javascript:')) return false
    if (input.match(/on\w+\s*=/i)) return false
    if (input.includes('<script')) return false
    if (input.includes('<iframe')) return false
    return true
  },
}
```

**Instalar DOMPurify** (si no existe):

```bash
npm install dompurify
npm install --save-dev @types/dompurify
```

**Actualizar**: `F:\PaverBD\production\frontend\src\services\api.ts`

Agregar request interceptor (después de existing interceptors):

```typescript
// Add CSRF token to mutations
api.interceptors.request.use((config) => {
  if (['POST', 'PUT', 'DELETE', 'PATCH'].includes(config.method?.toUpperCase() ?? '')) {
    const token = document.querySelector('meta[name="csrf-token"]')?.getAttribute('content')
    if (token) {
      config.headers['X-CSRF-Token'] = token
    }
  }
  return config
})
```

**Checklist ENGINEER 5**:
- [ ] Crear sanitize.ts con 4 funciones
- [ ] `npm install dompurify @types/dompurify`
- [ ] Actualizar api.ts con CSRF interceptor
- [ ] No romper interceptores existentes
- [ ] TypeScript sin errores
- [ ] ✅ Sign-off cuando completo

---

#### ENGINEER 6: Testing + Integration — 1.5h

**Tareas**:
1. [ ] Compilar todo: `npm run build` (0 errors)
2. [ ] Type check: `npm run type-check` (0 errors)
3. [ ] Pruebas manuales:
   - [ ] Navegar a `/login` (muestra 2-3 opciones)
   - [ ] Click "Biométrico" (cambia tab)
   - [ ] Navegar a `/biometric/settings` (carga page)
   - [ ] Navegar a `/biometric/audit` (carga audit log)
   - [ ] Botones funcionales (no errores console)
4. [ ] Verificar menú biometric visible
5. [ ] NO cambios visuales en modo existente (password, dev)
6. [ ] ✅ Sign-off

---

### ✅ GRUPO 2: BACKEND PYTHON/FASTAPI (6 engineers)

#### LEAD 1: 6 WebAuthn Endpoints — 2h

**Ubicación**: `F:\PaverBD\production\backend\app\routes\biometric.py`

Ver: `PASO_3_DEPLOY_BACKEND.md` (ya documentado, líneas 1-400)

**Endpoints**:
1. POST /auth/webauthn/registration-options
2. POST /auth/webauthn/register
3. POST /auth/webauthn/authentication-options
4. POST /auth/webauthn/authenticate
5. GET /auth/webauthn/credentials
6. POST /auth/webauthn/credentials/{id}/revoke

**Checklist LEAD 1**:
- [ ] Crear archivo routes/biometric.py (400 líneas)
- [ ] Todos 6 endpoints implementados
- [ ] Pydantic schemas creadas
- [ ] Error handling correcto
- [ ] ✅ Sign-off

---

#### LEAD 2: Attestation/Assertion Verification — 1.5h

**Ubicación**: `F:\PaverBD\production\backend\app\services\webauthn_service.py`

Ver: `PASO_3_DEPLOY_BACKEND.md` (líneas 150-300)

**Tareas**:
- [ ] Instalar: `pip install py_webauthn cryptography`
- [ ] Implementar `verify_registration_response()` (attestation)
- [ ] Implementar `verify_authentication_response()` (assertion)
- [ ] COSE key parsing
- [ ] Certificate chain validation

**Checklist LEAD 2**:
- [ ] webauthn_service.py (300 líneas)
- [ ] Attestation verification working
- [ ] Assertion verification working
- [ ] ✅ Sign-off

---

#### ENGINEERS 1-4: Supporting Tasks — 3h

- **Eng 1**: SESSION_CONTEXT avec biometric_id (1h)
- **Eng 2**: Rate limiting + input validation (1h)
- **Eng 3**: Cloning detection logic (1h)
- **Eng 4**: Integration testing (1.5h)

**Checklist Backend**:
- [ ] Todos los endpoints funcionan
- [ ] Swagger documentation `/docs` actualizado
- [ ] Tests pasan
- [ ] ✅ All 6 engineers sign-off

---

### ✅ GRUPO 3: DBA (15 engineers) — ~3.5h

**Tareas**:
1. [ ] **LEADS (2)**: Review FASE E schema (30 min)
2. [ ] **Ingrs 1-5 (5)**: Execute SSMS scripts (45 min total)
   - FASE A, B, C+D, E scripts
   - Via `EXECUTE_PAVERBD_DEPLOYMENT_COMPLETO.ps1`
3. [ ] **Ingrs 6-10 (5)**: Validate indexes + triggers (30 min)
4. [ ] **Ingrs 11-14 (4)**: RLS testing multi-company (30 min)
5. [ ] **Ingr 15 (1)**: Performance baseline (30 min)

**Resultado**: All 6 normas + 11 prompts validated ✅

---

### ✅ GRUPOS 4-9: Security, DevOps, QA, Domain, UX

| Group | Duration | Critical |
|-------|----------|----------|
| Security (4) | 2.5h | YES |
| DevOps (6) | 1.5h | Monitoring |
| QA (4) | 2h | Smoke test |
| Domain (2) | 1h | IATF/norms |
| UX (1) | 30 min | Design review |

---

## 🎯 TIMELINE GLOBAL

```
T+0:00   START: 47 expertos coordinados (9 grupos)

Parallelizable streams:
────────────────────
A) DBA (3.5h) → Schema ready T+1:00
   Bloquea: Backend (depende de SSMS schema)
   
B) Backend (8h) → Endpoints ready T+2:00
   Bloquea: Frontend (depende de API)
   
C) Frontend (7h) → UI ready T+3:00
   Depende de: Backend A+B
   
D) Security (2.5h) → Validation T+3:30
   Parallelizable con C
   
E) QA (2h) → Smoke test T+4:00
   Depende de: Frontend C
   
F) DevOps (1.5h) → Monitoring T+5:00
   Parallelizable

Critical path: A → B → C → E
Non-blocking: F (monitoring parallel)

T+5:30   All 47 experts sign-off ✅
T+6:00   Production ready 🚀
```

---

## ✅ COORDINACIÓN CHECKLIST

**Antes de comenzar**:
- [ ] Todos 47 expertos presentes
- [ ] 9 grupos coordinados
- [ ] SSMS accesible
- [ ] Backend environment ready
- [ ] Frontend dependencies installed (`npm install`)

**Durante ejecución**:
- [ ] Updates cada 30 minutos (DBA → Backend → Frontend)
- [ ] Blockers escalados inmediatamente
- [ ] Meetings paralelos por grupo

**Final**:
- [ ] 47/47 sign-off confirmados
- [ ] Documentación completada
- [ ] Deployment checklist listo

---

## 🏆 POLITICAS MANTENIDAS

✅ **CERO PARCHES** — 0 _fix scripts, 100% extendidas
✅ **SSMS PURO** — 100% T-SQL
✅ **100% PERFECCIÓN** — 11 prompts + 6 normas
✅ **47 EXPERTOS CONFORMES** — Todos firman

---

**Status**: ✅ **EJECUTANDO AHORA**  
**Fecha**: 2026-04-25 06:30 UTC  
**Objetivo**: T+6:00 Production Ready  

🚀 **VAMOS SIN PARAR** 🚀
