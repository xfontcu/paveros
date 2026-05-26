/**
 * RBAC API Types
 */

export interface Role {
  id: string
  name: string
  description?: string
  security_level: number
  permissions: string[]
  [key: string]: unknown
}

export interface Permission {
  id: string
  name: string
  resource: string
  action: string
  [key: string]: unknown
}

export interface UserRole {
  user_id: string
  role_id: string
  assigned_at: string
  [key: string]: unknown
}

export interface RoleContext {
  role_id: string
  context_type: string
  context_value: string
  [key: string]: unknown
}
