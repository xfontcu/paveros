/**
 * Components API Hooks - useComponentsApi
 *
 * React Query wrappers para gestión de componentes.
 * Maneja CRUD, instancias y modelos 3D.
 */
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { componentsApi, QUERY_KEYS, getErrorMessage } from '../api'
import { logger } from '../utils/logger'

/**
 * Hook para obtener lista de componentes
 */
export function useComponents(params?: Record<string, unknown>) {
  return useQuery({
    queryKey: QUERY_KEYS.components.list(params),
    queryFn: () => componentsApi.list(params),
    staleTime: 5 * 60 * 1000,
  })
}

/**
 * Hook para obtener un componente específico
 */
export function useComponent(id: string) {
  return useQuery({
    queryKey: QUERY_KEYS.components.detail(id),
    queryFn: () => componentsApi.get(id),
    staleTime: 5 * 60 * 1000,
  })
}

/**
 * Hook para crear un componente
 */
export function useCreateComponent() {
  const queryClient = useQueryClient()

  return useMutation({
    mutationFn: (data: Record<string, unknown>) => componentsApi.create(data),
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: QUERY_KEYS.components.lists() })
    },
    onError: (error) => {
      logger.error('Component creation failed:', getErrorMessage(error))
    },
  })
}

/**
 * Hook para actualizar un componente
 */
export function useUpdateComponent() {
  const queryClient = useQueryClient()

  return useMutation({
    mutationFn: ({ id, data }: { id: string; data: Record<string, unknown> }) =>
      componentsApi.update(id, data),
    onSuccess: (_, { id }) => {
      queryClient.invalidateQueries({ queryKey: QUERY_KEYS.components.detail(id) })
      queryClient.invalidateQueries({ queryKey: QUERY_KEYS.components.lists() })
    },
    onError: (error) => {
      logger.error('Component update failed:', getErrorMessage(error))
    },
  })
}

/**
 * Hook para obtener instancias de un componente
 */
export function useComponentInstances(componentId: string) {
  return useQuery({
    queryKey: ['components', componentId, 'instances'],
    queryFn: () => componentsApi.getInstances(componentId),
    staleTime: 5 * 60 * 1000,
  })
}

/**
 * Hook para crear una instancia de componente
 */
export function useCreateComponentInstance() {
  const queryClient = useQueryClient()

  return useMutation({
    mutationFn: ({ id, data }: { id: string; data: Record<string, unknown> }) =>
      componentsApi.createInstance(id, data),
    onSuccess: (_, { id }) => {
      queryClient.invalidateQueries({ queryKey: ['components', id, 'instances'] })
    },
    onError: (error) => {
      logger.error('Component instance creation failed:', getErrorMessage(error))
    },
  })
}

/**
 * Hook para instalar una instancia de componente
 */
export function useInstallComponentInstance() {
  const queryClient = useQueryClient()

  return useMutation({
    mutationFn: ({ instanceId, dieId, position }: { instanceId: string; dieId: string; position: string }) =>
      componentsApi.installInstance(instanceId, dieId, position),
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['dies'] })
    },
    onError: (error) => {
      logger.error('Component instance installation failed:', getErrorMessage(error))
    },
  })
}

/**
 * Hook para obtener modelos 3D de un componente
 */
export function useComponent3dModels(componentId: string) {
  return useQuery({
    queryKey: ['components', componentId, '3d-models'],
    queryFn: () => componentsApi.list3dModels(componentId),
    staleTime: 24 * 60 * 60 * 1000,
  })
}

/**
 * Hook para subir un modelo 3D
 */
export function useUpload3dModel() {
  const queryClient = useQueryClient()

  return useMutation({
    mutationFn: ({ id, formData }: { id: string; formData: FormData }) =>
      componentsApi.upload3dModel(id, formData),
    onSuccess: (_, { id }) => {
      queryClient.invalidateQueries({ queryKey: ['components', id, '3d-models'] })
    },
    onError: (error) => {
      logger.error('3D model upload failed:', getErrorMessage(error))
    },
  })
}

/**
 * Hook para eliminar un modelo 3D
 */
export function useDelete3dModel() {
  const queryClient = useQueryClient()

  return useMutation({
    mutationFn: ({ id, modelId }: { id: string; modelId: string }) =>
      componentsApi.delete3dModel(id, modelId),
    onSuccess: (_, { id }) => {
      queryClient.invalidateQueries({ queryKey: ['components', id, '3d-models'] })
    },
    onError: (error) => {
      logger.error('3D model deletion failed:', getErrorMessage(error))
    },
  })
}
