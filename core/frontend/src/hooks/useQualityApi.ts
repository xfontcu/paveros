/**
 * Quality API Hooks - useQualityApi
 *
 * React Query wrappers para inspección de visión y control de calidad.
 * Maneja inspecciones, defectos y validaciones QC.
 */
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { qualityApi, QUERY_KEYS, getErrorMessage } from '../api'
import { logger } from '../utils/logger'

/**
 * Hook para obtener lista de inspecciones
 */
export function useQualityInspections(params?: Record<string, unknown>) {
  return useQuery({
    queryKey: QUERY_KEYS.quality.inspections(params),
    queryFn: () => qualityApi.list(params),
    staleTime: 5 * 60 * 1000,
  })
}

/**
 * Hook para obtener una inspección específica
 */
export function useQualityInspection(id: string) {
  return useQuery({
    queryKey: QUERY_KEYS.quality.detail(id),
    queryFn: () => qualityApi.get(id),
    staleTime: 5 * 60 * 1000,
  })
}

/**
 * Hook para crear una inspección
 */
export function useCreateQualityInspection() {
  const queryClient = useQueryClient()

  return useMutation({
    mutationFn: (data: Record<string, unknown>) => qualityApi.create(data),
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: QUERY_KEYS.quality.lists() })
    },
    onError: (error) => {
      logger.error('Quality inspection creation failed:', getErrorMessage(error))
    },
  })
}

/**
 * Hook para subir imagen de visión
 */
export function useUploadVisionImage() {
  const queryClient = useQueryClient()

  return useMutation({
    mutationFn: ({ inspectionId, formData }: { inspectionId: string; formData: FormData }) =>
      qualityApi.uploadVision(inspectionId, formData),
    onSuccess: (_, { inspectionId }) => {
      queryClient.invalidateQueries({ queryKey: QUERY_KEYS.quality.detail(inspectionId) })
    },
    onError: (error) => {
      logger.error('Vision image upload failed:', getErrorMessage(error))
    },
  })
}

/**
 * Hook para obtener defectos de una inspección
 */
export function useInspectionDefects(inspectionId: string) {
  return useQuery({
    queryKey: ['quality', 'inspections', inspectionId, 'defects'],
    queryFn: () => qualityApi.getDefects(inspectionId),
    staleTime: 5 * 60 * 1000,
  })
}

/**
 * Hook para registrar un defecto
 */
export function useRecordDefect() {
  const queryClient = useQueryClient()

  return useMutation({
    mutationFn: ({ inspectionId, data }: { inspectionId: string; data: Record<string, unknown> }) =>
      qualityApi.recordDefect(inspectionId, data),
    onSuccess: (_, { inspectionId }) => {
      queryClient.invalidateQueries({ queryKey: ['quality', 'inspections', inspectionId, 'defects'] })
      queryClient.invalidateQueries({ queryKey: QUERY_KEYS.quality.detail(inspectionId) })
    },
    onError: (error) => {
      logger.error('Defect recording failed:', getErrorMessage(error))
    },
  })
}
