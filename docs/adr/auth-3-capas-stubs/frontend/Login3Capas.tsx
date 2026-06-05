/**
 * ADR-043 implementación — Login 3 capas wizard (Departamento → Empresa → Grupo).
 *
 * SKELETON — NO APLICAR. Propuesta para Sprint 3.
 *
 * Coexiste con Login.tsx legacy bajo /login-3-capas durante rollout Sprint 4.
 * Tokens viven en cookies httpOnly del backend (cero localStorage tokens).
 * Estado UI persiste en Zustand useAuthCascadeStore.
 */
import { useState, type FormEvent } from 'react'
import { useNavigate } from 'react-router-dom'
import { useTranslation } from 'react-i18next'
// import { useAuthCascadeStore } from '../stores/authCascadeStore'
// import { authServiceCascade } from '../services/authServiceCascade'

type Step = 'DEPT' | 'EMPRESA' | 'GRUPO'

interface DeptInfo {
  id: string
  code: string
  name: string
}

interface CompanyInfo {
  id: string
  code: string
  name: string
}

export default function Login3Capas() {
  const { t } = useTranslation()
  const navigate = useNavigate()

  const [currentStep, setCurrentStep] = useState<Step>('DEPT')
  const [error, setError] = useState<string>('')
  const [loading, setLoading] = useState(false)

  // Step DEPT state
  const [email, setEmail] = useState('')
  const [password, setPassword] = useState('')
  const [selectedDept, setSelectedDept] = useState<string>('')  // si N depts

  // State derivado tras cada upgrade
  const [verifiedDept, setVerifiedDept] = useState<DeptInfo | null>(null)
  const [verifiedCompany, setVerifiedCompany] = useState<CompanyInfo | null>(null)
  const [canUpgradeGrupo, setCanUpgradeGrupo] = useState(false)
  const [verifiedGroupCompanies, setVerifiedGroupCompanies] = useState<CompanyInfo[]>([])

  /**
   * Step 1 — Submit credentials + dept selection. Backend valida FIDO2 + sign_count.
   */
  async function handleLoginDept(e: FormEvent) {
    e.preventDefault()
    setError('')
    setLoading(true)
    try {
      // SPRINT 3:
      // const res = await authServiceCascade.loginDept({
      //   email, password, department_id: selectedDept || undefined,
      // })
      // setVerifiedDept(res.department)
      // setCurrentStep('EMPRESA')
      console.warn('STUB handleLoginDept — Sprint 3')
    } catch (err: any) {
      setError(err?.response?.data?.detail || 'Error login dept')
    } finally {
      setLoading(false)
    }
  }

  /**
   * Step 2 — Upgrade a token-empresa.
   * Si staff sólo tiene 1 company activa, auto-trigger sin formulario.
   */
  async function handleUpgradeEmpresa() {
    setError('')
    setLoading(true)
    try {
      // SPRINT 3:
      // const res = await authServiceCascade.upgradeEmpresa({})
      // setVerifiedCompany(res.company)
      // setCanUpgradeGrupo(res.can_upgrade_grupo)
      // if (!res.can_upgrade_grupo) {
      //   // Rol no permite grupo → navegar a app
      //   navigate('/')
      //   return
      // }
      // setCurrentStep('GRUPO')
      console.warn('STUB handleUpgradeEmpresa — Sprint 3')
    } catch (err: any) {
      setError(err?.response?.data?.detail || 'Error upgrade empresa')
    } finally {
      setLoading(false)
    }
  }

  /**
   * Step 3 — Opt-in upgrade a token-grupo (sólo si rol lo permite).
   * Usuario puede pulsar "Continuar sin grupo" si no necesita vista cross-empresa.
   */
  async function handleUpgradeGrupo() {
    setError('')
    setLoading(true)
    try {
      // SPRINT 3:
      // const res = await authServiceCascade.upgradeGrupo()
      // setVerifiedGroupCompanies(res.companies)
      // navigate('/')  // app con visión cross-empresa
      console.warn('STUB handleUpgradeGrupo — Sprint 3')
    } catch (err: any) {
      setError(err?.response?.data?.detail || 'Error upgrade grupo')
    } finally {
      setLoading(false)
    }
  }

  function handleSkipGrupo() {
    // Usuario continúa sin token-grupo (sólo nivel EMPRESA).
    navigate('/')
  }

  return (
    <div className="login-3-capas">
      <header>
        <h1>{t('login3capas.title', 'Acceso PaverOS — 3 capas')}</h1>
        <StepperVisual current={currentStep} />
      </header>

      {error && <div className="error-banner">{error}</div>}

      {currentStep === 'DEPT' && (
        <form onSubmit={handleLoginDept} className="step-dept">
          <h2>{t('login3capas.step1', '1 · Departamento')}</h2>
          <label>
            Email
            <input
              type="email"
              value={email}
              onChange={(e) => setEmail(e.target.value)}
              required
              autoComplete="username"
            />
          </label>
          <label>
            Password
            <input
              type="password"
              value={password}
              onChange={(e) => setPassword(e.target.value)}
              required
              autoComplete="current-password"
            />
          </label>
          {/* Dropdown dept opcional — sólo si staff tiene N depts */}
          {/* TODO Sprint 3: backend lookup /auth-cascade/list-depts-for-email */}
          <button type="submit" disabled={loading}>
            {loading ? '...' : t('login3capas.next', 'Verificar departamento →')}
          </button>
        </form>
      )}

      {currentStep === 'EMPRESA' && verifiedDept && (
        <section className="step-empresa">
          <h2>{t('login3capas.step2', '2 · Empresa')}</h2>
          <p>
            Departamento verificado: <strong>{verifiedDept.name}</strong> ({verifiedDept.code})
          </p>
          <button onClick={handleUpgradeEmpresa} disabled={loading}>
            {loading ? '...' : t('login3capas.next', 'Continuar a Empresa →')}
          </button>
        </section>
      )}

      {currentStep === 'GRUPO' && verifiedCompany && (
        <section className="step-grupo">
          <h2>{t('login3capas.step3', '3 · Grupo (opcional)')}</h2>
          <p>
            Empresa verificada: <strong>{verifiedCompany.name}</strong>
          </p>
          {canUpgradeGrupo ? (
            <>
              <p>
                Tu rol permite acceso cross-empresa al Grupo Páver. Esta acción
                queda registrada en audit_ledger (severity CRITICAL).
              </p>
              <button onClick={handleUpgradeGrupo} disabled={loading}>
                Acceder a vista Grupo →
              </button>
              <button onClick={handleSkipGrupo} disabled={loading}>
                Continuar sólo con Empresa
              </button>
            </>
          ) : (
            <button onClick={handleSkipGrupo}>
              Continuar (tu rol no permite vista Grupo)
            </button>
          )}
        </section>
      )}
    </div>
  )
}

function StepperVisual({ current }: { current: Step }) {
  const steps: Step[] = ['DEPT', 'EMPRESA', 'GRUPO']
  return (
    <ol className="stepper">
      {steps.map((s) => (
        <li
          key={s}
          className={
            s === current ? 'active' :
            steps.indexOf(s) < steps.indexOf(current) ? 'done' : 'pending'
          }
        >
          {s}
        </li>
      ))}
    </ol>
  )
}
