/**
 * Auth API - Authentication & Session Management
 */
import { api } from '../common/httpClient'
import type { LoginRequest, LoginResponse, User, RefreshTokenResponse, ValidateResponse } from './types'

export const authApi = {
  /**
   * Login with email and password
   */
  login: (data: LoginRequest) =>
    api.post<LoginResponse>('/auth/login', data).then((r) => r.data),

  /**
   * Logout current session
   */
  logout: () =>
    api.post<void>('/auth/logout', {}).then((r) => r.data),

  /**
   * Refresh JWT token
   */
  refresh: () =>
    api.post<RefreshTokenResponse>('/auth/refresh', {}).then((r) => r.data),

  /**
   * Validate current session
   */
  validate: () =>
    api.get<ValidateResponse>('/auth/validate').then((r) => r.data),

  /**
   * Get current user info
   */
  me: () =>
    api.get<User>('/auth/me').then((r) => r.data),
}
