/**
 * usePermissions - Hook de control de acceso basado en la Cúpula Cuántica
 * PaverBD
 *
 * Expone helpers para verificar permisos y niveles de seguridad
 * directamente desde el JWT del usuario autenticado.
 *
 * Uso:
 *   const { canWrite, canDelete, hasLevel, isAdmin } = usePermissions()
 *   {canWrite('gmao') && <Button>Nuevo Troquel</Button>}
 */
import { useMemo } from 'react'
import { useAuth } from '../contexts/AuthContext'

export type ResourceType = 'gmao' | 'stock' | 'maintenance' | 'dome' | 'masters' | 'audit' | 'quality' | 'production'
export type ActionType = 'read' | 'write' | 'delete' | 'admin' | 'approve' | 'simulate'

export interface PermissionHelpers {
  /** Lista cruda de permisos del JWT */
  permissions: string[]
  /** Nivel de seguridad (1-5) */
  securityLevel: number
  /** Código de rol (ROL01-ROL25+) */
  roleCode: string
  /** Nombre descriptivo del rol */
  roleName: string

  /** Verifica un permiso específico: has('gmao.write') */
  has: (permission: string) => boolean
  /** Puede leer recurso: canRead('gmao') */
  canRead: (resource: ResourceType) => boolean
  /** Puede escribir recurso: canWrite('gmao') */
  canWrite: (resource: ResourceType) => boolean
  /** Puede eliminar (soft-delete) recurso: canDelete('gmao') */
  canDelete: (resource: ResourceType) => boolean
  /** Puede administrar recurso: canAdmin('dome') */
  canAdmin: (resource: ResourceType) => boolean
  /** Puede aprobar: canApprove('maintenance') */
  canApprove: (resource: ResourceType) => boolean
  /** Tiene nivel de seguridad >= min */
  hasLevel: (min: number) => boolean
  /** Es supervisor o superior (L3+) */
  isSupervisor: boolean
  /** Es gerente o superior (L4+) */
  isManager: boolean
  /** Es administrador/soberano (L5) */
  isAdmin: boolean
}

export function usePermissions(): PermissionHelpers {
  const { user } = useAuth()

  return useMemo<PermissionHelpers>(() => {
    const permissions = user?.permissions ?? []
    const securityLevel = user?.security_level ?? 0
    const roleCode = user?.role_code ?? 'ROL01'
    const roleName = user?.role_name ?? 'Sin rol'
    const permSet = new Set(permissions)

    const has = (p: string) => permSet.has(p)
    const canRead = (r: ResourceType) => permSet.has(`${r}.read`)
    const canWrite = (r: ResourceType) => permSet.has(`${r}.write`)
    const canDelete = (r: ResourceType) => permSet.has(`${r}.delete`)
    const canAdmin = (r: ResourceType) => permSet.has(`${r}.admin`)
    const canApprove = (r: ResourceType) => permSet.has(`${r}.approve`)
    const hasLevel = (min: number) => securityLevel >= min

    return {
      permissions,
      securityLevel,
      roleCode,
      roleName,
      has,
      canRead,
      canWrite,
      canDelete,
      canAdmin,
      canApprove,
      hasLevel,
      isSupervisor: securityLevel >= 3,
      isManager: securityLevel >= 4,
      isAdmin: securityLevel >= 5,
    }
  }, [user])
}
