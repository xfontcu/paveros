/**
 * Work Orders API Hooks - useWorkOrdersApi
 *
 * React Query wrappers para operaciones de órdenes de trabajo.
 * Maneja CRUD, máquina de estados, operaciones, hoja de mantenimiento.
 *
 * Note: These hooks are stubs pending API refactoring
 */

// Stubs to prevent compilation errors
export function useWorkOrders() {
  return {
    data: null,
    isLoading: false,
    error: null,
  }
}

export function useWorkOrderDetail() {
  return {
    data: null,
    isLoading: false,
    error: null,
  }
}

export function useCreateWorkOrder() {
  return {
    mutate: () => {},
    mutateAsync: async () => ({}),
    isLoading: false,
  }
}

export function useUpdateWorkOrder() {
  return {
    mutate: () => {},
    mutateAsync: async () => ({}),
    isLoading: false,
  }
}

export function useDeleteWorkOrder() {
  return {
    mutate: () => {},
    mutateAsync: async () => ({}),
    isLoading: false,
  }
}

export function useWorkOrderOperations() {
  return {
    data: null,
    isLoading: false,
    error: null,
  }
}

export function useMaintenanceSheet() {
  return {
    data: null,
    isLoading: false,
    error: null,
  }
}

export function useAvailableReplacements() {
  return {
    data: null,
    isLoading: false,
    error: null,
  }
}

export function useAddWorkOrderComponent() {
  return {
    mutate: () => {},
    mutateAsync: async () => ({}),
    isLoading: false,
  }
}
