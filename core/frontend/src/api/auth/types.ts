/**
 * Auth API Types
 */

export interface LoginRequest {
  email: string
  password: string
}

export interface LoginResponse {
  access_token: string
  token_type: string
  user: User
}

export interface User {
  id: string
  email: string
  name: string
  security_level: number
  [key: string]: unknown
}

export interface RefreshTokenResponse {
  access_token: string
  token_type: string
}

export interface ValidateResponse {
  valid: boolean
  user?: User
}
