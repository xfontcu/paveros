/**
 * useAiApi - PaverBD
 * React Query hooks for the AI IT Chat interface.
 * Covers conversations, messages, SQL sandbox, and vision inspection.
 */
import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query'
import api from '../services/api'

// ---- Types ----

export interface AiModel {
  id: string
  name: string
  size: string
  type: 'text' | 'vision' | 'code'
  available: boolean
}

export interface AiConversation {
  id: number
  title: string
  context_type: string
  model_id: string
  created_at: string
  updated_at: string
  message_count: number
}

export interface AiMessage {
  id: number
  conversation_id: number
  role: 'user' | 'assistant' | 'system'
  content: string
  model_id?: string
  image_url?: string
  sql_generated?: string
  sql_id?: number
  rating?: number
  created_at: string
  metadata?: Record<string, unknown>
}

export interface SqlGeneration {
  id: number
  sql: string
  risk_level: 'low' | 'medium' | 'high' | 'critical'
  explanation: string
  approved: boolean
  approved_by?: string
  executed: boolean
  rows_affected?: number
  error_message?: string
  preview_data?: { columns: string[]; rows: Record<string, unknown>[] }
  committed?: boolean
}

export interface VisionInspection {
  id: number
  image_url: string
  inspection_type: string
  verdict: 'OK' | 'WARNING' | 'REJECT'
  confidence: number
  defects: { name: string; severity: string; location?: string }[]
  model_id: string
  created_at: string
}

// ---- Models ----

export const useAiModels = () =>
  useQuery<AiModel[]>({
    queryKey: ['ai-models'],
    queryFn: () => api.get('/ai/models').then(r => r.data),
    staleTime: 60_000,
  })

// ---- Conversations ----

export const useAiConversations = (contextType: string) =>
  useQuery<AiConversation[]>({
    queryKey: ['ai-conversations', contextType],
    queryFn: () => api.get('/ai/conversations', { params: { context_type: contextType } }).then(r => r.data),
  })

export const useCreateAiConversation = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (data: { title: string; context_type: string; model_id: string }) =>
      api.post('/ai/conversations', data).then(r => r.data),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['ai-conversations'] }),
  })
}

// ---- Messages ----

export const useAiMessages = (conversationId: number | null) =>
  useQuery<AiMessage[]>({
    queryKey: ['ai-messages', conversationId],
    queryFn: () => api.get(`/ai/conversations/${conversationId}/messages`).then(r => r.data),
    enabled: conversationId != null,
  })

export const useSendAiMessage = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: (data: { conversation_id: number; content: string; model_id?: string; image?: File }) => {
      if (data.image) {
        const formData = new FormData()
        formData.append('content', data.content)
        if (data.model_id) formData.append('model_id', data.model_id)
        formData.append('image', data.image)
        return api.post(`/ai/conversations/${data.conversation_id}/chat`, formData, {
          headers: { 'Content-Type': 'multipart/form-data' },
        }).then(r => r.data)
      }
      return api.post(`/ai/conversations/${data.conversation_id}/chat`, {
        content: data.content,
        model_id: data.model_id,
      }).then(r => r.data)
    },
    onSuccess: (_data, variables) => {
      qc.invalidateQueries({ queryKey: ['ai-messages', variables.conversation_id] })
      qc.invalidateQueries({ queryKey: ['ai-conversations'] })
    },
  })
}

export const useRateAiMessage = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: ({ messageId, rating, conversationId }: { messageId: number; rating: number; conversationId: number }) =>
      api.post(`/ai/conversations/${conversationId}/rate`, { message_id: messageId, rating }).then(r => r.data),
    onSuccess: (_data, variables) => {
      qc.invalidateQueries({ queryKey: ['ai-messages', variables.conversationId] })
    },
  })
}

// ---- SQL Sandbox ----

export const useGenerateSql = () =>
  useMutation({
    mutationFn: (data: { prompt: string; conversation_id: number; model_id?: string }) =>
      api.post<SqlGeneration>('/ai/sql/generate', data).then(r => r.data),
  })

export const usePreviewSql = () =>
  useMutation({
    mutationFn: (id: number) =>
      api.post<SqlGeneration>('/ai/sql/preview', { session_id: id }).then(r => r.data),
  })

export const useApproveSql = () =>
  useMutation({
    mutationFn: (id: number) =>
      api.post<SqlGeneration>(`/ai/sql/${id}/approve`).then(r => r.data),
  })

export const useExecuteSql = () =>
  useMutation({
    mutationFn: (id: number) =>
      api.post<SqlGeneration>(`/ai/sql/${id}/execute`).then(r => r.data),
  })

export const useCommitSql = () =>
  useMutation({
    mutationFn: (id: number) =>
      api.post<SqlGeneration>(`/ai/sql/${id}/commit`).then(r => r.data),
  })

export const useRollbackSql = () =>
  useMutation({
    mutationFn: (id: number) =>
      api.post<SqlGeneration>(`/ai/sql/${id}/rollback`).then(r => r.data),
  })

// ---- Vision ----

export const useVisionInspect = () =>
  useMutation({
    mutationFn: (data: { image: File; inspection_type: string; model_id?: string }) => {
      const formData = new FormData()
      formData.append('image', data.image)
      formData.append('inspection_type', data.inspection_type)
      if (data.model_id) formData.append('model_id', data.model_id)
      return api.post<VisionInspection>('/ai/vision/inspect', formData, {
        headers: { 'Content-Type': 'multipart/form-data' },
      }).then(r => r.data)
    },
  })

export const useVisionInspections = (limit = 20) =>
  useQuery<VisionInspection[]>({
    queryKey: ['ai-vision-inspections', limit],
    queryFn: () => api.get('/ai/vision/inspections', { params: { limit } }).then(r => r.data),
  })

// ---- M365 Integration ----

export interface M365Status {
  configured: boolean
  user_connected: boolean
  m365_email: string | null
  m365_display_name: string | null
  error_count?: number
  last_error?: string
}

export const useM365Status = () =>
  useQuery<M365Status>({
    queryKey: ['m365-status'],
    queryFn: () => api.get('/ai/m365/status').then(r => r.data),
    staleTime: 30_000,
    retry: false,
  })

export const useM365Disconnect = () => {
  const qc = useQueryClient()
  return useMutation({
    mutationFn: () => api.post('/ai/m365/disconnect').then(r => r.data),
    onSuccess: () => qc.invalidateQueries({ queryKey: ['m365-status'] }),
  })
}
