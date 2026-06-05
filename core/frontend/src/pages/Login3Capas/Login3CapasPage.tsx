/**
 * Login3CapasPage.tsx - Sprint 3 UI Login3Capas (wizard parent)
 *
 * Orquesta state machine de 3 pasos (DEPT -> EMPRESA -> GRUPO -> success)
 * y persiste tokens segun politicas ADR-043:
 *   - dept_token   -> sessionStorage (TTL 8h, refrescable)
 *   - empresa_token -> SOLO memoria React (TTL 30min, NUNCA persistido)
 *   - grupo_token   -> SOLO memoria React (TTL 30min, NUNCA persistido)
 *
 * Tras success: navega a la ruta indicada en location.state.from o '/'.
 *
 * Implementacion brief:
 *   F:\PaverOS\GrupoPaver\audits\2026-06-03-sprint-3-ui-login3capas-brief.md
 *
 * Desviacion del brief: el codebase usa Tailwind + custom paver-* tokens + Lucide
 * (no Material-UI). Mantenemos coherencia visual con Login.tsx existente. Misma UX.
 */
import { useCallback, useEffect, useState } from 'react'
import { useNavigate, useLocation } from 'react-router-dom'
import { useTranslation } from 'react-i18next'
import { useAuth } from '../../contexts/AuthContext'
import StepDept from './StepDept'
import StepEmpresa from './StepEmpresa'
import StepGrupo from './StepGrupo'
import {
  DEPT_TOKEN_STORAGE_KEY,
  INITIAL_STATE,
  type EffectiveTokenLevel,
  type Login3CapasState,
  type Login3CapasUser,
} from './types/login3capas.types'

export default function Login3CapasPage() {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const location = useLocation()
  const { user: authUser } = useAuth()

  const from =
    (location.state as { from?: { pathname: string } })?.from?.pathname || '/'

  // Modo dev (Vite): permite biometric mock (Director ROL47 sin hardware en dev)
  const isViteDev = import.meta.env.DEV

  const [state, setState] = useState<Login3CapasState>(INITIAL_STATE)

  // Si ya hay sesion activa en AuthContext (cookie httpOnly valida + restored),
  // redirigir inmediatamente. Evita pintar el wizard innecesariamente.
  useEffect(() => {
    if (authUser) navigate(from, { replace: true })
  }, [authUser, from, navigate])

  // ---------- mutaciones state ----------

  const setStep = useCallback((step: Login3CapasState['step']) => {
    setState(s => ({ ...s, step, error: null }))
  }, [])

  const handleEmailChange = useCallback((email: string) => {
    setState(s => ({ ...s, email }))
  }, [])

  const handlePasswordChange = useCallback((password: string) => {
    setState(s => ({ ...s, password }))
  }, [])

  const handleDepartmentChange = useCallback((department_id: string) => {
    setState(s => ({ ...s, department_id }))
  }, [])

  const handleDeptSuccess = useCallback(
    (user: Login3CapasUser, deptToken: string) => {
      // dept_token va a sessionStorage (NO localStorage)
      try {
        sessionStorage.setItem(DEPT_TOKEN_STORAGE_KEY, deptToken)
      } catch {
        // sessionStorage no disponible (modo incognito firefox raro): seguir en memoria
      }
      setState(s => ({
        ...s,
        user,
        deptToken,
        effective_token_level: 'DEPT' as EffectiveTokenLevel,
        error: null,
      }))
    },
    [],
  )

  const handleEmpresaSuccess = useCallback((empresaToken: string) => {
    // empresa_token SOLO memoria React (NUNCA persistido). Brief explicito.
    setState(s => ({
      ...s,
      empresaToken,
      effective_token_level: 'EMPRESA' as EffectiveTokenLevel,
      error: null,
    }))
  }, [])

  const handleGrupoSuccess = useCallback((grupoToken: string) => {
    // grupo_token SOLO memoria React (NUNCA persistido). Brief explicito.
    setState(s => ({
      ...s,
      grupoToken,
      effective_token_level: 'GRUPO' as EffectiveTokenLevel,
      error: null,
    }))
  }, [])

  const handleComplete = useCallback(() => {
    setState(s => ({ ...s, step: 'success' }))
    // Backend ya seteo cookie httpOnly en /auth/login; AuthContext.restore se disparara
    // cuando navegemos. Full reload garantiza que el resto del app rehidrata estado.
    setTimeout(() => {
      window.location.replace(from || '/')
    }, 200)
  }, [from])

  // ---------- navegacion entre pasos ----------

  const goToEmpresa = useCallback(() => setStep('empresa'), [setStep])
  const goToGrupo = useCallback(() => setStep('grupo'), [setStep])
  const goBackToDept = useCallback(() => setStep('dept'), [setStep])
  const goBackToEmpresa = useCallback(() => setStep('empresa'), [setStep])

  // ---------- render ----------

  const stepIndex =
    state.step === 'dept' ? 1 : state.step === 'empresa' ? 2 : 3

  return (
    <div
      className="min-h-screen flex items-center justify-center bg-paver-dark relative overflow-hidden"
      data-testid="login3capas-page"
    >
      {/* Fondo decorativo (igual que Login.tsx para mantener branding) */}
      <div className="absolute inset-0">
        <div className="absolute top-0 left-0 w-96 h-96 bg-paver-blue/20 rounded-full -translate-x-1/2 -translate-y-1/2 blur-3xl" />
        <div className="absolute bottom-0 right-0 w-96 h-96 bg-paver-gold/10 rounded-full translate-x-1/2 translate-y-1/2 blur-3xl" />
      </div>

      <div className="relative z-10 w-full max-w-md mx-4">
        <div className="bg-white/5 backdrop-blur-xl rounded-2xl border border-white/10 p-8 shadow-2xl">
          {/* Header */}
          <div className="text-center mb-6">
            <img
              src="/logo-paver.jpg"
              alt="Paver"
              className="w-16 h-16 mx-auto rounded-2xl object-contain bg-white/90 p-1.5 mb-3 shadow-lg"
            />
            <h1 className="text-xl font-bold text-white">
              {t('auth.login3capas.title')}
            </h1>
          </div>

          {/* Stepper */}
          <div
            className="flex items-center justify-between mb-6"
            data-testid="login3capas-stepper"
          >
            <StepDot active={stepIndex >= 1} label="DEPT" />
            <div className="flex-1 h-px bg-white/10 mx-2" />
            <StepDot active={stepIndex >= 2} label="EMPRESA" />
            <div className="flex-1 h-px bg-white/10 mx-2" />
            <StepDot active={stepIndex >= 3} label="GRUPO" />
          </div>

          {/* Step content */}
          {state.step === 'dept' && (
            <StepDept
              email={state.email}
              password={state.password}
              department_id={state.department_id}
              user={state.user}
              onEmailChange={handleEmailChange}
              onPasswordChange={handlePasswordChange}
              onDepartmentChange={handleDepartmentChange}
              onDeptSuccess={handleDeptSuccess}
              onGoToEmpresa={goToEmpresa}
              onGoToGrupo={goToGrupo}
              onCompleteLoginNormal={handleComplete}
            />
          )}

          {state.step === 'empresa' && state.deptToken && state.user && (
            <StepEmpresa
              deptToken={state.deptToken}
              user={state.user}
              onEmpresaSuccess={handleEmpresaSuccess}
              onGoToGrupo={goToGrupo}
              onBack={goBackToDept}
              onComplete={handleComplete}
            />
          )}

          {state.step === 'grupo' && state.empresaToken && (
            <StepGrupo
              empresaToken={state.empresaToken}
              onGrupoSuccess={handleGrupoSuccess}
              onBack={goBackToEmpresa}
              onComplete={handleComplete}
              allowDevMock={isViteDev}
            />
          )}

          {state.step === 'success' && (
            <div
              className="text-center text-sm text-gray-300"
              data-testid="login3capas-success"
            >
              {t('auth.login3capas.redirecting')}
            </div>
          )}

          {/* Footer */}
          <div className="mt-6 pt-6 border-t border-white/5 text-center text-xs text-gray-600">
            {t('auth.login3capas.footer')}
          </div>
        </div>
      </div>
    </div>
  )
}

// ---------- Sub-component ----------

interface StepDotProps {
  active: boolean
  label: string
}

function StepDot({ active, label }: StepDotProps) {
  return (
    <div className="flex flex-col items-center gap-1">
      <div
        className={`w-3 h-3 rounded-full transition-colors ${
          active ? 'bg-paver-gold' : 'bg-white/10'
        }`}
      />
      <span
        className={`text-[10px] uppercase tracking-wider ${
          active ? 'text-paver-gold' : 'text-gray-600'
        }`}
      >
        {label}
      </span>
    </div>
  )
}
