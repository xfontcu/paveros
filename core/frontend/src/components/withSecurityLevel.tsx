import React from 'react'
import { useAuth } from '../contexts/AuthContext'
import { AlertCircle } from 'lucide-react'
import { useTranslation } from 'react-i18next'

// WithSecurityLevelProps kept for external consumers
export interface WithSecurityLevelProps {
  minLevel?: number
  fallback?: React.ReactNode
}

/**
 * HOC: Restricts component rendering based on user's security_level (L1-L5)
 * IATF 4.4.3 (Competence, Authority, Responsibility) enforcement
 * @param Component React component to wrap
 * @param minLevel Minimum security level required (1-5). Default: 1 (all users)
 * @returns Wrapped component with access control
 */
export function withSecurityLevel<P extends object>(
  Component: React.ComponentType<P>,
  minLevel: number = 1,
  fallback?: React.ReactNode
) {
  return function RestrictedComponent(props: P) {
    const { user } = useAuth()
    const { t } = useTranslation()

    // If user doesn't exist or security_level < minLevel, deny access
    if (!user || !user.security_level || user.security_level < minLevel) {
      return (
        fallback || (
          <div className="p-6 bg-red-50 border border-red-200 rounded-lg">
            <div className="flex items-start gap-3">
              <AlertCircle className="text-red-600 mt-0.5" size={24} />
              <div>
                <h3 className="font-semibold text-red-900">
                  {t('error.accessDenied')}
                </h3>
                <p className="text-sm text-red-700 mt-1">
                  {t('error.requiresSecurityLevel', { level: minLevel })}
                </p>
                <p className="text-xs text-red-600 mt-2">
                  {t('error.contactAdministrator')}
                </p>
              </div>
            </div>
          </div>
        )
      )
    }

    // User has sufficient access - render component
    return <Component {...props} />
  }
}

/**
 * Hook: Check if user has sufficient security level
 * @param minLevel Required security level
 * @returns boolean: true if user.security_level >= minLevel
 */
export function useSecurityLevel(minLevel: number = 1): boolean {
  const { user } = useAuth()
  return user?.security_level ? user.security_level >= minLevel : false
}

/**
 * Component: Conditionally render based on security level
 * Usage: <SecurityGate minLevel={5}><AdminPanel /></SecurityGate>
 */
export function SecurityGate({
  minLevel = 1,
  children,
  fallback
}: {
  minLevel?: number
  children: React.ReactNode
  fallback?: React.ReactNode
}) {
  const hasAccess = useSecurityLevel(minLevel)

  if (!hasAccess) {
    return fallback || (
      <div className="p-4 bg-yellow-50 border border-yellow-200 rounded text-sm text-yellow-700">
        ⚠️ Insufficient permission level (L{minLevel} required)
      </div>
    )
  }

  return <>{children}</>
}

/**
 * Component: Visual badge for security level requirement
 */
export function SecurityBadge({ level }: { level: number }) {
  const levels = ['L1', 'L2', 'L3', 'L4', 'L5']
  const colors = ['gray', 'blue', 'purple', 'orange', 'red']
  const colorClass = colors[Math.min(level - 1, 4)]

  return (
    <span
      className={`inline-block px-2 py-1 text-xs font-semibold rounded bg-${colorClass}-100 text-${colorClass}-800`}
    >
      {levels[Math.min(level - 1, 4)]} Only
    </span>
  )
}
