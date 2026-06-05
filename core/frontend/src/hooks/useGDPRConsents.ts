/**
 * useGDPRConsents.ts — Sprint 4
 * Hook React Query para gestión de consentimientos GDPR de un operario.
 */
import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query'
import { gdprApi } from '../services/api'

export type ConsentType = 'BIOMETRIC' | 'HEALTH' | 'LOCATION' | 'EMAIL_MARKETING' | 'ANALYTICS' | 'GENERAL'

export interface GDPRConsent {
  id: number
  consent_type: ConsentType
  fecha_otorgamiento: string | null
  fecha_revocacion: string | null
  evidence_url: string | null
  notes: string | null
  valid_until: string | null
  is_active: boolean
}

export interface GDPRConsentsData {
  staff_id: string
  total: number
  consents: GDPRConsent[]
}

export function useGDPRConsents(staffId: string | null | undefined) {
  const queryClient = useQueryClient()

  const query = useQuery<GDPRConsentsData>({
    queryKey: ['gdpr-consents', staffId],
    queryFn: () => gdprApi.listConsents(staffId!),
    enabled: !!staffId,
    staleTime: 60_000,
  })

  const grantConsent = useMutation({
    mutationFn: ({ type, evidenceUrl, notes }: { type: ConsentType; evidenceUrl?: string; notes?: string }) =>
      gdprApi.consentGrant({
        staff_id: staffId!,
        consent_type: type,
        evidence_url: evidenceUrl,
        notes,
      }),
    onSuccess: () => queryClient.invalidateQueries({ queryKey: ['gdpr-consents', staffId] }),
  })

  const revokeConsent = useMutation({
    mutationFn: ({ consentId, reason }: { consentId: number; reason?: string }) =>
      gdprApi.consentRevoke(consentId, { revocation_reason: reason }),
    onSuccess: () => queryClient.invalidateQueries({ queryKey: ['gdpr-consents', staffId] }),
  })

  const requestErasure = useMutation({
    mutationFn: (reason: string) =>
      gdprApi.createErasureRequest({ staff_id: staffId!, reason, requested_by_staff: true }),
  })

  const activeConsents = new Set(
    (query.data?.consents ?? [])
      .filter((c: GDPRConsent) => c.is_active)
      .map((c: GDPRConsent) => c.consent_type),
  )

  const hasConsent = (type: ConsentType) => activeConsents.has(type)

  return {
    consents: query.data?.consents ?? [],
    isLoading: query.isLoading,
    error: query.error,
    activeConsents,
    hasConsent,
    grantConsent,
    revokeConsent,
    requestErasure,
    refetch: query.refetch,
  }
}
