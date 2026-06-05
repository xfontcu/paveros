/**
 * useCurrentUserPermissions — Hook derivado de usePermissions
 *
 * Expone flags de negocio de alto nivel derivados del JWT del usuario autenticado.
 * Separa la semántica de permisos de negocio (canEditMasterData, etc.) de los
 * permisos técnicos de recurso (masters.write) gestionados por usePermissions.
 *
 * Opción arquitectónica elegida: hook derivado fino sobre usePermissions existente.
 * Razón: sin duplicar lógica de JWT, sin nueva petición HTTP, reutiliza la caché
 * de AuthContext, testeable de forma aislada y extensible.
 *
 * Permiso requerido para editar tablas maestras:
 *   - masters.write  (permiso técnico en JWT)  O
 *   - security_level >= 7 (Director ROL47 L7)
 *
 * En la práctica solo ROL47 L7 satisface ambas condiciones.
 */
import { useMemo } from 'react'
import { usePermissions } from './usePermissions'

export interface CurrentUserPermissions {
  /** Puede añadir / editar entradas en tablas maestras (process_types, materials, etc.) */
  canEditMasterData: boolean
  /** Nivel de seguridad numérico del usuario */
  securityLevel: number
  /** Código de rol canónico (ROL47, ROL24, etc.) */
  roleCode: string
}

export function useCurrentUserPermissions(): CurrentUserPermissions {
  const { canWrite, hasLevel, securityLevel, roleCode } = usePermissions()

  return useMemo<CurrentUserPermissions>(
    () => ({
      canEditMasterData: canWrite('masters') || hasLevel(7),
      securityLevel,
      roleCode,
    }),
    [canWrite, hasLevel, securityLevel, roleCode],
  )
}
