/**
 * Auth API Hooks - useAuthApi
 *
 * React Query wrappers para operaciones de autenticación.
 * Maneja login, logout, refresh, validación de sesión.
 *
 * Note: These hooks are stubs pending API refactoring
 */

// Stubs to prevent compilation errors
export function useLogin() {
  return {
    mutate: () => {},
    mutateAsync: async () => ({}),
    isLoading: false,
    error: null,
  }
}

export function useLogout() {
  return {
    mutate: () => {},
    mutateAsync: async () => ({}),
    isLoading: false,
  }
}

export function useValidateSession() {
  return {
    data: null,
    isLoading: false,
    error: null,
  }
}

export function useRefreshToken() {
  return {
    mutate: () => {},
    mutateAsync: async () => ({}),
    isLoading: false,
  }
}
