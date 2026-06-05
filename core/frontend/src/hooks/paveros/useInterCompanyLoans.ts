/**
 * useInterCompanyLoans.ts
 * Hook TanStack Query para préstamos cross-empresa PaverOS.
 * ADR-004 Decisión 17: préstamos auditables entre Páver/Relem/Fontime.
 * ADR-004 Decisión 18: fecha límite devolución obligatoria.
 * Mutations con invalidación inmediata para reflejar cambios de estado.
 */

import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query'
import {
  listLoans,
  createLoan,
  updateLoanStatus,
} from '../../api/paveros/interCompanyLoansApi'
import type {
  ListLoansParams,
  CreateLoanData,
  LoanStatusAction,
} from '../../api/paveros/interCompanyLoansApi'

/** Clave base para invalidación de queries de préstamos */
export const LOANS_KEY = 'inter-company-loans'

/**
 * Hook de lectura: lista de préstamos con filtros.
 * @param filters - Filtros opcionales (estado, empresa, etc.)
 */
export function useInterCompanyLoans(filters: ListLoansParams = {}) {
  return useQuery({
    queryKey: [LOANS_KEY, filters],
    queryFn: () => listLoans(filters),
    staleTime: 15_000,          // Préstamos pueden cambiar frecuentemente
    refetchOnWindowFocus: true,
  })
}

/**
 * Hook de mutación: crear nuevo préstamo cross-empresa.
 * Invalida la lista tras crear para refetch automático.
 */
export function useCreateLoan() {
  const queryClient = useQueryClient()

  return useMutation({
    mutationFn: (data: CreateLoanData) => createLoan(data),
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: [LOANS_KEY] })
    },
  })
}

/**
 * Hook de mutación: avanzar estado de un préstamo (aprobar, enviar, recibir, devolver).
 * Invalida lista completa para coherencia.
 */
export function useUpdateLoanStatus() {
  const queryClient = useQueryClient()

  return useMutation({
    mutationFn: ({ id, action }: { id: string; action: LoanStatusAction }) =>
      updateLoanStatus(id, action),
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: [LOANS_KEY] })
    },
  })
}

/**
 * Hook combinado para InterCompanyLoansPanel.
 * Agrupa lectura + todas las mutaciones en un único punto de acceso.
 */
export function useLoansPanel(filters: ListLoansParams = {}) {
  const loansQuery = useInterCompanyLoans(filters)
  const createMutation = useCreateLoan()
  const updateMutation = useUpdateLoanStatus()

  return {
    ...loansQuery,
    crearPrestamo: createMutation.mutate,
    crearPrestamoAsync: createMutation.mutateAsync,
    isCreating: createMutation.isPending,
    createError: createMutation.error,
    actualizarEstado: updateMutation.mutate,
    actualizarEstadoAsync: updateMutation.mutateAsync,
    isUpdating: updateMutation.isPending,
    updateError: updateMutation.error,
  }
}
