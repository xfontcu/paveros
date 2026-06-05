/**
 * RBAC API Hooks - useRbacApi
 *
 * React Query wrappers para operaciones RBAC (Role-Based Access Control).
 * Maneja roles, permisos, context switching.
 */
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { rbacApi, QUERY_KEYS, getErrorMessage } from '../api'
import type { Role, Permission, UserRole, RoleContext } from '../api'
import { logger } from '../utils/logger'

/**
 * Hook para obtener lista de roles
 */
export function useRoles(params?: Record<string, unknown>) {
  return useQuery<Role[], Error>({
    queryKey: QUERY_KEYS.rbac.roles(),
    queryFn: () => rbacApi.getRoles(params),
    staleTime: 10 * 60 * 1000,
  })
}

/**
 * Hook para obtener un rol específico
 */
export function useRole(id: string) {
  return useQuery<Role, Error>({
    queryKey: ['rbac', 'roles', id],
    queryFn: () => rbacApi.getRole(id),
    staleTime: 10 * 60 * 1000,
  })
}

/**
 * Hook para obtener lista de permisos
 */
export function usePermissions() {
  return useQuery<Permission[], Error>({
    queryKey: QUERY_KEYS.rbac.permissions(),
    queryFn: () => rbacApi.getPermissions(),
    staleTime: 10 * 60 * 1000,
  })
}

/**
 * Hook para obtener permisos del usuario actual
 */
export function useMyPermissions() {
  return useQuery<Permission[], Error>({
    queryKey: QUERY_KEYS.auth.permissions(),
    queryFn: () => rbacApi.getMyPermissions(),
    staleTime: 5 * 60 * 1000,
  })
}

/**
 * Hook para obtener roles del usuario
 */
export function useUserRoles(userId: string) {
  return useQuery<Role[], Error>({
    queryKey: ['rbac', 'users', userId, 'roles'],
    queryFn: () => rbacApi.getUserRoles(userId),
    staleTime: 10 * 60 * 1000,
  })
}

/**
 * Hook para asignar rol a usuario
 */
export function useAssignRole() {
  const queryClient = useQueryClient()

  return useMutation<UserRole, Error, { userId: string; roleId: string }>({
    mutationFn: ({ userId, roleId }) => rbacApi.assignRole(userId, roleId),
    onSuccess: (_, { userId }) => {
      queryClient.invalidateQueries({ queryKey: ['rbac', 'users', userId, 'roles'] })
      queryClient.invalidateQueries({ queryKey: QUERY_KEYS.rbac.roles() })
    },
    onError: (error) => {
      logger.error('Role assignment failed:', getErrorMessage(error))
    },
  })
}

/**
 * Hook para cambiar contexto (company, department, etc.)
 */
export function useSwitchContext() {
  const queryClient = useQueryClient()

  return useMutation<unknown, Error, RoleContext>({
    mutationFn: (context) => rbacApi.switchContext(context),
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: QUERY_KEYS.auth.permissions() })
      queryClient.invalidateQueries({ queryKey: ['rbac', 'contexts'] })
    },
    onError: (error) => {
      logger.error('Context switch failed:', getErrorMessage(error))
    },
  })
}

/**
 * Hook para obtener contextos disponibles
 */
export function useContexts() {
  return useQuery<RoleContext[], Error>({
    queryKey: ['rbac', 'contexts'],
    queryFn: () => rbacApi.getContexts(),
    staleTime: 5 * 60 * 1000,
  })
}
