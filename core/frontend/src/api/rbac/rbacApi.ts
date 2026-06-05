/**
 * RBAC API - Role-Based Access Control
 */
import { api } from '../common/httpClient'
import type { Role, Permission, UserRole, RoleContext } from './types'

export const rbacApi = {
  getRoles: (params?: Record<string, unknown>) =>
    api.get<Role[]>('/rbac/roles', { params }).then((r) => r.data),

  getRole: (id: string) =>
    api.get<Role>(`/rbac/roles/${id}`).then((r) => r.data),

  getPermissions: () =>
    api.get<Permission[]>('/rbac/permissions').then((r) => r.data),

  getMyPermissions: () =>
    api.get<Permission[]>('/rbac/my-permissions').then((r) => r.data),

  getUserRoles: (userId: string) =>
    api.get<Role[]>(`/rbac/users/${userId}/roles`).then((r) => r.data),

  assignRole: (userId: string, roleId: string) =>
    api.post<UserRole>(`/rbac/users/${userId}/roles/${roleId}`, {})
      .then((r) => r.data),

  revokeRole: (userId: string, roleId: string) =>
    api.delete<void>(`/rbac/users/${userId}/roles/${roleId}`)
      .then((r) => r.data),

  switchContext: (data: RoleContext) =>
    api.post<unknown>('/rbac/switch-context', data).then((r) => r.data),

  getContexts: () =>
    api.get<RoleContext[]>('/rbac/contexts').then((r) => r.data),
}
