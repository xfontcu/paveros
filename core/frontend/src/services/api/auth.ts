/**
 * api/auth.ts — Modulo de autenticacion (pre-login)
 *
 * Solo expone los endpoints que AuthContext necesita para operar antes de
 * que el usuario este autenticado: me, login, dev-login, logout.
 * Se incluye en el chunk pre-login junto con core.ts.
 *
 * AuthContext debe importar desde aqui, NO desde el barrel api.ts,
 * para evitar arrastrar las 1600+ LOC de definiciones de endpoints.
 */
import axiosInstance from './core'
export { axiosInstance, setAuthRestoring, getErrorMessage, extractItems } from './core'

export const auth = {
  /** Verifica la sesion activa (cookie httpOnly) y devuelve el usuario. */
  me: () => axiosInstance.get('/auth/me'),

  /** Login con email + password. El backend setea la cookie httpOnly. */
  login: (email: string, password: string) =>
    axiosInstance.post('/auth/login', { email, password }),

  /** Dev-login: modo IMPLEMENTACION, sin credenciales. */
  devLogin: () => axiosInstance.post('/auth/dev-login'),

  /** Logout: invalida la cookie httpOnly en el backend. */
  logout: () => axiosInstance.post('/auth/logout'),

  /** Cambio de contrasena (tambien usado desde paginas de perfil). */
  changePassword: (data: { current_password: string; new_password: string }) =>
    axiosInstance.post('/auth/change-password', data).then(r => r.data),
}

export default axiosInstance
